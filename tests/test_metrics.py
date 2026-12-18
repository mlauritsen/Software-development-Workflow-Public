import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


class Metrics(unittest.TestCase):
    def test_summary(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            folder = root / "records/WI-001"
            folder.mkdir(parents=True)
            (folder / "work-item.md").write_text("REQ-001")
            history = root / ".workflow-evidence/history/demo/project" / ("a" * 40)
            history.mkdir(parents=True)
            for n, result in enumerate(["failure", "success"], 1):
                (history / f"1-{n}.json").write_text(json.dumps(dict(
                    revision=history.name, repository="demo/project", runId=1, attempt=n,
                    workflow="devsecops.yml", seconds=n * 20, conclusion=result)))
            (history / "broken.json").write_text("{}")
            queue = root / ".workflow-evidence/dispatch/WI-001/first"
            queue.mkdir(parents=True)
            (queue / "execution.json").write_text('{"outcome":"timeout"}')
            output = subprocess.check_output([sys.executable, "-B", Path(__file__).resolve().parents[1]
                                               / "scripts/workflow_metrics.py", root])
            report = json.loads(output)
            self.assertEqual(report["ci"]["devsecops.yml"]["medianSeconds"], 40)
            self.assertEqual(report["ci"]["devsecops.yml"]["failed"], 0)
            self.assertEqual(report["rejected"], 1)
            self.assertEqual(report["items"]["WI-001"]["dispatchFailures"], 1)
            self.assertIsNone(report["items"]["WI-001"]["deliverySeconds"])
