"""Reconcile reviewed main merges. Never load code from a PR or artifact."""
import json
import os
import subprocess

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


def close_completed(pr, subjects):
    # Require both the reviewed commit marker and the bot's exact closing line.
    body = set((pr["body"] or "").splitlines()[-1].split(", ")) if pr["body"] else set()
    for link in links(subjects):
        if link not in body or " Closes #" not in link:
            continue
        wi, number = link.split(" Closes #")
        path = f"issues/{number}"
        issue = api(path)
        if (issue["state"] != "open" or "pull_request" in issue
                or not issue["title"].startswith(wi + " ")
                or "work item" not in {label["name"] for label in issue["labels"]}):
            continue
        # Reopening is a human override. Never guess if the history is truncated.
        events = api(path + "/events?per_page=100")
        if len(events) >= 100 or any(e["event"] == "reopened" for e in events):
            continue
        api(path, {"state": "closed", "state_reason": "completed"}, "PATCH")
        print(f"Closed {wi} #{number} via PR #{pr['number']}")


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
    for pr, base, head in merges():
        subjects = git("log", "--reverse", "--no-merges", "--format=%s", f"{base}..{head}", "--")
        close_completed(pr, subjects.splitlines())
