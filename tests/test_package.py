import hashlib
import json
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CLI = ROOT / "scripts/package_workflow.py"


class Package(unittest.TestCase):
    def test_archive_installation(self):
        with tempfile.TemporaryDirectory() as td:
            folder = Path(td)
            subprocess.run([sys.executable, CLI, "build", folder], check=True)
            archive, = folder.glob("*.zip")
            digest = hashlib.sha256(archive.read_bytes()).hexdigest()
            report = json.loads(archive.with_suffix(".cdx.json").read_bytes())
            component = report["metadata"]["component"]
            self.assertEqual(component["hashes"][0]["content"], digest)
            self.assertEqual(component["bom-ref"], subprocess.check_output(
                ["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip())
            lock = json.loads((ROOT / "third_party/pstack.lock.json").read_bytes())
            vendor, robot = report["components"]
            self.assertEqual(vendor["version"], lock["revision"])
            self.assertEqual(vendor["licenses"][0]["license"]["id"], lock["license"])
            self.assertEqual(robot["name"], "robotframework")
            dest = folder / "kit"
            cmd = [sys.executable, CLI, "install", archive, dest]

            def refused(value):
                result = subprocess.run([*cmd, value], capture_output=True)
                self.assertNotEqual(result.returncode, 0)

            refused("0" * 64)
            self.assertFalse(dest.exists())
            subprocess.run([*cmd, digest], check=True)
            self.assertFalse((dest / "records").exists())
            self.assertTrue((dest / "CHANGELOG.md").is_file())
            for notice in ("LICENSE", "THIRD_PARTY_NOTICES.md", "third_party/pstack/LICENSE"):
                with self.subTest(notice=notice):
                    self.assertEqual((dest / notice).read_bytes(), (ROOT / notice).read_bytes())
            subprocess.run(["pwsh", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                            dest / "scripts/Invoke-AIWorkflow.ps1", "-Action", "Validate"], check=True)
            refused(digest)
            with zipfile.ZipFile(archive, "a") as out:
                out.writestr("docs/../../outside", "unsafe")
            cmd[-1] = folder / "other"
            refused(hashlib.sha256(archive.read_bytes()).hexdigest())
            self.assertFalse((folder / "outside").exists())

    def test_upgrade(self):
        with tempfile.TemporaryDirectory() as td:
            folder = Path(td)
            project = folder / "app"
            project.mkdir()
            pin = project / "software-workflow.json"
            original = json.dumps(dict(schemaVersion=1, workflowVersion="0.1.0",
                                       workflowRoot="old", packageFingerprint="a"*64)).encode()
            pin.write_bytes(original)
            subprocess.run([sys.executable, CLI, "build", folder], check=True)
            archive, = folder.glob("*.zip")
            dest = folder / "new"
            cmd = [sys.executable, CLI, "upgrade", archive, dest,
                   hashlib.sha256(archive.read_bytes()).hexdigest(), project]
            plan = json.loads(subprocess.check_output(cmd))
            self.assertFalse(dest.exists())
            self.assertEqual(original, pin.read_bytes())
            apply = [*cmd, "--target-fingerprint", plan["target"]["fingerprint"],
                     "--expected-pin", plan["pinHash"]]
            for invalid in ([*apply[:-1], "0"*64], [*cmd[:4], project / "kit", *cmd[5:]]):
                self.assertNotEqual(subprocess.run(invalid, capture_output=True).returncode, 0)
            self.assertFalse(dest.exists())
            self.assertEqual(original, pin.read_bytes())
            result = json.loads(subprocess.check_output(apply))
            self.assertEqual(Path(json.loads(pin.read_bytes())["workflowRoot"]), dest)
            subprocess.run(["pwsh", "-NoProfile", "-File", dest / "scripts/Update-WorkflowProject.ps1",
                            "-ProjectRoot", project, "-Action", "Rollback", "-ExpectedPinHash",
                            result["pinHash"], "-BackupId", result["backupId"]], check=True)
            self.assertEqual(original, pin.read_bytes())
