"""Promote signed content between two isolated test environments."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
from deploy_local import arguments, deploy, digest, regular, verify


def environment(path):
    root = path.resolve(strict=True)
    marker = root / ".workflow-test-target"
    if not regular(marker) or marker.read_text().strip() != "isolated-test":
        raise ValueError("Unmarked test directory")
    return root


def main():
    cli = arguments()
    for field in ("source", "target", "approval", "approver-trust"):
        cli.add_argument("--" + field, required=True, type=Path)
    for field in ("decision", "approver"):
        cli.add_argument("--" + field, required=True)
    cli.add_argument("--plan", action="store_true")
    args = cli.parse_args()
    source, target = environment(args.source), environment(args.target)
    if (source == target or source in target.parents or target in source.parents
            or not args.decision.strip() or args.approver == args.identity
            or args.trust.samefile(args.approver_trust)):
        cli.error("Use distinct environments and approval authorities")
    sha = digest(args.artifact)
    staged = source / sha
    if (not regular(source / "current") or (source / "current").read_text() != sha
            or not regular(staged) or digest(staged) != sha):
        cli.error("Source does not serve this artifact")
    verify(args, staged)
    pointer = target / "current"
    args.expected_previous = pointer.read_text() if regular(pointer) else None
    statement = dict(schema=1, revision=args.revision, build=args.build, artifactSHA256=sha,
                     sbomSHA256=digest(args.sbom), probeSHA256=digest(args.probe),
                     builder=args.identity, approver=args.approver, decision=args.decision,
                     source=str(source), target=str(target), previous=args.expected_previous)
    payload = json.dumps(statement, sort_keys=True).encode()
    if args.plan:
        with args.approval.open("xb") as request:
            request.write(payload)
        return
    result = dict(statement, passed=False, samplesPassed=0, recovery="none")
    with args.report.open("x", encoding="utf-8") as report:
        try:
            if args.approval.read_bytes() != payload:
                raise ValueError("Promotion plan changed")
            subprocess.run(["ssh-keygen", "-Y", "verify", "-f", args.approver_trust,
                            "-I", args.approver, "-n", "workflow-test-promotion",
                            "-s", str(args.approval) + ".sig"], input=payload, check=True, timeout=30)
            args.samples, args.interval = 3, 1
            args.approved = (sha, statement["probeSHA256"])
            args.artifact = staged
            with tempfile.TemporaryDirectory() as directory:
                probe = Path(directory) / "approved.py"
                probe.write_bytes(args.probe.read_bytes())
                args.probe = probe
                deploy(args, result)
            result["passed"] = True
        finally:
            json.dump(result, report, indent=2)


if __name__ == "__main__":
    main()
