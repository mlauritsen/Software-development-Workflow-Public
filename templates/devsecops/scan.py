"""Run project checks from a clean Git checkout. Requires Python 3.10+ and Docker."""

import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import threading
import time

SEMGREP = "semgrep/semgrep:1.188.0@sha256:6b9720fe4840fd9469f9189ce61a8cfa5ff6200c786e7ef5a822c3ec58f880c8"
TRIVY = "aquasec/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36"
LANGUAGES = {
    ".py": "python",
    ".ts": "typescript",
    ".tsx": "typescript",
    ".js": "javascript",
    ".jsx": "javascript",
    ".go": "golang",
    ".java": "java",
    ".cs": "csharp",
    ".rb": "ruby",
    ".php": "php",
}
FIELDS = {
    "Vulnerabilities": ("dependencies", "VulnerabilityID"),
    "Secrets": ("secrets", "RuleID"),
    "Licenses": ("licenses", "Name"),
    "Misconfigurations": ("iac", "ID"),
}
FAILURES = (
    OSError,
    ValueError,
    KeyError,
    TypeError,
    AttributeError,
    subprocess.SubprocessError,
)


def run_json(command):
    # Never echo native output. Diagnostics may contain source or credential fragments.
    result = subprocess.run(command, capture_output=True, timeout=900, check=True)
    return json.loads(result.stdout)


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def container(folder, executable, image, cache=None):
    mounts = []
    if cache is not None:
        mounts = [
            "--mount",
            f"type=bind,src={cache},dst=/cache",
            "--env",
            "TRIVY_CACHE_DIR=/cache",
            "--env",
            "HOME=/cache",
        ]
        # Match the owner of the disposable directory so cleanup can remove
        # nested database and policy files after Docker exits on Linux.
        if hasattr(os, "getuid") and hasattr(os, "getgid"):
            mounts.extend(["--user", f"{os.getuid()}:{os.getgid()}"])
    return [
        "docker",
        "run",
        "--rm",
        "--mount",
        f"type=bind,src={folder},dst=/src,readonly",
        *mounts,
        "--workdir",
        "/src",
        "--entrypoint",
        executable,
        image,
    ]


def trivy_findings(report, image=False):
    # Trivy omits an empty Results array on a completed clean scan.
    if (
        "Results" not in report
        and report.get("ArtifactType") in ("filesystem", "container_image")
        and report.get("ArtifactName")
    ):
        report["Results"] = []
    if report["SchemaVersion"] != 2 or not isinstance(report["Results"], list):
        raise ValueError("Unexpected scanner output")
    for target in report["Results"]:
        for field, (kind, id_key) in FIELDS.items():
            for item in target.get(field, []):
                if field == "Misconfigurations" and item.get("Status") == "PASS":
                    continue
                yield (
                    "image" if image else kind,
                    item[id_key],
                    item["Severity"],
                    target["Target"],
                    item.get("PkgName", ""),
                    item.get("InstalledVersion", ""),
                )


def sast_findings(report):
    if (
        report["errors"] != []
        or not report["paths"]["scanned"]
        or not isinstance(report["results"], list)
    ):
        raise ValueError("Incomplete analysis")
    for item in report["results"]:
        yield (
            "sast",
            item["check_id"],
            item["extra"]["severity"],
            item["path"],
            str(item["start"]["line"]),
            "",
        )


def allowed(exceptions, fingerprint):
    for entry in exceptions:
        if entry.get("fingerprint") != fingerprint:
            continue
        if not all(
            isinstance(entry.get(k), str) and entry[k].strip()
            for k in ("owner", "approval", "reason")
        ):
            continue
        if (
            dt.date.fromisoformat(entry["expires"])
            >= dt.datetime.now(dt.timezone.utc).date()
        ):
            return True
    return False


def source_revision(git):
    if git("rev-parse", "--is-shallow-repository") != "false":
        raise ValueError("Fetch complete history before scanning")
    source = git(
        "log",
        "-1",
        "--format=%H",
        "--",
        ".",
        ":(exclude)records",
        ":(exclude)software-workflow.json",
        ":(exclude).workflow-evidence",
    )
    if not re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", source):
        raise ValueError("No committed product sources")
    return source


def prepare_source_scan(export):
    # The default Semgrep exclusions omit tracked test code. Only touch the
    # disposable checkout and preserve any explicit project policy.
    ignore = export / ".semgrepignore"
    if not ignore.exists() and not ignore.is_symlink():
        ignore.touch(exist_ok=False)


def assess(
    root, out, revision, names, exceptions, build_images, source=None, cache=None
):
    out.mkdir(parents=True, exist_ok=False)
    checks, findings, errors = {}, {}, {}
    sources = {
        n
        for n in names
        if Path(n).suffix.lower() in {*LANGUAGES, ".ps1", ".psm1"}
        and not n.startswith(".devsecops/")
    }
    manifests = {
        n
        for n in names
        if Path(n).name
        in {
            "package-lock.json",
            "yarn.lock",
            "pnpm-lock.yaml",
            "go.mod",
            "Cargo.lock",
            "Gemfile.lock",
            "poetry.lock",
            "uv.lock",
            "Pipfile.lock",
            "composer.lock",
            "packages.lock.json",
            "pom.xml",
        }
        or re.fullmatch(r"requirements[^/]*[.]txt", Path(n).name)
    }
    coverage = {"expectedSources": len(sources), "expectedManifests": len(manifests)}
    baseline = (
        "./.devsecops/baseline.json"
        if Path(__file__).parent.name == ".devsecops"
        else "./templates/devsecops/baseline.json"
    )
    rules = sorted(
        {baseline, "p/security-audit"}
        | {
            "p/" + LANGUAGES[Path(n).suffix.lower()]
            for n in names
            if Path(n).suffix.lower() in LANGUAGES
        }
    )
    semgrep = container(root, "semgrep", SEMGREP)
    trivy = container(root, "trivy", TRIVY, cache)
    manifest_options = ["--file-patterns", r"pip:(^|/)requirements[^/]*\.txt$"]
    options = [
        "--format",
        "json",
        "--scanners",
        "vuln,secret,misconfig,license",
        "--ignorefile",
        "/dev/null",
    ]

    def record(rows):
        for kind, rule, severity, target, package, version in rows:
            key = hashlib.sha256(
                json.dumps([kind, rule, target, package, version]).encode()
            ).hexdigest()
            if (
                not rule
                or not isinstance(target, str)
                or severity
                not in (
                    "CRITICAL",
                    "HIGH",
                    "MEDIUM",
                    "LOW",
                    "UNKNOWN",
                    "ERROR",
                    "WARNING",
                    "INFO",
                    "EXPERIMENT",
                    "INVENTORY",
                )
            ):
                raise ValueError("Invalid finding")
            blocking = kind == "secrets" or severity in (
                "HIGH",
                "CRITICAL",
                "ERROR",
                "UNKNOWN",
            )
            exempt = blocking and allowed(exceptions, key)
            if blocking and not exempt:
                checks[kind] = "failed"
            # Exclude scanner messages, code, matching text, and raw secret metadata.
            rule_id = re.sub(r"[^a-zA-Z0-9_.:/-]", "_", str(rule))[:160]
            path = re.sub(r"[^a-zA-Z0-9_.:/-]", "_", target)[:220]
            findings[key] = dict(
                fingerprint=key,
                check=kind,
                rule=rule_id,
                target=path,
                severity=severity,
                blocking=blocking,
                excepted=exempt,
            )

    def check(kinds, operation):
        for kind in kinds:
            checks.setdefault(kind, "passed")
        label = "Semgrep" if kinds == ["sast"] else "Trivy"
        label += " " + ",".join(kinds)
        started = time.monotonic()
        done = threading.Event()

        def heartbeat():
            while not done.wait(60):
                print(
                    f"{label} still running ({time.monotonic() - started:.0f}s)",
                    flush=True,
                )

        print(f"Starting {label}", flush=True)
        worker = threading.Thread(target=heartbeat, daemon=True)
        worker.start()
        try:
            operation()
        except FAILURES as exc:
            for kind in kinds:
                checks[kind] = "failed"
                errors[kind] = type(exc).__name__
        finally:
            done.set()
            worker.join()
            state = (
                "failed" if any(checks[k] == "failed" for k in kinds) else "finished"
            )
            reason = next((errors[k] for k in kinds if k in errors), "")
            print(
                f"{label} {state} ({time.monotonic() - started:.0f}s) {reason}".rstrip(),
                flush=True,
            )

    def scan_source():
        command = semgrep + [
            "scan",
            "--json",
            "--strict",
            "--disable-nosem",
            "--metrics=off",
            "--disable-version-check",
        ]
        for rule in rules:
            command += ["--config", rule]
        data = run_json(command + ["."])
        record(sast_findings(data))
        scanned = {
            Path(path.removeprefix("/src/")).as_posix()
            for path in data["paths"]["scanned"]
        }
        coverage["scannedSources"] = len(sources & scanned)
        if not sources or sources - scanned:
            raise ValueError("Application coverage incomplete")

    def filesystem():
        data = run_json(
            trivy + ["fs", *manifest_options, *options, "--list-all-pkgs", "."]
        )
        record(trivy_findings(data))
        targets = {
            Path(row["Target"].removeprefix("/src/")).as_posix()
            for row in data["Results"]
            if isinstance(row.get("Packages"), list) and row["Packages"]
        }
        coverage["scannedManifests"] = len(manifests & targets)
        if manifests - targets:
            raise ValueError("Incomplete dependency coverage")

    def sbom():
        data = run_json(trivy + ["fs", *manifest_options, "--format", "cyclonedx", "."])
        if (
            data["bomFormat"] != "CycloneDX"
            or not data["specVersion"]
            or "metadata" not in data
        ):
            raise ValueError("Missing CycloneDX document")
        if manifests and not any(c.get("name") for c in data.get("components", [])):
            raise ValueError("No dependency inventory")
        write_json(out / "sbom.cdx.json", data)

    check(["sast"], scan_source)
    check([kind for kind, _ in FIELDS.values()], filesystem)
    check(["sbom"], sbom)

    def scan_image(recipe):
        if not build_images:
            raise ValueError("Build authorization required")
        # Use only the disposable CI runner. Never mount the Docker socket in the scanner.
        with tempfile.TemporaryDirectory() as folder:
            tar = Path(folder) / "image.tar"
            subprocess.run(
                [
                    "docker",
                    "build",
                    "--file",
                    recipe,
                    "--output",
                    f"type=docker,dest={tar}",
                    ".",
                ],
                cwd=root,
                timeout=900,
                capture_output=True,
                check=True,
            )
            image = container(folder, "trivy", TRIVY, cache)
            record(
                trivy_findings(
                    run_json(image + ["image", *options, "--input", "/src/image.tar"]),
                    True,
                )
            )

    for name in names:
        if Path(name).name in ("Dockerfile", "Containerfile"):
            check(["image"], lambda: scan_image(name))

    for key, finding in findings.items():
        if finding["excepted"]:
            continue
        item = f"WI-{int(key[:14], 16):03d}"
        folder = out / "records" / item
        folder.mkdir(parents=True)
        text = (
            f"# {item} Review {finding['check']} finding\n\n"
            f"Source commit `{revision}`. Fingerprint `{key}`.\n\n"
            f"Review `{finding['rule']}` in `{finding['target']}` ({finding['severity']}). "
            "Reproduce privately, remediate and rerun the original check. "
            "Require independent verification before closure.\n"
        )
        (folder / "work-item.md").write_text(text, encoding="utf-8")
    passed = all(value == "passed" for value in checks.values())
    report = dict(
        schemaVersion=1,
        sourceRevision=source or revision,
        scannedRevision=revision,
        checks=checks,
        passed=passed,
        errors=errors,
        findings=list(findings.values()),
        tools=[SEMGREP, TRIVY],
        coverage=coverage,
        rules=rules,
        exceptions=exceptions,
        timestamp=dt.datetime.now(dt.timezone.utc).isoformat(),
    )
    write_json(out / "security-report.json", report)
    print(
        json.dumps(
            {
                "checks": checks,
                "errors": errors,
                "sourceRevision": revision,
                "findings": len(findings),
            }
        )
    )
    return passed


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument(
        "--build-images",
        action="store_true",
        help="Only on an isolated authorized runner",
    )
    args = parser.parse_args()

    def git(*command):
        return subprocess.check_output(["git", *command], text=True).strip()

    revision = git("rev-parse", "HEAD")
    if git(
        "status", "--porcelain", "--untracked-files=normal"
    ) or revision != os.getenv("GITHUB_SHA", revision):
        raise SystemExit("Expected a clean checkout at the exact CI revision.")
    exceptions = []
    policy = Path(__file__).with_name("exceptions.json")
    if policy.exists():
        content = policy.read_bytes()
        if hashlib.sha256(content).hexdigest() != os.getenv(
            "DEVSECOPS_EXCEPTION_SHA256"
        ):
            raise SystemExit(
                "Exception file does not match the independently approved digest."
            )
        exceptions = json.loads(content)
        if not isinstance(exceptions, list) or any(
            not re.fullmatch(r"[0-9a-f]{64}", x["fingerprint"])
            or not allowed([x], x["fingerprint"])
            for x in exceptions
        ):
            raise SystemExit("Incomplete or expired exception.")
    names = git("ls-files", "-z").rstrip("\0").split("\0")
    with tempfile.TemporaryDirectory() as tmp, tempfile.TemporaryDirectory() as cache:
        subprocess.run(
            [
                "git",
                "checkout-index",
                "--all",
                "--prefix=" + Path(tmp).as_posix() + "/",
            ],
            check=True,
        )
        prepare_source_scan(Path(tmp))
        return assess(
            Path(tmp),
            args.out,
            revision,
            names,
            exceptions,
            args.build_images,
            source_revision(git),
            cache=cache,
        )


if __name__ == "__main__":
    raise SystemExit(0 if main() else 1)
