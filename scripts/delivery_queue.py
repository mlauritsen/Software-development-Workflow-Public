"""Select a single reviewed bot branch. GitHub owns the actual merge."""
import json
import os
import re
import subprocess

REPO = "mlauritsen/Software-development-Workflow-Public"
QUERY = """
query {
  repository(owner: "mlauritsen", name: "Software-development-Workflow-Public") {
    pullRequests(first: 100, states: OPEN, baseRefName: "main", orderBy: {field: CREATED_AT, direction: ASC}) {
      pageInfo { hasNextPage }
      nodes {
        number state isDraft headRefName headRefOid baseRefOid baseRefName
        headRepository { nameWithOwner }
        author { __typename login }
        reviewDecision mergeStateStatus autoMergeRequest { enabledAt }
        latestOpinionatedReviews(first: 100) {
          pageInfo { hasNextPage }
          nodes { state author { login } commit { oid } }
        }
      }
    }
  }
}"""


def api(*args):
    return json.loads(subprocess.check_output(["gh", "api", *args], timeout=30))


def eligible(pr):
    return (pr["state"] == "OPEN" and not pr["isDraft"] and pr["baseRefName"] == "main"
            and pr["author"] == {"__typename": "Bot", "login": "github-actions"}
            and (pr["headRepository"] or {}).get("nameWithOwner") == REPO
            and pr["headRefName"].startswith(("feat/", "fix/"))
            and re.fullmatch("[a-f0-9]{40}", pr["headRefOid"])
            and pr["autoMergeRequest"] is not None and pr["reviewDecision"] == "APPROVED")


def select(connection, base):
    if connection["pageInfo"]["hasNextPage"]:
        raise RuntimeError("Incomplete queue. Inspect open PRs manually.")
    candidate = None
    for pr in connection["nodes"]:
        if not eligible(pr):
            continue
        # An already current or indeterminate PR takes precedence over another update.
        if pr["baseRefOid"] != base or pr["mergeStateStatus"] != "BEHIND":
            print(f"Waiting for GitHub or maintainer on PR #{pr['number']}")
            return None
        reviews = pr["latestOpinionatedReviews"]
        if reviews["pageInfo"]["hasNextPage"]:
            continue
        if any((r["author"] or {}).get("login") == "mlauritsen" and r["state"] == "APPROVED"
               and (r["commit"] or {}).get("oid") == pr["headRefOid"] for r in reviews["nodes"]):
            candidate = candidate or pr
        else:
            print(f"Fresh owner review needed for PR #{pr['number']}")
    return candidate


def snapshot():
    branch = api(f"repos/{REPO}/branches/main")
    if branch["protected"] is not True:
        raise RuntimeError("Unprotected main")
    data = api("graphql", "-f", "query=" + QUERY)
    if data.get("errors"):
        raise RuntimeError("Incomplete pull request data")
    return select(data["data"]["repository"]["pullRequests"], branch["commit"]["sha"])


if __name__ == "__main__":
    selected = snapshot()
    print(f"Selected PR #{selected['number']}" if selected else "No refresh selected")
