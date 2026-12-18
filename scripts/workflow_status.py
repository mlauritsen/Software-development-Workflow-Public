"""Read-only work item dashboard."""
import argparse
from collections import Counter
from datetime import datetime
import hashlib
import json
from pathlib import Path
import re
import subprocess


def commits(root):
    history = {}
    if (root / ".git").exists():
        result = subprocess.run(["git", "-C", root, "log", "--format=%H %T %s"],
                                capture_output=True, text=True, errors="replace")
        if result.returncode:
            return None
        for line in result.stdout.splitlines():
            match = re.match(r"([a-f0-9]+) ([a-f0-9]+) [a-z]+[(](WI-[0-9]+)[)]!?: ", line)
            if match:
                history.setdefault(match[3], (match[1], match[2]))
    return history


def status(folder, plan):
    path = folder / "ai-workflow" / "state.json"
    if not path.exists():
        return "no run", 0, []
    try:
        state = json.loads(path.read_text(encoding="utf-8-sig"))
        stages = state["stages"]
        if state["workItemId"] != folder.name or not stages:
            raise ValueError
        names = [s["id"] for s in stages]
        legacy = [name for name in plan if not name.startswith("devsecops-")]
        if names == legacy and names != plan and state.get("schemaVersion") == 1:
            return "legacy run", sum(s["status"] == "completed" for s in stages), []
        if len(set(names)) != len(names) or (plan and names != plan):
            raise ValueError
        pending = []
        blocked = False
        for stage in stages:
            if not re.fullmatch("[a-z0-9-]+", stage["role"]):
                raise ValueError
            if stage["status"] == "completed":
                continue
            if stage["status"] not in ("pending", "blocked", "ready", "reopened", "in-progress"):
                raise ValueError
            pending.append(stage["role"])
            blocked |= stage["status"] == "blocked"
        label = "blocked" if blocked else "open" if pending else "recorded complete"
        return label, len(stages) - len(pending), list(dict.fromkeys(pending))
    except (KeyError, TypeError, ValueError, OSError):
        return "invalid", 0, []


def evidence_index(root):
    evidence = {}
    for path in (root / ".workflow-evidence").glob("commit-*/gate.json"):
        try:
            gate = json.loads(path.read_text(encoding="utf-8-sig"))
            proof = path.with_name("verification.json").read_bytes()
            verification = json.loads(proof.decode("utf-8-sig"))
            tree = gate["tree"]
            if (type(gate["exitCode"]) is int and gate["exitCode"] == 0
                    and re.fullmatch("[0-9a-f]{40,64}", tree)
                    and verification["passed"] is True and verification["sourceRevision"] == tree):
                evidence[tree] = dict(path=path.parent.relative_to(root).as_posix(),
                                      verificationSHA256=hashlib.sha256(proof).hexdigest())
        except (TypeError, ValueError, KeyError, OSError):
            continue
    return evidence


def reported_units(directory, row):
    attempt = row.get("attempt")
    if (not isinstance(attempt, str) or not re.fullmatch("[a-f0-9]{32}", attempt)
            or not re.fullmatch("WI-[0-9]{3,}", row["item"])):
        return None
    path = directory / row["item"] / attempt / "usage.txt"
    try:
        if path.is_symlink() or path.stat().st_size > 32:
            return None
        value = path.read_text(encoding="utf-8-sig").strip()
        return int(value) if re.fullmatch("[0-9]{1,12}", value) else None
    except (OSError, UnicodeError):
        return None


def usage(root):
    totals, reported = Counter(), {}
    ledger = root / ".workflow-evidence/dispatch/credits.jsonl"
    if ledger.is_file():
        try:
            for line in ledger.read_text(encoding="utf-8-sig").splitlines():
                row = json.loads(line)
                if type(row["units"]) is not int or row["units"] <= 0:
                    raise ValueError
                item = row["item"]
                totals[item] += row["units"]
                previous = reported.get(item, 0)
                amount = reported_units(ledger.parent, row)
                reported[item] = None if previous is None or amount is None else previous + amount
        except (ValueError, TypeError, KeyError, OSError):
            return None, {}
    return totals, reported


def hosted(root, commit):
    result = dict(ci="unknown", findings=None, seconds=None, blockers=[], reconciliation="unknown")
    if not commit:
        return result
    directory = root / ".workflow-evidence/ci" / commit
    attempts = [p for p in directory.glob("*") if p.is_dir() and not p.is_symlink()]
    if not attempts:
        return result
    attempt = max(attempts, key=lambda p: p.stat().st_mtime_ns)
    path = attempt / "result.json"
    if not path.exists():
        path = attempt / "progress.json"
        if not path.exists():
            return result
    try:
        row = json.loads(path.read_text(encoding="utf-8-sig"))
        if row["revision"] != commit or row["state"] not in ("waiting", "blocked", "passed"):
            raise ValueError
        runs = row.get("runs", [])
        if any(run["revision"] != commit for run in runs):
            raise ValueError
        if row["state"] == "passed" and (not runs or any(run["state"] != "passed" for run in runs)):
            raise ValueError
        result["ci"] = row["state"]
        if row.get("reconciliation") in ("completed", "stale-checkout", "pending"):
            result["reconciliation"] = row["reconciliation"]
        if row.get("errorType"):
            result["reconciliation"] = "local error"
            # Older workers combined local errors with the hosted verdict.
            if ({"devsecops.yml", "workflow-checks.yml"} <= {r.get("workflow") for r in runs}
                    and all(r["state"] == "passed" and r.get("conclusion") == "success" for r in runs)):
                result["ci"] = "passed"
        result["blockers"] = [run["owner"] for run in runs if run["state"] != "passed"
                              and re.fullmatch("[a-z-]+", run.get("owner") or "")]
        if row.get("completedUtc"):
            duration = datetime.fromisoformat(row["completedUtc"].replace("Z", "+00:00")) - datetime.fromisoformat(row["startedUtc"].replace("Z", "+00:00"))
            result["seconds"] = max(0, round(duration.total_seconds()))
        report = attempt / "security-report.json"
        if report.is_file():
            scan = json.loads(report.read_text(encoding="utf-8-sig"))
            if scan["scannedRevision"] != commit or not isinstance(scan["findings"], list):
                raise ValueError
            result["findings"] = len(scan["findings"])
    except (OSError, TypeError, ValueError, KeyError, AttributeError):
        result["ci"] = "invalid"
    return result


def review_snapshot(root, commit):
    if not commit:
        return "unknown"
    path = root / ".workflow-evidence/reviews" / (commit + ".json")
    if not path.is_file():
        return "unknown"
    try:
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        if data["revision"] != commit or type(data["currentApproval"]) is not bool:
            return "invalid"
        if data.get("decision") == "CHANGES_REQUESTED":
            return "changes requested"
        if data["currentApproval"] and data.get("decision") == "APPROVED":
            return "approval recorded"
        return "unconfirmed"
    except (ValueError, OSError, TypeError, KeyError):
        return "invalid"


def dashboard(root):
    history = commits(root)
    proofs = evidence_index(root)
    units, reported = usage(root)
    plan_file = Path(__file__).resolve().parents[1] / "roles/workflow.json"
    plan = [s["id"] for s in json.loads(plan_file.read_text(encoding="utf-8-sig"))["stages"]]
    rows = []
    for item in sorted((root / "records").iterdir()):
        if not re.fullmatch("WI-[0-9]{3,}", item.name) or not item.is_dir():
            continue
        label, count, owners = status(item, plan)
        source = item / "requirements.md"
        if not source.is_file():
            source = item / "work-item.md"
        ids = sorted(set(re.findall(r"\bREQ-[0-9]{3,}\b", source.read_text(encoding="utf-8-sig")))) if source.is_file() else []
        commit, tree = (history or {}).get(item.name, (None, None))
        proof = proofs.get(tree)
        if label != "invalid" and (not (item / "work-item.md").is_file() or not ids):
            label = "incomplete records"
        elif label == "no run" and proof:
            label = "gate only"
        rows.append(dict(item=item.name, status=label, completed=count,
                         pendingOwners=owners, commit=commit, requirements=ids,
                         implementation="commit recorded" if commit else "unknown",
                         verification="gate passed" if proof else "unknown",
                         review=review_snapshot(root, commit),
                         release="decision pending" if label == "recorded complete" else "unchecked",
                         requirementsSource=source.name if ids else None, gate=proof,
                         reportedUnits=reported.get(item.name),
                         reservedUnits=units[item.name] if units is not None else None,
                         **hosted(root, commit)))
    return dict(items=rows, totals=Counter(r["status"] for r in rows),
                ciTotals=Counter(r["ci"] for r in rows),
                gitReadable=history is not None and (root / ".git").exists(),
                releaseAuthorization="unchecked")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("root", type=Path)
    cli.add_argument("--json", action="store_true")
    args = cli.parse_args()
    data = dashboard(args.root)
    if args.json:
        print(json.dumps(data, indent=2))
    else:
        print("# Workflow status\n\nRelease authorization unchecked.\n")
        print(", ".join(f"{n} {label}" for label, n in data["totals"].items()))
        print("\nCI shows local monitor receipts. Reported units require measurements for every attempt. A dash means unavailable.")
        print("\n| Item | Status | Stages done | Pending roles | Commit | Implementation | Verification | Review snapshot | Release | CI | Local sync | CI owner | Findings | Reserved units | Reported units | Monitor seconds |")
        print("| --- | --- | ---: | --- | --- | --- | --- | --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: |")
        for row in data["items"]:
            metrics = [str(row[k]) if row[k] is not None else "-" for k in ("findings", "reservedUnits", "reportedUnits", "seconds")]
            print("|", row["item"], "|", row["status"], "|", row["completed"], "|",
                  ", ".join(row["pendingOwners"]) or "-", "|", (row["commit"] or "-")[:12], "|",
                  row["implementation"], "|", row["verification"], "|", row["review"], "|", row["release"], "|",
                  row["ci"], "|", row["reconciliation"], "|", ", ".join(row["blockers"]) or "-", "|", " | ".join(metrics), "|")
