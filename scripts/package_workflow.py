"""Build committed toolkit candidates or install a verified archive alongside existing kits."""
import argparse
import hashlib
import io
import json
import re
import stat
import subprocess
import tempfile
from pathlib import Path
from zipfile import BadZipFile, ZipFile

ROOT = Path(__file__).resolve().parents[1]
FILES = (".gitattributes", "AGENTS.md", "workflow-package.json", "requirements-robot.txt",
         "LICENSE", "THIRD_PARTY_NOTICES.md", "CHANGELOG.md", "scripts", "roles", "templates", "docs", "skills", "third_party")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def vendor_inventory(archive):
    prefix = "third_party/pstack/"
    lock = json.loads(archive.read("third_party/pstack.lock.json"))
    revision = lock["revision"]
    notices = archive.read("THIRD_PARTY_NOTICES.md").decode()
    if (lock["repository"] != "https://github.com/cursor/plugins"
            or lock["sourceDirectory"] != "pstack" or lock["license"] != "MIT"
            or not re.fullmatch("[a-f0-9]{40}", revision)
            or f'{lock["repository"]}/tree/{revision}/pstack' not in notices):
        raise ValueError("Review pstack provenance and notices")
    expected = {prefix + row["path"]: row["sha256"].lower() for row in lock["files"]}
    actual = [name for name in archive.namelist() if name.startswith("third_party/")
              and not name.endswith("/") and name != "third_party/pstack.lock.json"]
    if (prefix + "LICENSE" not in expected or len(expected) != len(lock["files"])
            or sorted(actual) != sorted(expected)):
        raise ValueError("Unaccounted vendor files or missing license")
    for path, digest in expected.items():
        if hashlib.sha256(archive.read(path)).hexdigest() != digest:
            raise ValueError("Vendored file differs from lock")
    license_text = archive.read(prefix + "LICENSE").decode()
    if "MIT License" not in license_text or "Copyright (c) 2026 Lauren Tan" not in license_text:
        raise ValueError("Review upstream attribution")
    return dict(name="pstack", revision=revision, license=lock["license"],
                origin=lock["repository"], files=len(actual))


def inventory(package, revision, checksum, version):
    vendor = vendor_inventory(package)
    requirement = package.read("requirements-robot.txt").decode().strip()
    pin = re.fullmatch(r"robotframework==([0-9]+(?:\.[0-9]+)+)", requirement)
    if not pin:
        raise ValueError("Update inventory for changed requirements")
    return {
        "bomFormat": "CycloneDX", "specVersion": "1.5", "version": 1,
        "metadata": {"component": {
            "type": "application", "name": "software-development-workflow", "version": version,
            "bom-ref": revision, "hashes": [{"alg": "SHA-256", "content": checksum}],
            "properties": [{"name": "workflow:git:revision", "value": revision}]
        }},
        "components": [
            {"type": "library", "name": vendor["name"], "version": vendor["revision"],
             "licenses": [{"license": {"id": vendor["license"]}}],
             "externalReferences": [{"type": "vcs", "url": vendor["origin"]}],
             "properties": [{"name": "workflow:vendored:files", "value": str(vendor["files"])}]},
            {"type": "framework", "name": "robotframework", "version": pin[1], "scope": "optional",
             "purl": "pkg:pypi/robotframework@" + pin[1]}
        ]
    }


def build(folder):
    revision = git("rev-parse", "HEAD").decode().strip()
    version = json.loads(git("show", revision + ":workflow-package.json"))["version"]
    notes = git("show", revision + ":CHANGELOG.md").decode().splitlines()
    if not re.fullmatch(r"\d+\.\d+\.\d+", version) or f"## {version}" not in notes:
        raise ValueError("Missing version or matching changelog")
    folder.mkdir(parents=True, exist_ok=True)
    target = folder / f"workflow-{version}-{revision}.zip"
    digest = target.with_suffix(".zip.sha256")
    sbom = target.with_suffix(".cdx.json")
    if sbom.exists():
        raise FileExistsError(sbom)
    if digest.exists():
        raise FileExistsError(digest)
    data = git("archive", "--format=zip", revision, "--", *FILES)
    with ZipFile(io.BytesIO(data)) as package:
        report = inventory(package, revision, hashlib.sha256(data).hexdigest(), version)
    with target.open("xb") as output:
        output.write(data)
    with digest.open("x", encoding="ascii") as output:
        output.write(f"{hashlib.sha256(data).hexdigest()}  {target.name}\n")
    with sbom.open("x", encoding="utf8") as output:
        json.dump(report, output, indent=2)
    print(target)


def install(archive, destination, trusted):
    data = archive.read_bytes()
    if hashlib.sha256(data).hexdigest() != trusted.lower():
        raise ValueError("Archive digest mismatch")
    if destination.exists() or destination.is_symlink():
        raise FileExistsError(destination)
    with ZipFile(io.BytesIO(data)) as package, tempfile.TemporaryDirectory(dir=destination.parent) as td:
        staged = Path(td) / "kit"
        staged.mkdir()
        seen = set()
        size = 0
        for entry in package.infolist():
            name = entry.filename.removesuffix("/")
            parts = name.split("/")
            size += entry.file_size
            if (size > 256 * 1024 * 1024 or name.casefold() in seen or parts[0] not in FILES
                    or stat.S_ISLNK(entry.external_attr >> 16) or "\\" in name or ":" in name
                    or any(not p or p.endswith((".", " ")) or re.fullmatch(r"(?i)(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?", p)
                           for p in parts)):
                raise ValueError("Unsafe or oversized package")
            seen.add(name.casefold())
            if not entry.is_dir():
                path = staged.joinpath(*parts)
                path.parent.mkdir(parents=True, exist_ok=True)
                with path.open("xb") as output:
                    output.write(package.read(entry))
        if not (staged / "scripts/Invoke-AIWorkflow.ps1").is_file():
            raise ValueError("Incomplete toolkit")
        staged.rename(destination)


def run_kit(folder, script, *args):
    output = subprocess.check_output([
        "pwsh", "-NoProfile", "-NonInteractive", "-File", folder / "scripts" / script, *args
    ])
    return json.loads(output.decode("utf-8-sig"))


def upgrade(args):
    project = args.project.resolve(strict=True)
    destination = args.destination.resolve()
    if destination.is_relative_to(project) or args.destination.exists() or args.destination.is_symlink():
        raise ValueError("Choose a new directory outside the project")
    if bool(args.expected_pin) != bool(args.target_fingerprint):
        raise ValueError("Provide both reviewed hashes or neither")
    with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
        staged = Path(temp) / "kit"
        install(args.archive, staged, args.trusted_sha256)
        if run_kit(staged, "Invoke-AIWorkflow.ps1", "-Action", "Validate").get("valid") is not True:
            raise ValueError("Invalid toolkit")
        migration = ("Update-WorkflowProject.ps1", "-ProjectRoot", project)
        plan = run_kit(staged, *migration, "-Action", "Plan")
        if not args.expected_pin:
            print(json.dumps(dict(plan, destination=str(destination)), indent=2))
            return
        if (plan["unfinished"] or plan["pinHash"] != args.expected_pin
                or plan["target"]["fingerprint"] != args.target_fingerprint):
            raise ValueError("Unfinished work or changed upgrade plan")
        staged.rename(destination)
    result = run_kit(destination, *migration, "-Action", "Apply", "-ExpectedPinHash",
                     args.expected_pin, "-TargetFingerprint", args.target_fingerprint)
    print(json.dumps(dict(result, destination=str(destination)), indent=2))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    commands = cli.add_subparsers(dest="command", required=True)
    commands.add_parser("build").add_argument("folder", type=Path)
    for name in ("install", "upgrade"):
        setup = commands.add_parser(name)
        setup.add_argument("archive", type=Path)
        setup.add_argument("destination", type=Path)
        setup.add_argument("trusted_sha256")
        if name == "upgrade":
            setup.add_argument("project", type=Path)
            setup.add_argument("--expected-pin")
            setup.add_argument("--target-fingerprint")
    args = cli.parse_args()
    try:
        if args.command == "build":
            build(args.folder)
        elif args.command == "upgrade":
            upgrade(args)
        else:
            install(args.archive, args.destination, args.trusted_sha256)
    except (OSError, ValueError, BadZipFile, subprocess.CalledProcessError) as error:
        cli.error(str(error))
