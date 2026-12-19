import datetime as dt
import unittest
from scripts import ci_recovery as ci


class Recovery(unittest.TestCase):
    def setUp(self):
        repo = dict(full_name=ci.REPO)
        self.run_data = dict(repository=repo, head_repository=repo, status="completed",
                             path=ci.WORKFLOWS[0], actor=dict(login="mlauritsen"), event="push",
                             run_attempt=1, head_sha="head", head_branch="feat/sample", conclusion="failure")
        self.job = dict(conclusion="failure", check_run_url=f"https://api.github.com/repos/{ci.REPO}/check-runs/9",
                        steps=[dict(name="Set up job", number=1, conclusion="failure")])
        self.data = {
            "actions/runs/7": self.run_data,
            "actions/runs/7/attempts/1/jobs?per_page=100": dict(total_count=1, jobs=[self.job]),
            "check-runs/9/annotations?per_page=100": [dict(annotation_level="failure",
                                                           message="The hosted runner encountered an error.")],
            "branches/feat%2Fsample": dict(commit=dict(sha="head")),
        }
        self.writes = []

    def call(self, path, method="GET"):
        if method != "GET":
            self.writes.append((path, method))
            self.run_data["run_attempt"] += 1
        else:
            return self.data[path]

    def test_only_once(self):
        self.assertTrue(ci.recover(7, self.call))
        self.assertFalse(ci.recover(7, self.call))
        self.assertEqual(self.writes, [("actions/runs/7/rerun-failed-jobs", "POST")])

    def test_rejections(self):
        for change in [dict(head_repository=None), dict(event="workflow_dispatch"),
                       dict(head_sha="old"), dict(conclusion="cancelled"), dict(run_attempt=2),
                       dict(actor=dict(login="external")), dict(path="other")]:
            self.data["actions/runs/7"] = self.run_data | change
            self.assertFalse(ci.recover(7, self.call))
        self.assertFalse(self.writes)

    def test_no_application_retries(self):
        for name in ("security", "Run tests", "checkout"):
            self.job["steps"][0].update(name=name, number=2)
            self.assertFalse(ci.recover(7, self.call))
        self.job["steps"] = []
        self.data["check-runs/9/annotations?per_page=100"][0]["message"] = "Unknown failure"
        self.assertFalse(ci.recover(7, self.call))
        self.assertFalse(self.writes)

    def test_pr_must_be_open(self):
        self.run_data["event"] = "pull_request"
        self.data["pulls?state=open&base=main&head=mlauritsen:feat%2Fsample"] = []
        self.assertFalse(ci.recover(7, self.call))
        self.assertFalse(self.writes)

    def test_age(self):
        now = dt.datetime.now(dt.timezone.utc)
        for minutes in (44, 45):
            run = dict(self.run_data, status="queued", run_started_at=None,
                       created_at=(now - dt.timedelta(minutes=minutes)).isoformat())
            self.assertEqual(ci.stalled(run, now), minutes >= 45)
            self.assertFalse(ci.stalled(dict(run, status="completed"), now))
