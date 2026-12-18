"""Replay the count example from its reviewed, synthetic source bundle."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1] / "records/WI-028"


class Reference(unittest.TestCase):
    def test_replay(self):
        data = json.loads((ROOT / "source.json").read_text(encoding="utf-8"))
        run = json.loads((ROOT / "reference.json").read_text(encoding="utf-8"))
        self.assertEqual(len({s["actorId"] for s in run["stages"]}), 8)
        self.assertEqual(len(run["stages"]), 15)
        self.assertTrue(run["validation"]["readyForHumanReview"])
        self.assertFalse(run["validation"]["releaseAuthorized"])
        for name, text in data.items():
            self.assertEqual(hashlib.sha256(text.encode()).hexdigest(), run["sources"][name])
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "count_args.py"
            path.write_bytes(data[path.name].encode())
            for args in ([], ["", "-x", "private"]):
                out = subprocess.run([sys.executable, "-I", path, *args], check=True,
                                     cwd=folder, capture_output=True, text=True, timeout=10)
                self.assertEqual(out.stdout, f"{len(args)}\n")
                self.assertEqual(out.stderr, "")


if __name__ == "__main__":
    unittest.main()
