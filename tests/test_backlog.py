import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from backlog import progress


class Progress(unittest.TestCase):
    def test_blocked_duplicate_and_other_closures(self):
        row = dict(number=1, state="open", milestone=None,
                   labels=[dict(name="work item"), dict(name="blocked")])
        closed = dict(row, state="closed", milestone=dict(number=2, title="Test"),
                      number=2, state_reason="completed")
        groups = progress([row, row, dict(row, number=5, pull_request={}), closed,
                           dict(closed, number=3, state_reason="not_planned")])
        self.assertEqual(groups["unassigned"]["open"], 1)
        self.assertEqual(groups["unassigned"]["blocked"], 1)
        self.assertEqual(groups["2"]["completed"], 1)
        self.assertEqual(groups["2"]["other_closed"], 1)
        self.assertEqual(groups["2"]["blocked"], 0)
        self.assertTrue(groups["2"]["items"][0]["url"].endswith("/issues/2"))
