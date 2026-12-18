"""Keep the two required GitHub workflows on the same concurrency policy."""
from pathlib import Path
import unittest


class ReviewConcurrency(unittest.TestCase):
    def test_isolate_review_refs_and_keep_other_runs_unique(self):
        root = Path(__file__).resolve().parents[1] / ".github/workflows"
        for name in ("workflow-checks.yml", "devsecops.yml"):
            with self.subTest(workflow=name):
                header = (root / name).read_text(encoding="utf-8").split("\njobs:")[0]
                self.assertIn("\nconcurrency:\n", header)
                policy = " ".join(header.split("\nconcurrency:\n")[1].split())
                self.assertIn("github.workflow", policy)
                self.assertIn("github.event_name == 'pull_request'", policy)
                self.assertIn("github.event_name == 'push'", policy)
                self.assertIn("github.ref_type == 'branch'", policy)
                self.assertIn("github.ref_name != github.event.repository.default_branch", policy)
                self.assertIn("github.run_attempt == 1", policy)
                self.assertIn("&& github.ref || github.run_id", policy)
                self.assertIn("cancel-in-progress: true", policy)
