"""Guard the public CI matrix and keep historical checkouts consistent."""
import unittest
from pathlib import Path

WORKFLOWS = Path(__file__).resolve().parents[1] / ".github/workflows"


class PublicChecks(unittest.TestCase):
    def test_full_matrix_after_commit_validation(self):
        workflow = (WORKFLOWS / "workflow-checks.yml").read_text(encoding="utf8")
        for name in ("workflow-integrity", "automation-tests", "robot-acceptance", "quality"):
            self.assertIn(f"  {name}:\n    needs: work-item-commits", workflow)
        for suite in ("automation-tests", "robot-acceptance"):
            matrix = workflow.split(f"\n  {suite}:")[1].split("    steps:")[0]
            for os, shell in (("windows", "powershell"), ("windows", "pwsh"), ("ubuntu", "pwsh")):
                self.assertIn(f"os: {os}-latest\n            shell: {shell}", matrix)
        self.assertIn("check: [Analyze, Format, Unit]", workflow)
        self.assertIn("run: python -B tests/stack_smoke.py", workflow)
        self.assertNotIn("paths-ignore:", workflow)

    def test_all_checkouts_target_the_recovered_revision(self):
        for file in ("workflow-checks.yml", "devsecops.yml"):
            workflow = (WORKFLOWS / file).read_text(encoding="utf8")
            checkouts = workflow.split("uses: actions/checkout@")[1:]
            self.assertTrue(checkouts)
            for step in checkouts:
                ref = step.split("persist-credentials: false")[0]
                self.assertIn("github.actor == 'github-actions[bot]' && inputs.merge_sha || github.sha", ref)
