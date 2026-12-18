import json
import sys
from test_artifact import SignedFixture, SCRIPTS


class Environment(SignedFixture):
    def test_disposable(self):
        cmd = [sys.executable, SCRIPTS / "validate_environment.py", *self.inputs,
               *self.trust, "--probe", "probe.py", "--report"]
        self.write("probe.py", """import os, sys
from pathlib import Path
assert Path(sys.argv[1]).read_bytes() == b'release'
assert Path(sys.argv[1]).parent == Path.cwd()
assert 'PATH' not in os.environ
""")
        self.execute(*cmd, "result")
        self.assertTrue(json.loads((self.root / "result").read_text())["passed"])
        self.write("probe.py", "raise SystemExit(2)")
        self.execute(*cmd, "failed", ok=False)
        self.assertFalse(json.loads((self.root / "failed").read_text())["passed"])
