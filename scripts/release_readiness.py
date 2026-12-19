"""Report release evidence for a public main revision. Never grant release authority."""
import argparse
import json
from pathlib import Path
import re
import subprocess

REPO = "mlauritsen/Software-development-Workflow-Public"
KIT = ".github/workflows/workflow-checks.yml"
SECURITY = ".github/workflows/devsecops.yml"


def read(path):
    return json.loads(subprocess.check_output(["gh", "api", f"repos/{REPO}/{path}"]))


def required():
    policy = Path(__file__).with_name("Set-WorkflowBranchProtection.ps1")
    plan = json.loads(subprocess.check_output(
        ["pwsh", "-NoProfile", "-File", policy, "-Repository", REPO, "-Action", "Plan"]))
    rule, = [r for r in plan["rules"] if r["type"] == "required_status_checks"]
    names = {c["context"] for c in rule["parameters"]["required_status_checks"]}
    if not names or "security" not in names:
        raise ValueError("Required checks unavailable")
    return names


def report(sha, evidence, names, runs, checks):
    if not re.fullmatch("[a-f0-9]{40}", sha) or evidence.get("revision") != sha:
        raise ValueError("Use evidence for this exact revision")
    eligible = {}
    for run in runs:
        if run["head_sha"] != sha or run["head_branch"] != "main":
            continue
        if run["event"] == "push" or (run["event"] == "workflow_dispatch"
                                      and run["display_title"] == "Verify merge " + sha):
            eligible.setdefault(run["path"], run)
    states = {}
    for name in sorted(names):
        source = eligible.get(SECURITY if name == "security" else KIT)
        matched = [c for c in checks if source and c["head_sha"] == sha and c["name"] == name
                   and c["app"]["id"] == 15368 and c["check_suite"]["id"] == source["check_suite_id"]]
        states[name] = (matched[0]["conclusion"] or "pending") if len(matched) == 1 else "unknown"
        if states[name] == "success" and source["conclusion"] != "success":
            states[name] = "workflow incomplete"
    risks = evidence.get("unresolvedRisks")
    decision = evidence.get("decision") or {}
    blockers = [name for name, state in states.items() if state != "success"]
    if risks != []:
        blockers.append("unresolved or unreported risks")
    if (decision.get("status") != "approved" or not all(
            isinstance(decision.get(k), str) and decision[k].strip() for k in ("owner", "record"))):
        blockers.append("missing accountable approval")
    return dict(revision=sha, checks=states, unresolvedRisks=risks, decision=decision,
                blockers=blockers, evidenceComplete=bool(states) and not blockers,
                releaseAuthorized=False)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("revision")
    cli.add_argument("evidence", type=Path)
    args = cli.parse_args()
    sha = args.revision
    if not re.fullmatch("[a-f0-9]{40}", sha):
        cli.error("Expected a full lowercase commit SHA")
    runs = read(f"actions/runs?head_sha={sha}&per_page=100")
    checks = read(f"commits/{sha}/check-runs?per_page=100")
    if runs["total_count"] != len(runs["workflow_runs"]) or checks["total_count"] != len(checks["check_runs"]):
        cli.error("Incomplete GitHub evidence")
    result = report(sha, json.loads(args.evidence.read_bytes()), required(),
                    runs["workflow_runs"], checks["check_runs"])
    print(json.dumps(result, indent=2))
    return 0 if result["evidenceComplete"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
