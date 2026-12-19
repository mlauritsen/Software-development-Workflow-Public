"""Compare public work items to the owner's delivery board locally, without writes."""
import json
import subprocess
import sys

REPO = "mlauritsen/Software-development-Workflow-Public"


def compare(issues, board):
    if len(board["items"]) != board["totalCount"]:
        raise ValueError("Incomplete project listing")
    statuses = {}
    for row in board["items"]:
        item = row.get("content") or {}
        if item.get("repository") == REPO and item.get("type") == "Issue":
            statuses[item["number"]] = row.get("status")
    findings = {}
    for issue in issues:
        if "pull_request" in issue or not any(x["name"] == "work item" for x in issue["labels"]):
            continue
        number = issue["number"]
        status = statuses.get(number)
        if not status:
            findings[number] = "missing project item or status"
        elif issue["state"] == "closed" and status != "Done":
            findings[number] = "closed issue outside Done"
        elif issue["state"] == "open" and status not in ("Todo", "In Progress"):
            findings[number] = "open issue outside active columns"
    return findings


def main():
    pages = json.loads(subprocess.check_output([
        "gh", "api", "--paginate", "--slurp", f"repos/{REPO}/issues?state=all&per_page=100"
    ]))
    board = json.loads(subprocess.check_output([
        "gh", "project", "item-list", "1", "--owner", "mlauritsen", "--limit", "1000",
        "--format", "json"
    ]))
    findings = compare((issue for page in pages for issue in page), board)
    print(json.dumps({"mismatches": findings}, indent=2))
    return int(bool(findings))


if __name__ == "__main__":
    sys.exit(main())
