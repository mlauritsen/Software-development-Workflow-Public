"""Read only. Compare the public repository with the checked-in main ruleset."""
import argparse
import json
from pathlib import Path
import subprocess

REPO = "mlauritsen/Software-development-Workflow-Public"


def read(path):
    try:
        return json.loads(subprocess.check_output(
            ["gh", "api", "repos/" + REPO + path], stderr=subprocess.DEVNULL))
    except (subprocess.CalledProcessError, ValueError, OSError):
        return None


def compare(plan, actual):
    if not isinstance(actual, dict):
        return "unavailable"
    errors = [key for key in ("conditions", "target", "enforcement", "bypass_actors")
              if actual.get(key) != plan[key]]
    rules = {r["type"]: r.get("parameters", {}) for r in actual.get("rules", [])}
    for rule in plan["rules"]:
        name = rule["type"]
        if name not in rules:
            errors.append(name)
            continue
        for key, expected in rule.get("parameters", {}).items():
            value = rules[name].get(key)
            if key == "required_status_checks":
                def contexts(items):
                    return {(i.get("context"), i.get("integration_id")) for i in items or []}
                if contexts(value) == contexts(expected):
                    continue
            if value != expected:
                errors.append(key)
    return "drift " + ", ".join(errors) if errors else "pass"


def audit(plan, get=read):
    repo = get("") or {}
    result = {}
    def check(name, obj, key, expected):
        result[name] = ("unavailable" if key not in (obj or {}) else
                        "pass" if obj[key] == expected else "drift")

    check("default", repo, "default_branch", "main")
    check("protected", get("/branches/main"), "protected", True)
    check("auto merge", repo, "allow_auto_merge", True)
    permissions = get("/actions/permissions/workflow")
    check("token", permissions, "default_workflow_permissions", "read")
    check("bot PR", permissions, "can_approve_pull_request_reviews", True)
    check("fork approval", get("/actions/permissions/fork-pr-contributor-approval"),
          "approval_policy", "all_external_contributors")
    policies = get("/rulesets?includes_parents=false&per_page=100")
    ids = [p["id"] for p in policies or [] if p["name"] == plan["name"]]
    result["main rules"] = ("unavailable" if policies is None else
                            compare(plan, get("/rulesets/" + str(ids[0]))) if len(ids) == 1
                            else "drift missing or ambiguous ruleset")
    return result


def compatibility(get, result):
    repo = get("") or {}
    protection = all(result[k] == "pass" for k in ("protected", "main rules"))
    return {
        "Free branch enforcement": "pass" if repo.get("visibility") == "public" and protection
        else "unverified - pause merging until protected review and CI are enforced",
        "automated delivery": "pass" if protection and result["bot PR"] == result["auto merge"] == "pass"
        else "unavailable - require a human merge behind verified rules and independent approval",
        "secret scanning": "pass" if (repo.get("security_and_analysis") or {}).get(
            "secret_scanning", {}).get("status") == "enabled"
        else "unverified - retain DevSecOps secret checks and inspect repository settings",
        "code scanning API": "pass" if isinstance(get("/code-scanning/alerts?per_page=1"), list)
        else "unavailable - retain static analysis and inspect scanning setup and token scope",
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--free", action="store_true")
    args = parser.parse_args()
    plan = json.loads(subprocess.check_output(["pwsh", "-NoProfile", "-File",
        Path(__file__).with_name("Set-WorkflowBranchProtection.ps1"),
        "-Action", "Plan", "-Repository", REPO]))
    result = audit(plan)
    if args.free:
        result.update(compatibility(read, result))
    print(json.dumps(result, indent=2))
    return int(any(v != "pass" for v in result.values()))


if __name__ == "__main__":
    raise SystemExit(main())
