import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


class Dashboard(unittest.TestCase):
    def test_missing_and_malformed(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            for n in range(1, 4):
                folder = root / "records" / f"WI-{n:03}"
                folder.mkdir(parents=True)
                (folder / "work-item.md").touch()
                if n > 1:
                    (folder / "requirements.md").write_text("| REQ-001 | hello |")
            (folder / "ai-workflow").mkdir()
            (folder / "ai-workflow/state.json").write_text("invalid")
            cmd = Path(__file__).resolve().parents[1] / "scripts/workflow_status.py"
            data = json.loads(subprocess.check_output([sys.executable, cmd, root, "--json"]))
            self.assertEqual(data["totals"], {"no run": 1, "invalid": 1, "incomplete records": 1})
            self.assertEqual(data["releaseAuthorization"], "unchecked")

    def test_historical_requirements_and_stale_tree(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            item = root / "records/WI-001"
            item.mkdir(parents=True)
            (item / "work-item.md").write_text("## REQ-001\nLegacy requirement")
            subprocess.run(["git", "init", "-q", root], check=True)
            subprocess.run(["git", "-C", root, "add", "records"], check=True)
            subprocess.run(["git", "-C", root, "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
                            "commit", "-q", "-m", "test(WI-001): example"], check=True)
            tree = subprocess.check_output(["git", "-C", root, "rev-parse", "HEAD^{tree}"], text=True).strip()
            out = root / ".workflow-evidence/commit-fixture"
            out.mkdir(parents=True)
            (out / "gate.json").write_text(json.dumps(dict(tree=tree, exitCode=0)))
            cmd = Path(__file__).resolve().parents[1] / "scripts/workflow_status.py"
            for revision, expected in (("b"*40, "no run"), (tree, "gate only")):
                (out / "verification.json").write_text(json.dumps(dict(passed=True, sourceRevision=revision)))
                row = json.loads(subprocess.check_output([sys.executable, cmd, root, "--json"]))["items"][0]
                self.assertEqual(row["status"], expected)
                self.assertEqual(row["requirementsSource"], "work-item.md")

            receipt = root / ".workflow-evidence/ci" / row["commit"] / "example"
            receipt.mkdir(parents=True)
            ledger = root / ".workflow-evidence/dispatch"
            ledger.mkdir()
            (ledger / "credits.jsonl").write_text('{"item":"WI-001","units":3}\n')
            for sha, expected in (("0"*40, "invalid"), (row["commit"], "passed")):
                (receipt / "result.json").write_text(json.dumps(dict(
                    revision=sha, state="passed", runs=[dict(revision=sha, state="passed")])))
                fresh = json.loads(subprocess.check_output([sys.executable, cmd, root, "--json"]))["items"][0]
                self.assertEqual(fresh["ci"], expected)
                self.assertEqual(fresh["reservedUnits"], 3)
                self.assertIsNone(fresh["reportedUnits"])
            attempt = "a" * 32
            path = ledger / "WI-001" / attempt
            path.mkdir(parents=True)
            (ledger / "credits.jsonl").write_text(json.dumps(dict(item="WI-001", units=3, attempt=attempt)))
            for value, expected in (("0", 0), ("2", 2), ("-1", None)):
                (path / "usage.txt").write_text(value)
                fresh = json.loads(subprocess.check_output([sys.executable, cmd, root, "--json"]))["items"][0]
                self.assertEqual(fresh["reportedUnits"], expected)
                self.assertEqual(fresh["reservedUnits"], 3)

            self.assertEqual(fresh["implementation"], "commit recorded")
            self.assertEqual(fresh["review"], "unknown")
            self.assertEqual(fresh["release"], "unchecked")
            snapshots = root / ".workflow-evidence/reviews"
            snapshots.mkdir()
            for sha, decision, expected in [("0"*40, "APPROVED", "invalid"),
                                            (row["commit"], "CHANGES_REQUESTED", "changes requested"),
                                            (row["commit"], "APPROVED", "approval recorded")]:
                (snapshots / (row["commit"] + ".json")).write_text(json.dumps(
                    dict(revision=sha, currentApproval=True, decision=decision)))
                result = json.loads(subprocess.check_output([sys.executable, cmd, root, "--json"]))["items"][0]
                self.assertEqual(result["review"], expected)
                self.assertEqual(result["release"], "unchecked")
