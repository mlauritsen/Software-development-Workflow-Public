"""Read-only milestone progress for the public workflow toolkit."""
import json
import subprocess

REPO = "mlauritsen/Software-development-Workflow-Public"


def progress(issues):
    groups = {}
    seen = set()
    for item in issues:
        labels = {label["name"] for label in item["labels"]}
        number = item["number"]
        if "pull_request" in item or "work item" not in labels or number in seen:
            continue
        seen.add(number)
        milestone = item["milestone"]
        key = str(milestone["number"]) if milestone else "unassigned"
        group = groups.setdefault(key, {
            "title": milestone["title"] if milestone else "Unassigned",
            "open": 0, "completed": 0, "other_closed": 0, "blocked": 0, "items": []
        })
        status = "open" if item["state"] == "open" else (
            "completed" if item["state_reason"] == "completed" else "other_closed")
        blocked = status == "open" and "blocked" in labels
        group[status] += 1
        group["blocked"] += int(blocked)
        group["items"].append(dict(number=number, status=status, blocked=blocked,
                                   url=f"https://github.com/{REPO}/issues/{number}"))
    return groups


if __name__ == "__main__":
    pages = json.loads(subprocess.check_output([
        "gh", "api", "--paginate", "--slurp", f"repos/{REPO}/issues?state=all&per_page=100"
    ]))
    print(json.dumps(progress(i for page in pages for i in page), indent=2))
