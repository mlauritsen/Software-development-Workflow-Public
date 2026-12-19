"""Public repository health snapshot. Never read the owner's project or print user text."""
import json
import re
import subprocess
import sys

REPO = "mlauritsen/Software-development-Workflow-Public"
URL = "https://github.com/" + REPO


def gh(*args):
    return json.loads(subprocess.check_output(
        ["gh", *args], stderr=subprocess.DEVNULL, timeout=90))


def pages(path):
    return [row for page in gh("api", "--paginate", "--slurp", f"repos/{REPO}/{path}")
            for row in page]


def issue_link(number):
    return f"[#{int(number)}]({URL}/issues/{int(number)})"


def backlog(items):
    rows = []
    for n, item in sorted(items.items()):
        labels = {label["name"] for label in item["labels"]}
        if "work item" in labels and item["state"] == "open":
            priority = next((p for p in ("P1", "P2", "P3") if "priority: " + p in labels), "unranked")
            rows.append(f"- {priority} {issue_link(n)}" + (" (blocked)" if "blocked" in labels else ""))
    return [f"Open work items - {len(rows)}", *sorted(rows)]


def stale(items, pulls):
    rows = []
    for pr in pulls:
        if not pr["merged_at"] or (pr["user"] or {}).get("login") != "github-actions[bot]":
            continue
        for wi, raw in re.findall(r"\b(WI-[0-9]{3,}) Closes #([1-9][0-9]{0,9})\b", pr["body"] or ""):
            issue = items.get(int(raw))
            if (not issue or not issue["title"].startswith(wi + " ")
                    or not any(label["name"] == "work item" for label in issue["labels"])):
                reason = "missing or mismatched issue"
            elif issue["state"] == "open":
                reason = "still open or reopened"
            else:
                continue
            n = int(pr["number"])
            rows.append(f"- [PR #{n}]({URL}/pull/{n}) to {issue_link(raw)} ({reason})")
    return rows or ["No stale completion links found."]


def main_checks():
    sha = gh("api", f"repos/{REPO}/branches/main")["commit"]["sha"]
    if not re.fullmatch("[a-f0-9]{40}", sha):
        raise ValueError
    data = gh("api", f"repos/{REPO}/commits/{sha}/check-runs?per_page=100")
    runs = data["check_runs"]
    if not runs or len(runs) != data["total_count"]:
        raise ValueError
    failed = sum(r["status"] == "completed" and r["conclusion"] not in
                 ("success", "skipped", "neutral") for r in runs)
    pending = sum(r["status"] != "completed" for r in runs)
    return [f"[{sha[:7]}]({URL}/commit/{sha}/checks) - {len(runs)} reported, {failed} failed, {pending} pending"]


def checks(pulls):
    rows = []
    for pr in pulls:
        n = int(pr["number"])
        rollup = pr["statusCheckRollup"] or []
        failed = pending = 0
        for check in rollup:
            state = check.get("conclusion") or check.get("state") or ""
            if state in ("FAILURE", "ERROR", "TIMED_OUT", "CANCELLED", "STARTUP_FAILURE"):
                failed += 1
            elif state not in ("SUCCESS", "SKIPPED", "NEUTRAL"):
                pending += 1
        merge = pr["mergeStateStatus"]
        label = merge if merge in ("BEHIND", "BLOCKED", "DIRTY", "CLEAN", "DRAFT", "UNSTABLE") else "UNKNOWN"
        counts = f"{failed} failed, {pending} pending" if rollup else "checks unavailable"
        rows.append(f"- [PR #{n}]({URL}/pull/{n}/checks) {label} - {counts}")
    return rows or ["No open PRs targeting main."]


def report():
    lines = ["# Daily workflow health", f"[Issues]({URL}/issues) | [Actions]({URL}/actions)"]
    errors = (subprocess.SubprocessError, OSError, ValueError, KeyError, TypeError, AttributeError)
    incomplete = False
    items = None
    try:
        items = {int(i["number"]): i for i in pages("issues?state=all&per_page=100")
                 if "pull_request" not in i}
    except errors:
        pass
    for title, collect in (
        ("Backlog", lambda: backlog(items)),
        ("Main check runs", main_checks),
        ("Open PR checks", lambda: checks(gh("pr", "list", "--repo", REPO, "--base", "main",
                                            "--limit", "101", "--json", "number,mergeStateStatus,statusCheckRollup"))),
        ("Merged bot links", lambda: stale(items, pages("pulls?base=main&state=closed&per_page=100"))),
    ):
        lines.extend(["", "## " + title, ""])
        try:
            if title in ("Backlog", "Merged bot links") and items is None:
                raise ValueError
            rows = collect()
            if title == "Open PR checks" and len(rows) > 100:
                raise ValueError
            lines.extend(rows)
        except errors:
            lines.append("Data unavailable or incomplete. Inspect repository permissions and API limits.")
            incomplete = True
    return "\n".join(lines), incomplete


if __name__ == "__main__":
    markdown, incomplete = report()
    print(markdown)
    sys.exit(int(incomplete))
