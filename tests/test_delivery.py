import json
import sys
from test_artifact import SignedFixture, SCRIPTS


class Delivery(SignedFixture):
    def test_restore(self):
        target = self.root / "target"
        target.mkdir()
        cmd = [sys.executable, SCRIPTS / "deploy_local.py", *self.inputs,
               *self.trust, "--probe", "probe.py", "--target", target,
               "--decision", "fixture", "--samples", "2", "--report"]
        self.write("probe.py", "raise SystemExit(1)")
        self.execute(*cmd, "refused", ok=False)
        self.assertFalse((target / "current").exists())
        self.write("target/.workflow-test-target", "isolated-test")
        self.execute(*cmd, "withdraw", ok=False)
        self.assertFalse((target / "current").exists())
        self.write("probe.py", "import sys, pathlib\nassert pathlib.Path(sys.argv[1]).read_bytes() == b'release'")
        self.execute(*cmd, "good")
        previous = (target / "current").read_text()
        self.write("package", "second")
        self.inputs[-1] = "second"
        self.execute(sys.executable, SCRIPTS / "artifact.py", "sign", *self.inputs,
                     "--key", "fixture")
        self.execute(*cmd, "bad", "--manifest", "second", ok=False)
        self.assertEqual(json.loads((self.root / "bad").read_text())["recovery"], "restored")
        self.assertEqual((target / "current").read_text(), previous)
        self.assertEqual((target / previous).read_bytes(), b"release")
