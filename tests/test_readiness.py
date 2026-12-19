import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from release_readiness import report, SECURITY


class Readiness(unittest.TestCase):
    def test_missing_stale_or_failed_evidence(self):
        sha = "a" * 40
        evidence = dict(revision=sha, unresolvedRisks=[],
                        decision=dict(status="approved", owner="fixture", record="fixture"))
        run = dict(path=SECURITY, head_sha=sha, head_branch="main", event="workflow_dispatch",
                   display_title="Verify merge " + sha, conclusion="success", check_suite_id=4)
        check = dict(name="security", head_sha=sha, check_suite={"id": 4}, app={"id": 15368},
                     conclusion="success")

        def ready(e=evidence, r=run, c=check):
            result = report(sha, e, {"security"}, [r], [c] if c else [])
            self.assertFalse(result["releaseAuthorized"])
            return result["evidenceComplete"]

        self.assertTrue(ready())
        self.assertFalse(ready(c=None))
        self.assertFalse(ready(c=dict(check, conclusion="failure")))
        self.assertFalse(ready(c=dict(check, app={"id": 2})))
        self.assertFalse(ready(r=dict(run, display_title="Verify merge " + "b" * 40)))
        self.assertFalse(ready(e=dict(evidence, decision={})))
        self.assertFalse(ready(e=dict(evidence, unresolvedRisks=["open"])))
        with self.assertRaises(ValueError):
            ready(e=dict(evidence, revision="b" * 40))
