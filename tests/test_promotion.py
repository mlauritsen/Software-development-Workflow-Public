import json
import sys
from test_artifact import SignedFixture, SCRIPTS


class Promotion(SignedFixture):
    def test_approval_health_and_rollback(self):
        self.execute("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", "reviewer")
        self.write("approvers", "owner " + (self.root / "reviewer.pub").read_text())
        for folder in ("source", "acceptance"):
            (self.root / folder).mkdir()
            self.write(folder + "/.workflow-test-target", "isolated-test")
        self.write("probe.py", "import pathlib,sys\nassert pathlib.Path(sys.argv[1]).read_bytes() == b'release'")
        args = [*self.inputs, *self.trust, "--probe", "probe.py"]
        self.execute(sys.executable, SCRIPTS / "deploy_local.py", *args, "--target", "source",
                     "--decision", "synthetic", "--samples", "2", "--report", "stage")
        cmd = [sys.executable, SCRIPTS / "promote_test.py", *args, "--source", "source",
               "--target", "acceptance", "--decision", "test42", "--approver", "owner",
               "--approver-trust", "approvers", "--approval", "request", "--report"]
        self.execute(*cmd, "planned", "--plan")
        self.execute(*cmd, "unsigned", ok=False)
        self.assertFalse((self.root / "acceptance/current").exists())
        self.execute("ssh-keygen", "-Y", "sign", "-f", "reviewer", "-n", "workflow-test-promotion", "request")
        self.execute(*cmd, "successful")
        pointer = self.root / "acceptance/current"
        previous = pointer.read_text()
        self.execute(*cmd, "stale", ok=False)
        self.write("package", "second")
        self.inputs[-1] = "second"
        self.execute(sys.executable, SCRIPTS / "artifact.py", "sign", *self.inputs, "--key", "fixture")
        self.write("stage.py", "import sys,pathlib\nassert pathlib.Path(sys.argv[1]).read_bytes() == b'second'")
        self.execute(sys.executable, SCRIPTS / "deploy_local.py", *self.inputs, *self.trust, "--probe",
                     "stage.py", "--target", "source", "--decision", "test", "--samples", "2", "--report", "next")
        cmd[cmd.index("manifest")] = "second"
        cmd[cmd.index("request")] = "request2"
        self.execute(*cmd, "second-plan", "--plan")
        self.execute("ssh-keygen", "-Y", "sign", "-f", "reviewer", "-n", "workflow-test-promotion", "request2")
        self.execute(*cmd, "unhealthy", ok=False)
        self.assertEqual(json.loads((self.root / "unhealthy").read_text())["recovery"], "restored")
        self.assertEqual(pointer.read_text(), previous)
