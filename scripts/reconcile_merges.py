"""Reconcile reviewed main merges. Never load code from a PR or artifact."""
import json
import os
import re
import time
import subprocess
import sys

from issue_links import links

REPO = "mlauritsen/Software-development-Workflow-Public"
BOT = "github-actions[bot]"
OWNER = "mlauritsen"


def api(path, data=None, method="GET"):
    cmd = ["gh", "api", f"repos/{REPO}/{path}", "--method", method]
    if data is not None:
        cmd += ["--input", "-"]
    raw = subprocess.check_output(cmd, input=json.dumps(data).encode() if data else None)
    return json.loads(raw) if raw else None


def git(*args):
    return subprocess.check_output(["git", *args], encoding="utf-8", errors="replace").strip()


def eligible(pr, sha, head):
    return (pr["merged"] and pr["merge_commit_sha"] == sha
            and pr["base"]["ref"] == "main" and pr["base"]["repo"]["full_name"] == REPO
            and pr["head"]["sha"] == head and pr["head"]["repo"]["full_name"] == REPO
            and pr["user"]["login"] == BOT and pr["merged_by"]["login"] in (BOT, OWNER))


def merged_signal(head, pause=time.sleep):
    """Wait briefly for native auto-merge after a successful review or PR check."""
    if not re.fullmatch("[0-9a-f]{40}", head):
        return False
    for item in api(f"commits/{head}/pulls"):
        if item["user"]["login"] != BOT or item["base"]["ref"] != "main":
            continue
        for attempt in range(5):
            if attempt:
                pause(10)
            pr = api(f"pulls/{int(item['number'])}")
            if pr["head"]["sha"] != head or not pr["head"]["repo"]:
                break
            if pr["merged"]:
                if eligible(pr, pr["merge_commit_sha"], head):
                    return True
                break
            if not pr.get("auto_merge") or pr["state"] != "open":
                break
    return False


def stale(number, reason):
    # Only fixed reasons and validated numeric IDs reach the public log.
    print(f"::warning::Issue #{number} needs triage - {reason}")
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf8") as output:
            print(f"- Issue #{number} needs triage - {reason}", file=output)


def close_completed(pr, subjects):
    # Require both the reviewed commit marker and the bot's exact closing line.
    body = set((pr["body"] or "").splitlines()[-1].split(", ")) if pr["body"] else set()
    for link in links(subjects):
        if " Closes #" not in link:
            continue
        wi, number = link.split(" Closes #")
        path = f"issues/{number}"
        issue = api(path)
        if issue["state"] != "open":
            continue
        if (link not in body or "pull_request" in issue
                or not issue["title"].startswith(wi + " ")
                or "work item" not in {label["name"] for label in issue["labels"]}):
            stale(number, "merged completion marker and issue or PR metadata disagree")
            continue
        # Reopening is a human override. Never guess if the history is truncated.
        events = api(path + "/events?per_page=100")
        if len(events) >= 100 or any(e["event"] == "reopened" for e in events):
            stale(number, "reopened or incomplete history, left open")
            continue
        result = api(path, {"state": "closed", "state_reason": "completed"}, "PATCH")
        if not result or result.get("state") != "closed":
            stale(number, "closure was not confirmed")
            continue
        print(f"Closed {wi} #{number} via PR #{pr['number']}")


def dispatch_missing(sha):
    for workflow in ("workflow-checks.yml", "devsecops.yml"):
        path = f"actions/workflows/{workflow}"
        # A failed or running check is still a run. Do not hide failures by retrying.
        pushed = api(f"{path}/runs?event=push&branch=main&head_sha={sha}&per_page=1")
        if pushed["total_count"]:
            continue
        # A later merge may already have advanced main. Identify dispatches by
        # their tested revision, not the workflow definition's head SHA.
        page = 1
        while True:
            runs = api(f"{path}/runs?event=workflow_dispatch&branch=main&per_page=100&page={page}")
            if any(run["display_title"] == f"Verify merge {sha}" for run in runs["workflow_runs"]):
                break
            if page * 100 >= runs["total_count"]:
                api(path + "/dispatches", {"ref": "main", "inputs": {"merge_sha": sha}}, "POST")
                print(f"Dispatched {workflow} for {sha}")
                break
            page += 1


def merges():
    # Bound automatic recovery to recent merges made with this policy installed.
    rows = git("log", "--first-parent", "--merges", "--since=7 days ago", "--format=%H %P", "HEAD")
    for row in rows.splitlines():
        sha, base, *parents = row.split()
        if len(parents) != 1 or not git("ls-tree", sha, "--", ".github/workflows/reconcile.yml"):
            continue
        for item in api(f"commits/{sha}/pulls"):
            if item["merge_commit_sha"] == sha and item["user"]["login"] == BOT:
                pr = api(f"pulls/{item['number']}")
                if eligible(pr, sha, parents[0]):
                    yield pr, base, parents[0]
                    break


if __name__ == "__main__":
    if os.environ["GITHUB_REPOSITORY"] != REPO or os.environ["GITHUB_REF"] != "refs/heads/main":
        raise SystemExit("Expected the public toolkit on main")
    if sys.argv[1:] == ["--signal"]:
        ready = (os.environ["GITHUB_EVENT_NAME"] != "workflow_run"
                 or merged_signal(os.environ["SIGNAL_HEAD"]))
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf8") as output:
            print("ready=" + str(ready).lower(), file=output)
        sys.exit(0)
    for pr, base, head in merges():
        if sys.argv[1:] == ["--checks"]:
            dispatch_missing(pr["merge_commit_sha"])
            continue
        subjects = git("log", "--reverse", "--no-merges", "--format=%s", f"{base}..{head}", "--")
        close_completed(pr, subjects.splitlines())
