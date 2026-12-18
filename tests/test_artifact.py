"""Exercise release signing with a disposable fixture identity."""
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"


@unittest.skipUnless(shutil.which("ssh-keygen"), "OpenSSH is required")
class SignedFixture(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.execute("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", "fixture")
        self.write("trust", "builder " + (self.root / "fixture.pub").read_text())
        self.write("package", "release")
        self.write("bom", '{"packages": []}')
        self.inputs = ["--artifact", "package", "--sbom", "bom", "--revision", "a"*40,
                       "--build", "42", "--manifest", "manifest"]
        self.trust = ["--identity", "builder", "--trust", "trust"]
        self.execute(sys.executable, SCRIPTS / "artifact.py", "sign", *self.inputs,
                     "--key", "fixture")

    def execute(self, *cmd, ok=True):
        result = subprocess.run(cmd, cwd=self.root, capture_output=True, timeout=20)
        self.assertEqual(result.returncode == 0, ok, result.stderr)
        return result

    def write(self, name, text):
        (self.root / name).write_text(text, encoding="utf-8")


class Provenance(SignedFixture):
    def test_signature_and_inputs(self):
        cmd = [sys.executable, SCRIPTS / "artifact.py", "verify", *self.inputs, *self.trust]
        self.execute(*cmd)
        self.execute(*cmd, "--identity", "stranger", ok=False)
        self.execute(*cmd, "--build", "43", ok=False)
        for name in ("package", "bom", "manifest", "manifest.sig"):
            path = self.root / name
            original = path.read_bytes()
            self.write(name, "modified")
            self.execute(*cmd, ok=False)
            path.write_bytes(original)
