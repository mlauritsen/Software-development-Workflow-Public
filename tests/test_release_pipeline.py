import json
import sys
from test_artifact import SignedFixture, SCRIPTS


class Pipeline(SignedFixture):
    def test_validation_and_delivery(self):
        target = self.root / "target"
        target.mkdir()
        self.write("target/.workflow-test-target", "isolated-test")
        cmd = [sys.executable, SCRIPTS / "release_pipeline.py", *self.inputs,
               *self.trust, "--probe", "probe.py", "--target", target,
               "--decision", "synthetic", "--report"]
        self.write("probe.py", "raise SystemExit(1)")
        self.execute(*cmd, "blocked", ok=False)
        self.assertFalse((target / "current").exists())
        self.write("probe.py", "import sys, pathlib\nassert pathlib.Path(sys.argv[1]).read_bytes()==b'release'")
        self.execute(*cmd, "passed", "--key", "fixture", "--manifest", "new")
        state = json.loads((self.root / "passed/pipeline.json").read_text())
        self.assertTrue(state["passed"])
        self.assertEqual((target / "current").read_text(), state["artifactSHA256"])
        self.write("probe.py", "import sys, pathlib\nassert pathlib.Path(sys.argv[1]).name == 'release'")
        self.execute(*cmd, "rollback", ok=False)
        self.assertEqual(json.loads((self.root / "rollback/delivery.json").read_text())["recovery"], "restored")
