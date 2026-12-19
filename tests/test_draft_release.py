import sys
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import draft_release as releases


class Draft(unittest.TestCase):
    @patch.object(releases, "api")
    def test_preview_and_draft(self, api):
        sha = "a" * 40
        responses = [{"commit": {"sha": sha}}, [], {"name": "Version", "body": "Notes"}]
        api.side_effect = responses
        self.assertEqual(releases.draft("v1.2.3", sha), "Notes")
        self.assertEqual(api.call_count, 3)
        api.side_effect = responses + [{"draft": True, "html_url": "example"}]
        self.assertEqual(releases.draft("v1.2.3", sha, True), "example")
        self.assertTrue(api.call_args.args[1]["draft"])
        api.side_effect = responses[:1]
        with self.assertRaises(ValueError):
            releases.draft("v1.2.3", "b" * 40, True)
