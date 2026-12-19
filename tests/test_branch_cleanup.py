import unittest
from scripts.branch_cleanup import REPO, preview


class Cleanup(unittest.TestCase):
    def test_candidates(self):
        pr = dict(merged_at="today", base=dict(ref="main"),
                  head=dict(repo=dict(full_name=REPO), ref="feat/a", sha="a"))
        data = {"/pulls/1": pr, "/branches/feat%2Fa": dict(protected=False, commit=dict(sha="a")),
                "/pulls?state=open&head=mlauritsen:feat%2Fa": [], "/pulls?state=open&base=feat%2Fa": [],
                "/compare/a...main": dict(status="ahead")}
        self.assertEqual(preview(1, data.get), "candidate feat/a a")
        for path, value in zip(data, [None, dict(protected=True, commit=dict(sha="a")),
                                      [1], [2], dict(status="diverged")]):
            self.assertEqual(preview(1, {**data, path: value}.get), "keep")
        data["/branches/feat%2Fa"]["commit"]["sha"] = "b"
        self.assertEqual(preview(1, data.get), "keep")
