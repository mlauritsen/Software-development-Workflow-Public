import unittest
from unittest.mock import patch
from scripts import daily_health as h


class Health(unittest.TestCase):
    def test_links(self):
        issues = {1: dict(title="WI-132 @private", state="open",
                          labels=[dict(name=n) for n in ("work item", "blocked", "priority: P1")])}
        pr = dict(number=3, user=dict(login="github-actions[bot]"), merged_at="today",
                  body="@private\nWI-132 Closes #1, WI-131 refs #2")
        self.assertIn("blocked", h.backlog(issues)[1])
        rows = h.stale(issues, [pr])
        self.assertEqual(len(rows), 1)
        self.assertIn("/issues/1", rows[0])
        self.assertNotIn("@private", rows[0])
        self.assertNotIn("/issues/2", rows[0])
        issues[1]["state"] = "closed"
        self.assertEqual(h.stale(issues, [pr]), h.stale({}, []))
        self.assertIn("mismatched", h.stale({}, [pr])[0])

    def test_checks(self):
        pr = dict(number=2, mergeStateStatus="BEHIND", statusCheckRollup=[
            dict(conclusion="FAILURE"), dict(state="PENDING"), dict(conclusion="SUCCESS")])
        row = h.checks([pr])[0]
        self.assertIn("BEHIND", row)
        self.assertIn("1 failed, 1 pending", row)
        self.assertIn("unavailable", h.checks([dict(pr, statusCheckRollup=[])])[0])

    @patch.object(h, "gh")
    def test_main_snapshot(self, gh):
        head = dict(commit=dict(sha="a" * 40))
        data = dict(total_count=2, check_runs=[dict(status="completed", conclusion="failure"),
                                             dict(status="queued")])
        gh.side_effect = [head, data, head, dict(data, total_count=3)]
        self.assertIn("1 failed, 1 pending", h.main_checks()[0])
        with self.assertRaises(ValueError):
            h.main_checks()

    @patch.object(h, "gh", side_effect=[OSError("sensitive"), OSError(), []])
    def test_partial_data(self, gh):
        text, incomplete = h.report()
        self.assertTrue(incomplete)
        self.assertEqual(text.count("Data unavailable"), 3)
        self.assertNotIn("sensitive", text)
        self.assertIn("No open PRs", text)
