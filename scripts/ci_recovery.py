"""Report long-running checks and recover only first-attempt hosted runner failures."""
import datetime as dt
import json
import os
import re
import subprocess
import sys
from urllib.parse import quote

REPO = "mlauritsen/Software-development-Workflow-Public"
WORKFLOWS = (".github/workflows/workflow-checks.yml", ".github/workflows/devsecops.yml")
INFRA = ("the hosted runner encountered an error", "the runner has received a shutdown signal",
         "the job was not acquired by runner of type hosted", "lost communication with the server")


def api(path, method="GET"):
    data = subprocess.check_output(["gh", "api", "--method", method, f"repos/{REPO}/{path}"],
                                   timeout=30, stderr=subprocess.DEVNULL)
    return json.loads(data) if data else None


def local(run):
    return (run["path"] in WORKFLOWS and (run["head_repository"] or {}).get("full_name") == REPO
            and run["repository"]["full_name"] == REPO)


def stalled(run, now):
    if not local(run) or run["status"] not in ("queued", "in_progress", "waiting"):
        return False
    started = run["run_started_at"] or run["created_at"]
    return now - dt.datetime.fromisoformat(started.replace("Z", "+00:00")) >= dt.timedelta(minutes=45)


def monitor():
    now = dt.datetime.now(dt.timezone.utc)
    for status in ("queued", "in_progress", "waiting"):
        runs = api(f"actions/runs?status={status}&per_page=100")
        if runs["total_count"] > len(runs["workflow_runs"]):
            print("::warning::Incomplete CI listing. Inspect Actions manually.")
        for run in runs["workflow_runs"]:
            if stalled(run, now):
                print(f"::warning::Check run https://github.com/{REPO}/actions/runs/{int(run['id'])}"
                      " has been active for at least 45 minutes. Inspect before intervening.")


def setup_failure(job, call):
    # No branch-controlled steps or log content may influence the retry decision.
    steps = [step for step in job["steps"] if step["conclusion"] != "skipped"]
    if steps and (len(steps) != 1 or steps[0]["number"] != 1
                  or steps[0]["name"] != "Set up job" or steps[0]["conclusion"] != "failure"):
        return False
    match = re.fullmatch(r"https://api.github.com/repos/" + re.escape(REPO)
                         + r"/check-runs/([0-9]+)", job["check_run_url"])
    if not match:
        return False
    notes = call(f"check-runs/{match[1]}/annotations?per_page=100")
    failures = [n["message"].lower() for n in notes if n["annotation_level"] == "failure"]
    return len(notes) < 100 and bool(failures) and all(
        any(marker in message for marker in INFRA) for message in failures)


def recover(number, call=api):
    path = f"actions/runs/{int(number)}"
    run = call(path)
    if (not local(run) or run["event"] not in ("push", "pull_request")
            or run["actor"]["login"] not in ("mlauritsen", "github-actions[bot]")
            or run["status"] != "completed" or run["conclusion"] != "failure"
            or run["run_attempt"] != 1):
        return False
    branch = run["head_branch"]
    if branch != "main" and not branch.startswith(("feat/", "fix/")):
        return False
    if run["event"] == "pull_request":
        pulls = call("pulls?state=open&base=main&head=mlauritsen:" + quote(branch, safe=""))
        if (len(pulls) != 1 or pulls[0]["head"]["sha"] != run["head_sha"]
                or pulls[0]["user"]["login"] != "github-actions[bot]"):
            return False
    jobs = call(path + "/attempts/1/jobs?per_page=100")
    if jobs["total_count"] != len(jobs["jobs"]):
        return False
    failed = [job for job in jobs["jobs"] if job["conclusion"] not in ("success", "skipped")]
    if not failed or not all(j["conclusion"] == "failure" and setup_failure(j, call) for j in failed):
        return False
    fresh = call(path)
    if fresh["run_attempt"] != 1 or fresh["conclusion"] != "failure":
        return False
    if call("branches/" + quote(branch, safe=""))["commit"]["sha"] != run["head_sha"]:
        return False
    call(path + "/rerun-failed-jobs", "POST")
    return True


if __name__ == "__main__":
    if sys.argv[1:] == ["--recover"]:
        if (os.environ.get("GITHUB_REPOSITORY") != REPO or os.environ.get("GITHUB_REF") != "refs/heads/main"
                or os.environ.get("GITHUB_EVENT_NAME") != "workflow_run"):
            raise SystemExit("Expected a public main recovery event")
        print("Requested one infrastructure retry" if recover(os.environ["FAILED_RUN"])
              else "No eligible infrastructure retry")
    else:
        monitor()
