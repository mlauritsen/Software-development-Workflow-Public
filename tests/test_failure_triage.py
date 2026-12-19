"""Public issue triage uses only synthetic metadata and an in-memory issue list."""
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import failure_triage as triage


PRIVATE = "sensitive/path.py @someone [unsafe](https://invalid.example)\n::error::private"


def run_data(**changes):
    row = dict(id=50, run_attempt=2, status="completed", conclusion="failure",
               repository={"full_name": triage.REPO}, head_repository={"full_name": triage.REPO},
               event="push", path=triage.KIT, updated_at="2026-12-19T10:00:00Z",
               display_title=PRIVATE, head_branch=PRIVATE)
    return row | changes


def job(name, step):
    return dict(name=name, conclusion="failure", steps=[
        dict(name=step, conclusion="failure"), dict(name=PRIVATE, conclusion="success")
    ], output=PRIVATE)


class Triage(unittest.TestCase):
    def setUp(self):
        self.jobs = [job(f"robot ({os}, pwsh)", "Run Gherkin-style integration and validation scenarios")
                     for os in ("windows-latest", "ubuntu-latest")]
        self.issues = []

    def api(self, path, data=None):
        if path.startswith("actions/runs/50/attempts/2/jobs?"):
            return {"jobs": self.jobs}
        if path.startswith("issues?"):
            return self.issues
        self.assertEqual(path, "issues")
        for value in ("sensitive/path.py", "@someone", "[unsafe]", "::error"):
            self.assertNotIn(value, json.dumps(data))
        self.issues.append(dict(data, number=len(self.issues) + 1, state="open",
                                user={"login": "github-actions[bot]"}))
        return self.issues[-1]

    def test_matrix_rerun_and_distinct_suite(self):
        self.jobs.append(job("workflow-status", "Run offline adapter and dashboard tests"))
        for event in ["push", "pull_request", "workflow_dispatch"]:
            triage.process(run_data(event=event), self.api)
        self.assertEqual(len(self.issues), 2)
        for issue in self.issues:
            self.assertIn("/actions/runs/50/attempts/2", issue["body"])
            self.assertIn("needs triage", issue["labels"])
            self.assertNotIn("sensitive", str(issue))

    def test_security_discloses_no_run_or_diagnostics(self):
        self.jobs = [job("security", PRIVATE)]
        triage.process(run_data(path=triage.SECURITY, event="schedule"), self.api)
        self.assertEqual(len(self.issues), 1)
        issue = self.issues[0]
        self.assertIn("role: security", issue["labels"])
        for text in ("sensitive", "unsafe", "@someone", "::error", "https:", "/actions/", "50"):
            self.assertNotIn(text, str(issue))

    def test_skip_fork_invalid_and_unsuccessful_setup(self):
        for override in [dict(head_repository=None), dict(head_repository={"full_name": "fork/repo"}),
                         dict(repository={"full_name": "other/repo"}), dict(path=PRIVATE),
                         dict(event="pull_request_target"), dict(conclusion="success"),
                         dict(conclusion="cancelled"), dict(status="in_progress"), dict(id="50/evil")]:
            triage.process(run_data(**override), lambda *a: self.fail("unexpected API access"))
        self.jobs = [job("request-review", PRIVATE), job("workflow-status", "Set up job"),
                     job(PRIVATE, "Run offline adapter and dashboard tests")]
        triage.process(run_data(), self.api)
        self.assertFalse(self.issues)

    def test_only_bot_marker_counts_and_closed_history_is_preserved(self):
        triage.process(run_data(), self.api)
        self.issues[0]["user"]["login"] = "another-user"
        triage.process(run_data(), self.api)
        self.assertEqual(len(self.issues), 2)
        self.issues[1].update(state="closed", closed_at="2026-12-19T11:00:00Z")
        triage.process(run_data(), self.api)
        self.assertEqual(len(self.issues), 2)
        triage.process(run_data(updated_at="2026-12-19T12:00:00Z"), self.api)
        self.assertEqual(len(self.issues), 3)

    def test_dry_run_and_incomplete_issue_lookup(self):
        self.assertEqual(triage.process(run_data(), self.api, dry_run=True), ["robot"])
        self.assertFalse(self.issues)

        def missing(path, data=None):
            if path.startswith("issues?"):
                raise RuntimeError("unavailable")
            return self.api(path, data)

        with self.assertRaises(RuntimeError):
            triage.process(run_data(), missing)
        self.assertFalse(self.issues)

    def test_paginated_history_and_jobs(self):
        triage.process(run_data(), self.api)
        def paged(path, data=None):
            if "page=1" in path.split("per_page=100&")[-1]:
                if "/jobs?" in path:
                    return {"jobs": [job("setup", PRIVATE)] * 100}
                return [{"pull_request": {}}] * 100
            return self.api(path, data)

        self.assertEqual(triage.process(run_data(), paged), [])
        self.assertEqual(len(self.issues), 1)

    def test_pilot_and_devsecops_have_separate_queues(self):
        self.jobs = [job("pilot-security", PRIVATE), job("security", PRIVATE)]
        for path in [triage.PILOT, triage.SECURITY, triage.PILOT]:
            triage.process(run_data(path=path), self.api)
        self.assertEqual(len(self.issues), 2)
        self.assertNotEqual(self.issues[0]["title"], self.issues[1]["title"])

    def test_known_steps_and_trusted_checkout(self):
        root = Path(__file__).resolve().parents[1]
        kit = (root / triage.KIT).read_text(encoding="utf8")
        for _, step in triage.TESTS:
            self.assertIn("- name: " + step + "\n", kit)
        workflow = (root / ".github/workflows/failure-triage.yml").read_text(encoding="utf8")
        self.assertIn("ref: refs/heads/main", workflow)
        self.assertIn("queue: max", workflow)
        self.assertNotIn("download-artifact", workflow)
        self.assertNotIn("contents: write", workflow)
