import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from issue_links import links


class IssueLinks(unittest.TestCase):
    def test_only_explicit_local_links(self):
        self.assertEqual(links([
            "feat(WI-123): example [refs #17]",
            "fix(WI-123): again [refs #17]",
            "fix(WI-123): free text #99",
            "fix(WI-123): ignore [done owner/repo#32]",
            "fix(WI-123): ignore [done #0]",
            "fix(WI-123): ignore [done #7] extra",
            "unscoped [done #12]",
        ]), ["WI-123 refs #17"])
