"""Create redacted triage issues from same-repository GitHub job metadata."""
import json
import os
import subprocess
from pathlib import Path

REPO = "mlauritsen/Software-development-Workflow-Public"
KIT = ".github/workflows/workflow-checks.yml"
SECURITY = ".github/workflows/devsecops.yml"
PILOT = ".github/workflows/verdict-pilot.yml"
PLATFORMS = ("windows-latest, powershell", "windows-latest, pwsh", "ubuntu-latest, pwsh")
# Never interpolate job names, step names or diagnostic values into an issue.
TESTS = {
    ("workflow-status", "Run offline adapter and dashboard tests"): "offline",
    ("workflow-status", "Exercise generated pipelines with real toolchains"): "pipelines",
    ("workflow-integrity", "Validate workflow files and Markdown links"): "integrity",
    ("workflow-integrity", "Pause a synthetic dispatch on Windows"): "checkpoint",
    **{(f"automation ({p})", "Verify the kit and record evidence"): "automation" for p in PLATFORMS},
    **{(f"automation ({p})", "Check package identity across checkout settings"): "portability"
       for p in PLATFORMS},
    **{(f"robot ({p})", "Run Gherkin-style integration and validation scenarios"): "robot"
       for p in PLATFORMS},
    **{(f"quality ({c})", "Run quality check"): c.lower() for c in ("Analyze", "Format", "Unit")},
}
SCANS = {(SECURITY, "security"): "security", (PILOT, "pilot-security"): "pilot-security"}


def github(path, data=None):
    cmd = ["gh", "api", f"repos/{REPO}/{path}"]
    if data is not None:
        cmd += ["--method", "POST", "--input", "-"]
    # Avoid echoing server errors or response bodies to public logs.
    result = subprocess.run(cmd, input=json.dumps(data).encode() if data else None,
                            capture_output=True, timeout=30)
    if result.returncode:
        raise RuntimeError("GitHub triage API failed. Check permissions and retry.")
    return json.loads(result.stdout)


def pages(api, path, key=None):
    for page in range(1, 101):
        separator = "&" if "?" in path else "?"
        response = api(f"{path}{separator}per_page=100&page={page}")
        batch = response[key] if key else response
        if not isinstance(batch, list):
            raise ValueError("Unexpected API response")
        yield from batch
        if len(batch) < 100:
            return
    raise RuntimeError("Incomplete triage lookup")


def categories(path, jobs):
    for job in jobs:
        if job["conclusion"] != "failure":
            continue
        if path == KIT:
            for step in job.get("steps", []):
                key = TESTS.get((job["name"], step["name"]))
                if key and step["conclusion"] == "failure":
                    yield key
        elif (path, job["name"]) in SCANS:
            yield SCANS[path, job["name"]]


def marker(key):
    return f"<!-- toolkit-ci:v1:{key} -->"


def report(key, attempt):
    if key in SCANS.values():
        title = "Security check requires review" if key == "security" else "Pilot security check requires review"
        body = ("A security job failed. Investigate privately and distinguish scanner errors "
                "from confirmed findings. Keep evidence, affected locations and remediation "
                "details out of this issue. Close after a verified resolution.")
        role = "security"
    else:
        title = f"CI failure in {key} checks"
        body = (f"[Failing run](https://github.com/{REPO}/{attempt})\n\n"
                "Reproduce the failure, confirm the cause and verify the correction. "
                "Keep private logs out of this issue.")
        role = "test"
    return {"title": title, "body": f"{marker(key)}\n\n{body}",
            "labels": ["needs triage", f"role: {role}"]}


def process(run, api, *, dry_run=False):
    if (run.get("status") != "completed" or run.get("conclusion") != "failure"
            or run.get("event") not in ("push", "pull_request", "schedule", "workflow_dispatch")
            or run.get("path") not in (KIT, SECURITY, PILOT)
            or any((run.get(field) or {}).get("full_name") != REPO
                   for field in ("repository", "head_repository"))
            or any(type(run.get(field)) is not int or run[field] <= 0 for field in ("id", "run_attempt"))):
        return []
    attempt = f"actions/runs/{run['id']}/attempts/{run['run_attempt']}"
    pending = set(categories(run["path"], pages(api, attempt + "/jobs", "jobs")))
    if not pending:
        return []
    for issue in pages(api, "issues?state=all&creator=github-actions%5Bbot%5D"):
        if "pull_request" in issue or (issue.get("user") or {}).get("login") != "github-actions[bot]":
            continue
        if issue["state"] == "open" or issue["closed_at"] >= run["updated_at"]:
            first_line = (issue.get("body") or "").partition("\n")[0].strip()
            pending = {key for key in pending if first_line != marker(key)}
    for key in sorted(pending):
        if not dry_run:
            api("issues", report(key, attempt))
    return sorted(pending)


if __name__ == "__main__":
    if (os.environ["GITHUB_REPOSITORY"] != REPO or os.environ["GITHUB_REF"] != "refs/heads/main"
            or os.environ["GITHUB_EVENT_NAME"] != "workflow_run"):
        raise SystemExit("Expected public toolkit workflow_run on main")
    event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_bytes())
    created = process(event["workflow_run"], github)
    print(f"Created {len(created)} triage issues.")
