"""Summarize measured local and restored workflow evidence without granting approval."""
import argparse
from collections import Counter, defaultdict
from datetime import datetime
import json
from pathlib import Path
import re
from statistics import median
import subprocess
import sys

sys.dont_write_bytecode = True
from workflow_status import dashboard


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def timestamps(root):
    if not (root / ".git").exists():
        return {}
    history = subprocess.run(["git", "-C", root, "log", "--format=%H %ct"],
                             capture_output=True, text=True, check=True)
    return {sha: int(t) for sha, t in (line.split() for line in history.stdout.splitlines())}


def measure(root, repository=None):
    evidence = root / ".workflow-evidence"
    history = evidence / "history"
    latest, rejected = {}, 0
    invalid = (OSError, KeyError, ValueError, TypeError, AttributeError)
    for path in history.glob("*/*/*/*.json"):
        repo = path.parents[1].relative_to(history).as_posix()
        if repository and repo.casefold() != repository.casefold():
            continue
        try:
            run = read(path)
            if (run["repository"] != repo or run["revision"] != path.parent.name
                    or not re.fullmatch("[0-9a-f]{40}", run["revision"])
                    or path.name != f'{run["runId"]}-{run["attempt"]}.json'
                    or run["workflow"] not in ("devsecops.yml", "workflow-checks.yml")
                    or type(run["seconds"]) is not int or run["seconds"] < 0
                    or type(run["attempt"]) is not int or run["attempt"] < 1
                    or not isinstance(run["conclusion"], str) or not run["conclusion"]):
                raise ValueError
            key = (repo, run["runId"])
            if key not in latest or latest[key]["attempt"] < run["attempt"]:
                latest[key] = run
        except invalid:
            rejected += 1
    groups = defaultdict(list)
    for run in latest.values():
        groups[run["workflow"]].append(run)
    ci = {name: dict(runs=len(rows), failed=sum(r["conclusion"] == "failure" for r in rows),
                     outcomes=Counter(r["conclusion"] for r in rows),
                     medianSeconds=median(r["seconds"] for r in rows)) for name, rows in groups.items()}
    commits, items = timestamps(root), {}
    for row in dashboard(root)["items"]:
        name = row["item"]
        folder = root / "records" / name
        outcomes, durations, delivery = Counter(), [], None
        for file in (evidence / "dispatch" / name).glob("*/execution.json"):
            try:
                outcome = read(file)["outcome"]
                if outcome not in ("launch-failed", "process-error", "timeout", "nonzero-exit",
                                   "missing-submission", "submission-produced"):
                    raise ValueError
                outcomes[outcome] += 1
            except invalid:
                rejected += 1
        try:
            if row["status"] == "recorded complete":
                state = read(folder / "ai-workflow/state.json")
                end = next(s for s in state["stages"] if s["id"] == "configuration-release")
                elapsed = (datetime.fromisoformat(end["result"]["atUtc"]) -
                           datetime.fromisoformat(state["createdAtUtc"])).total_seconds()
                if elapsed < 0:
                    raise ValueError
                delivery = round(elapsed)
            events = folder / "scan-history.jsonl"
            if events.is_file():
                start = commits[read(folder / "finding.json")["revision"]]
                for line in events.read_text(encoding="utf-8-sig").splitlines():
                    event = json.loads(line)
                    timestamp = commits[event["revision"]]
                    if event["state"] == "open" and start is None:
                        start = timestamp
                    elif event["state"] == "closed" and start is not None and timestamp >= start:
                        durations.append(timestamp - start)
                        start = None
                    else:
                        raise ValueError
        except invalid + (StopIteration,):
            rejected += 1
        items[name] = dict(deliverySeconds=delivery, dispatchAttempts=sum(outcomes.values()),
                           dispatchFailures=sum(outcomes.values()) - outcomes["submission-produced"],
                           reservedUnits=row["reservedUnits"], reportedUnits=row["reportedUnits"],
                           remediationSeconds=durations)
    return dict(ci=ci, items=items, rejected=rejected)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--repository")
    args = parser.parse_args()
    print(json.dumps(measure(args.root, args.repository), indent=2))
