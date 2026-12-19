"""Detect pstack changes. Never extract archive paths or execute candidate content."""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
VENDOR = ROOT / "third_party"
LOCK = VENDOR / "pstack.lock.json"


def digest(data):
    return hashlib.sha256(data).hexdigest().upper()


def latest():
    value = subprocess.check_output(["gh", "api", "repos/cursor/plugins/commits?path=pstack&per_page=1",
                                     "--jq", ".[0].sha"], text=True).strip()
    if not re.fullmatch("[a-f0-9]{40}", value):
        raise ValueError("Invalid upstream revision")
    return value


def validate(root):
    # Only execute the trusted local adapter against data in the temporary tree.
    subprocess.run(["pwsh", "-NoProfile", "-NonInteractive", "-Command",
        """$ErrorActionPreference='Stop'
        . ./scripts/Workflow.Common.ps1
        . ./scripts/Pstack.Common.ps1
        $plan = Get-Content -Raw roles/workflow.json | ConvertFrom-Json
        $null = Get-PstackIntegration (Get-Location).Path $plan.stages.id"""],
        cwd=root, check=True)


def proposal(archive, expected, revision):
    if not re.fullmatch("[a-f0-9]{40}", revision):
        raise ValueError("Invalid revision")
    lock = json.loads(LOCK.read_bytes())
    validate(ROOT)
    changed = []
    with tempfile.TemporaryDirectory() as tmp, archive.open("rb") as stream:
        actual = hashlib.file_digest(stream, "sha256").hexdigest().upper()
        if actual != expected.upper():
            raise ValueError("Archive checksum mismatch")
        root = Path(tmp)
        for name in ("roles/workflow.json", "roles/pstack.json", "roles/pstack-adapter.md",
                     "scripts/Workflow.Common.ps1", "scripts/Pstack.Common.ps1"):
            (root / name).parent.mkdir(exist_ok=True)
            shutil.copyfile(ROOT / name, root / name)
        with zipfile.ZipFile(stream) as source:
            counts = Counter(source.namelist())
            for entry in lock["files"]:
                name = entry["path"]
                member = f"plugins-{revision}/pstack/{name}"
                if counts[member] != 1:
                    raise ValueError("Missing or duplicate selected file")
                info = source.getinfo(member)
                if stat.S_ISLNK(info.external_attr >> 16) or info.file_size > 2_000_000:
                    raise ValueError("Unsupported member")
                data = source.read(info)
                checksum = digest(data)
                if checksum != entry["sha256"]:
                    if name == "LICENSE":
                        raise ValueError("License changed - require independent review")
                    changed.append(name)
                    entry["sha256"] = checksum
                target = root / "third_party/pstack" / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(data)
        lock.update(revision=revision, archiveSha256=actual)
        (root / "third_party/pstack.lock.json").write_text(json.dumps(lock), encoding="utf8")
        validate(root)
        return dict(changed=changed, candidateLock=lock, status="requires human review")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--sha256")
    args = parser.parse_args()
    current = json.loads(LOCK.read_bytes())["revision"]
    remote = latest()
    if bool(args.archive) != bool(args.sha256):
        parser.error("Supply both archive and independently verified SHA-256")
    if args.archive:
        print(json.dumps(proposal(args.archive, args.sha256, remote), indent=2))
    else:
        print("current" if current == remote else "review needed", remote)
