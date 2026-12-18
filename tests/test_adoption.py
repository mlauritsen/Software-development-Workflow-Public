"""Offline regression tests for onboarding an existing project."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"


def run(root, *args, success=True):
    process = subprocess.run(args, cwd=root, capture_output=True, text=True)
    if (process.returncode == 0) != success:
        raise AssertionError(f"Unexpected exit {process.returncode}: {process.stdout} {process.stderr}")
    return process.stdout + (process.stderr if not success else "")


def toolkit(root, script, *args, success=True):
    return run(root, "pwsh", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
               SCRIPTS / (script + ".ps1"), "-ProjectRoot", root, *args, success=success)


def adopt(root, success=True):
    return toolkit(root, "Initialize-SoftwareProject", "-Name", "Existing package",
                   "-RiskTier", "A", "-PipelineProvider", "Portable", success=success)


class ExistingProject(unittest.TestCase):
    def test_conflict_before_pipeline_generation(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            records = root / "records"
            records.write_bytes(b"existing file")
            self.assertIn("Unsafe records destination", adopt(root, success=False))
            self.assertEqual(list(root.iterdir()), [records])
            self.assertEqual(records.read_bytes(), b"existing file")

    def test_linked_records(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "project"
            root.mkdir()
            outside = root.parent / "outside"
            outside.mkdir()
            if os.name == "nt":
                run(root, "pwsh", "-NoProfile", "-Command",
                    "New-Item -ItemType Junction -Path records -Target (Resolve-Path ../outside).Path")
            else:
                (root / "records").symlink_to(outside, target_is_directory=True)
            self.assertIn("Unsafe records destination", adopt(root, success=False))
            self.assertFalse(list(outside.iterdir()))
            self.assertFalse((root / "ci").exists())

    def test_preserve_custom_gate_and_existing_records(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            run(root, "git", "init", "-q")
            paths = ["ci/verify.ps1", "records/.gitattributes", "records/WI-002/notes.md",
                     ".github/workflows/existing.yml"]
            for name in paths:
                file = root / name
                file.parent.mkdir(parents=True, exist_ok=True)
                file.write_bytes(b"# existing\r\n")
            self.assertEqual(json.loads(adopt(root))["gitPolicy"], "review custom gate")
            self.assertIn("Refusing to overwrite", adopt(root, success=False))
            for name in paths:
                self.assertEqual((root / name).read_bytes(), b"# existing\r\n")
            self.assertFalse((root / ".git/hooks/commit-msg").exists())
