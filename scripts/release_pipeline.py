"""Validate a signed delivery and optionally promote to a marked test directory."""
import json
from pathlib import Path
import subprocess
import sys

sys.dont_write_bytecode = True
from artifact import digest
from validate_environment import arguments


def run(script, *options):
    subprocess.run([sys.executable, "-E", "-s", "-B", Path(__file__).with_name(script), *options],
                   check=True)


def main():
    cli = arguments()
    cli.description = __doc__
    cli.add_argument("--key", type=Path)
    cli.add_argument("--target", type=Path)
    cli.add_argument("--decision")
    args = cli.parse_args()
    if (args.target is not None) != bool((args.decision or "").strip()):
        cli.error("Supply both the approved test target and decision")
    args.report.mkdir()
    manifest = ["--artifact", args.artifact, "--revision", args.revision,
                "--sbom", args.sbom, "--build", args.build, "--manifest", args.manifest]
    verify = [*manifest, "--trust", args.trust, "--identity", args.identity,
              "--probe", args.probe, "--timeout", str(args.timeout)]
    state = dict(build=args.build, revision=args.revision, passed=False, stage="sign")
    with (args.report / "pipeline.json").open("x", encoding="utf-8") as report:
        try:
            if args.key:
                run("artifact.py", "sign", *manifest, "--key", args.key)
            state["stage"] = "validate"
            inputs = (args.artifact, args.sbom, args.manifest, args.probe, args.trust)
            before = [digest(path) for path in inputs]
            validation = args.report / "validation.json"
            run("validate_environment.py", *verify, "--report", validation)
            evidence = json.loads(validation.read_text(encoding="utf-8"))
            if (evidence["passed"] is not True or evidence["artifactSHA256"] != before[0]
                    or evidence["probeSHA256"] != before[3]
                    or [digest(path) for path in inputs] != before):
                raise ValueError("Changed release inputs")
            state["artifactSHA256"] = before[0]
            if args.target:
                state["stage"] = "deliver"
                delivery = args.report / "delivery.json"
                run("deploy_local.py", *verify, "--target", args.target, "--decision",
                    args.decision, "--report", delivery)
                delivered = json.loads(delivery.read_text(encoding="utf-8"))
                if delivered["passed"] is not True or delivered["artifactSHA256"] != before[0]:
                    raise ValueError("Unexpected delivery")
            state["passed"] = True
        finally:
            json.dump(state, report, indent=2)


if __name__ == "__main__":
    main()
