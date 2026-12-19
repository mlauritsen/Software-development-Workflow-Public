"""Preview label-grouped GitHub notes or explicitly create an unpublished draft."""
import argparse
import json
import re
import subprocess

REPO = "mlauritsen/Software-development-Workflow-Public"


def api(path, payload=None):
    cmd = ["gh", "api", f"repos/{REPO}/{path}"]
    if payload:
        cmd.extend(["--input", "-"])
    return json.loads(subprocess.check_output(cmd, input=json.dumps(payload).encode() if payload else None))


def draft(tag, revision, create=False):
    if not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", tag) or not re.fullmatch("[0-9a-f]{40}", revision):
        raise ValueError("Expected vX.Y.Z and full commit SHA")
    if api("branches/main")["commit"]["sha"] != revision:
        raise ValueError("Review the current main revision")
    if any(ref["ref"] == "refs/tags/" + tag for ref in api("git/matching-refs/tags/" + tag)):
        raise ValueError("Existing tag")
    target = dict(tag_name=tag, target_commitish=revision)
    notes = api("releases/generate-notes", target)
    if not create:
        return notes["body"]
    result = api("releases", dict(target, draft=True, name=notes["name"], body=notes["body"]))
    if result.get("draft") is not True:
        raise RuntimeError("Unexpected release status")
    return result["html_url"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag")
    parser.add_argument("revision")
    parser.add_argument("--create-draft", action="store_true")
    args = parser.parse_args()
    print(draft(args.tag, args.revision, args.create_draft))
