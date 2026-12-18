"""Sign a detached, reproducible release statement using an external SSH identity."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("action", choices=["sign", "verify"])
    for name in ("artifact", "manifest", "sbom"):
        cli.add_argument("--" + name, type=Path, required=True)
    for name in ("revision", "build"):
        cli.add_argument("--" + name, required=True)
    for name in ("key", "trust", "identity"):
        cli.add_argument("--" + name)
    args = cli.parse_args()
    if not re.fullmatch("[0-9a-f]{40}|[0-9a-f]{64}", args.revision) or not args.build.strip():
        cli.error("Expected a full revision and build identifier")
    if not args.artifact.stat().st_size or not args.sbom.stat().st_size:
        cli.error("Empty artifact or SBOM")
    statement = {"schema": 1, "source": args.revision, "build": args.build,
                 "artifactSHA256": digest(args.artifact), "sbomSHA256": digest(args.sbom)}
    payload = json.dumps(statement, sort_keys=True).encode()
    signature = Path(str(args.manifest) + ".sig")
    if args.action == "sign":
        if not args.key or signature.exists():
            cli.error("Specify a signing identity and a fresh manifest path")
        signed = subprocess.run(["ssh-keygen", "-Y", "sign", "-f", args.key, "-n", "workflow-release"],
                                input=payload, stdout=subprocess.PIPE, check=True)
        with args.manifest.open("xb") as stream:
            stream.write(payload)
        with signature.open("xb") as stream:
            stream.write(signed.stdout)
    else:
        if not args.trust or not args.identity or payload != args.manifest.read_bytes():
            cli.error("Missing trust settings or provenance mismatch")
        subprocess.run(["ssh-keygen", "-Y", "verify", "-f", args.trust, "-I", args.identity,
                        "-n", "workflow-release", "-s", str(signature)], input=payload, check=True)
    print(payload.decode())


if __name__ == "__main__":
    main()
