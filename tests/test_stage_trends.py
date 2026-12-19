import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from scripts.stage_trends import report


class Trends(unittest.TestCase):
    def test_local_only(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            for index, end in enumerate(["03", "07", "00"]):
                folder = root / ".workflow-evidence/dispatch/private" / str(index)
                folder.mkdir(parents=True)
                (folder / "brief.json").write_text(json.dumps(dict(stageId="test-design",
                    runId="private", inputFingerprint="private")))
                (folder / "execution.json").write_text(json.dumps(dict(
                    startedUtc="2026-01-01T00:00:01Z", finishedUtc=f"2026-01-01T00:00:{end}Z")))
            output = report(root)
            self.assertIn("test-design | 2 | 2 | 4.00 | ====================", output)
            self.assertIn("observations: 1", output)
            self.assertIn("| missing", output)
            self.assertNotIn("private", output)
