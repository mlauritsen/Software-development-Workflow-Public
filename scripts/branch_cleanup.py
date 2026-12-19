"""Read-only merged branch cleanup preview for one public PR."""
import argparse
from urllib.parse import quote

if __package__:
    from .audit_repository import REPO, read
else:
    from audit_repository import REPO, read


def preview(number, get=read):
    pr = get(f"/pulls/{number}") or {}
    head = pr.get("head") or {}
    branch = head.get("ref")
    sha = head.get("sha")
    if (not pr.get("merged_at") or not sha or not branch or branch == "main"
            or (head.get("repo") or {}).get("full_name") != REPO
            or pr.get("base", {}).get("ref") != "main"):
        return "keep"
    ref = quote(branch, safe="")
    current = get("/branches/" + ref) or {}
    if current.get("protected") is not False or current.get("commit", {}).get("sha") != sha:
        return "keep"
    owner = REPO.split("/")[0]
    if (get("/pulls?state=open&head=" + owner + ":" + ref) != []
            or get("/pulls?state=open&base=" + ref) != []):
        return "keep"
    if (get("/compare/" + sha + "...main") or {}).get("status") not in ("ahead", "identical"):
        return "keep"
    return "candidate " + branch + " " + sha


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("number", type=int)
    print(preview(parser.parse_args().number))
