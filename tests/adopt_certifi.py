"""Run offline against an installed pip with bundled Certifi tests. Never edit the installation."""
import hashlib
import json
from pathlib import Path
import shutil
import tempfile

import pip
from pip._vendor import certifi

from test_adoption import adopt, run, toolkit


def manifest(folder):
    return {path.relative_to(folder).as_posix(): hashlib.sha256(path.read_bytes()).hexdigest()
            for path in folder.rglob("*") if path.is_file() and "__pycache__" not in path.parts}


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def exercise(root):
    source = Path(certifi.__file__).parent
    original = manifest(source)
    require("tests/test_certify.py" in original, "Use a pip distribution including Certifi tests")
    target = root / "pip/_vendor/certifi"
    shutil.copytree(source, target, ignore=shutil.ignore_patterns("__pycache__"))
    # The isolated interpreter must resolve the disposable package, never the installed copy.
    gate = root / "ci/verify.ps1"
    gate.parent.mkdir()
    gate.write_text("""$ErrorActionPreference = 'Stop'
python -I -B -S -c @'
from pathlib import Path
import sys, unittest
sys.path.insert(0, str(Path.cwd()))
from pip._vendor import certifi
if Path(certifi.__file__).resolve() != Path('pip/_vendor/certifi/__init__.py').resolve():
    raise SystemExit('Wrong copy')
suite = unittest.defaultTestLoader.loadTestsFromName('pip._vendor.certifi.tests.test_certify')
if suite.countTestCases() < 3 or not unittest.TextTestRunner().run(suite).wasSuccessful():
    raise SystemExit(1)
'@
exit $LASTEXITCODE
""", encoding="utf-8")
    (root / ".gitattributes").write_text("* -text\n")
    (root / ".gitignore").write_text(".workflow-evidence/\nsoftware-workflow.json\nrecords/WI-001/ai-workflow/\n")

    def git(*args, success=True):
        return run(root, "git", *args, success=success).strip()

    git("init", "-q")
    git("config", "user.name", "Adoption test")
    git("config", "user.email", "fixture@example.invalid")
    git("add", ".")
    git("commit", "-qm", "Existing application and verification command")
    baseline = git("rev-parse", "HEAD")
    verify = ("pwsh", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", gate)
    run(root, *verify)
    plan = json.loads(adopt(root))
    require(plan["gitPolicy"] == "review custom gate", "Gate was not flagged for review")
    require(not git("diff", "--name-only", baseline), "Existing tracked files changed")
    item = root / "records/WI-001"
    (item / "requirements.md").write_text(
        "| REQ-001 | Existing tests | Preserve bundle access and typing metadata. |\n")
    setup = json.loads(toolkit(root, "Invoke-AIWorkflow", "-Action", "Initialize",
                               "-Id", "WI-001", "-RiskTier", "A", "-RequireTraceability"))
    require(setup["humanReleaseDecision"] == "pending", "Unexpected decision")
    health = json.loads(toolkit(root, "Test-WorkflowHealth", "-Id", "WI-001"))
    require(health["healthy"] and not health["releaseAuthorized"], "Unexpected health")
    toolkit(root, "Install-CommitPolicy", "-CheckScript", "ci/verify.ps1")
    git("add", "records", ".devsecops", "ci")
    # Stage an empty certificate file while leaving the working copy intact.
    bundle = "pip/_vendor/certifi/cacert.pem"
    empty = git("rev-parse", "HEAD:pip/_vendor/certifi/py.typed")
    require(git("cat-file", "-s", empty) == "0", "Expected an empty marker")
    git("update-index", "--cacheinfo", f"100644,{empty},{bundle}")
    run(root, *verify)
    failed = git("commit", "-m", "test(WI-001): Exercise broken staged package", success=False)
    require("test_read_contents" in failed and git("rev-parse", "HEAD") == baseline,
            "Expected a staged content failure")
    git("add", bundle)
    toolkit(root, "Commit-WorkItem", "-Id", "WI-001", "-Type", "test",
            "-Summary", "Adopt existing package verification", "-CheckScript", "ci/verify.ps1")
    require(not git("status", "--porcelain"), "Uncommitted changes after adoption")
    require(not git("diff", "--name-only", "--diff-filter=MDTR", baseline, "HEAD"), "Baseline changed")
    require(manifest(target) == original == manifest(source), "Unexpected package changes")
    receipts = [json.loads(p.read_text(encoding="utf-8-sig"))
                for p in (root / ".workflow-evidence").glob("commit-*/gate.json")]
    require(len(receipts) == 2 and any(r["tree"] == git("rev-parse", "HEAD^{tree}") and
            r["exitCode"] == 0 for r in receipts) and any(r["exitCode"] != 0 for r in receipts),
            "Missing gate evidence")
    print(json.dumps(dict(pip=pip.__version__, certifi=certifi.__version__, files=len(original),
                          baselineTree=git("rev-parse", baseline + "^{tree}"),
                          gateExitCodes=sorted(r["exitCode"] for r in receipts),
                          release=setup["humanReleaseDecision"]), indent=2))


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as folder:
        exercise(Path(folder))
