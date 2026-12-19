"""Local dispatch timing summary. Only print stage names from the toolkit plan."""
from collections import Counter, defaultdict
from datetime import datetime
import json
from pathlib import Path
from statistics import median
import sys


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def report(root):
    plan = read(Path(__file__).resolve().parents[1] / "roles/workflow.json")
    stages = [s["id"] for s in plan["stages"]]
    times = defaultdict(list)
    retries = Counter()
    seen = set()
    missing = 0
    for folder in (root / ".workflow-evidence/dispatch").glob("*/*"):
        if not folder.is_dir():
            continue
        try:
            brief = read(folder / "brief.json")
            stage = brief["stageId"]
            if stage not in stages or not all(isinstance(brief[k], str) and brief[k]
                                              for k in ("runId", "inputFingerprint")):
                raise ValueError
            key = (folder.parent, brief["runId"], stage, brief["inputFingerprint"])
            retries[stage] += int(key in seen)
            seen.add(key)
            record = read(folder / "execution.json")
            start, end = [datetime.fromisoformat(record[k].replace("Z", "+00:00"))
                          for k in ("startedUtc", "finishedUtc")]
            if not start.tzinfo or not end.tzinfo or end < start:
                raise ValueError
            times[stage].append((end - start).total_seconds())
        except (OSError, ValueError, KeyError, TypeError, AttributeError):
            missing += 1
    peak = max((median(t) for t in times.values()), default=0)
    lines = [f"Missing or invalid observations: {missing}",
             "Stage | Timed attempts | Retries | Median seconds | Relative duration",
             "---|---:|---:|---:|---"]
    for stage in stages:
        rows = times[stage]
        seconds = median(rows) if rows else None
        bar = "=" * round(20 * seconds / peak) if seconds and peak else ""
        duration = f"{seconds:.2f}" if rows else "missing"
        lines.append(f"{stage} | {len(rows)} | {retries[stage]} | {duration} | {bar}")
    return "\n".join(lines)


if __name__ == "__main__":
    print(report(Path(sys.argv[1])))
