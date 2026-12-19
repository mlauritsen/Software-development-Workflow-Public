import sys
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import reconcile_merges as merge


class Merges(unittest.TestCase):
    @patch.object(merge, "api")
    def test_late_merge(self, api):
        head = "a" * 40
        repo = {"full_name": merge.REPO}
        pr = dict(number=42, merged=False, state="open", auto_merge={"enabled": True},
                  head=dict(sha=head, repo=repo), base=dict(ref="main", repo=repo),
                  user=dict(login=merge.BOT))
        merged = dict(pr, merged=True, merged_by=dict(login=merge.BOT), merge_commit_sha="b" * 40)
        waits = []
        api.side_effect = [[pr], pr, merged]
        self.assertTrue(merge.merged_signal(head, waits.append))
        self.assertEqual(waits, [10])
        api.side_effect = [[pr], dict(merged, head=dict(sha="other", repo=repo))]
        self.assertFalse(merge.merged_signal(head))
        api.side_effect = [[pr]] + [pr] * 5
        self.assertFalse(merge.merged_signal(head, waits.append))
        self.assertFalse(merge.merged_signal("../main"))

    def test_event_policy(self):
        source = (Path(__file__).resolve().parents[1] / ".github/workflows/reconcile.yml").read_text()
        for expected in ("push:\n    branches: [main]", "types: [closed]",
                         "github.event.pull_request.merged == true", "17 */6 * * *",
                         "workflow_dispatch:", "github.event.workflow_run.event == 'pull_request'"):
            self.assertIn(expected, source)
        self.assertEqual(source.count("needs.signal.outputs.ready == 'true'"), 2)

    @patch.object(merge, "stale")
    @patch.object(merge, "api")
    def test_report_stale(self, api, stale):
        issue = dict(state="open", title="WI-128 Example", labels=[dict(name="work item")])
        for body, extra in [("", []), ("WI-128 Closes #41", [[dict(event="reopened")]]),
                            ("WI-128 Closes #41", [[], dict(state="open")])]:
            stale.reset_mock()
            api.reset_mock()
            api.side_effect = [issue] + extra
            merge.close_completed(dict(body=body, number=45), ["fix(WI-128): example [done #41]"])
            self.assertEqual(stale.call_args.args[0], "41")
            if len(extra) < 2:
                self.assertTrue(all(len(c.args) == 1 for c in api.call_args_list))

    def test_merge_identity(self):
        repo = {"full_name": merge.REPO}
        pr = dict(merged=True, merge_commit_sha="merge", base=dict(ref="main", repo=repo),
                  head=dict(sha="tip", repo=repo), user=dict(login=merge.BOT),
                  merged_by=dict(login=merge.BOT))
        self.assertTrue(merge.eligible(pr, "merge", "tip"))
        for change in [dict(merged=False), dict(merge_commit_sha="other"), dict(user=dict(login="user")),
                       dict(head=dict(sha="tip", repo=dict(full_name="other/repo")))]:
            self.assertFalse(merge.eligible(pr | change, "merge", "tip"))

    @patch.object(merge, "api")
    @patch.object(merge, "stale")
    def test_close_only_completed(self, stale, api):
        pr = {"body": "Verified\n\nWI-125 Closes #29, WI-101 refs #8", "number": 31}
        issue = dict(state="open", title="WI-125 Verify", labels=[dict(name="work item")])
        subjects = ["ci(WI-125): complete [done #29]", "ci(WI-101): partial [refs #8]",
                    "ci(WI-124): absent [done #10]"]
        for record, events, expected in [
            (issue, [], True), (issue, [{"event": "reopened"}], False),
            (issue, [{}] * 100, False), (issue | dict(title="WI-126 Other"), [], False),
            (issue | dict(state="closed"), [], False), (issue | dict(pull_request={}), [], False),
            (issue | dict(labels=[]), [], False),
        ]:
            api.reset_mock()
            api.side_effect = lambda path, *args: ({"state": "closed"} if args or path == "issues/10"
                                                    else events if "/events?" in path else record)
            merge.close_completed(pr, subjects)
            writes = [c.args for c in api.call_args_list if len(c.args) > 1]
            self.assertEqual(writes, [("issues/29", {"state": "closed", "state_reason": "completed"},
                                       "PATCH")] if expected else [])

    @patch.object(merge, "api")
    def test_dispatch_only_missing_workflow(self, api):
        sha = "a" * 40
        api.side_effect = [{"total_count": 1}, {"total_count": 0},
                           {"total_count": 0, "workflow_runs": []}, None]
        merge.dispatch_missing(sha)
        api.assert_called_with("actions/workflows/devsecops.yml/dispatches",
                               {"ref": "main", "inputs": {"merge_sha": sha}}, "POST")

    @patch.object(merge, "api")
    def test_do_not_repeat_historical_dispatch(self, api):
        sha = "b" * 40
        seen = {"display_title": f"Verify merge {sha}", "head_sha": "c" * 40, "conclusion": "failure"}
        api.side_effect = [{"total_count": 0}, {"total_count": 1, "workflow_runs": [seen]}] * 2
        merge.dispatch_missing(sha)
        self.assertTrue(all(len(call.args) == 1 for call in api.call_args_list))
