# CI recovery

[CI recovery](../.github/workflows/ci-recovery.yml) checks the public toolkit's workflow and security runs twice an hour. Run it manually on main for a read-only check, or run `python scripts/ci_recovery.py` with GitHub CLI. Warnings link to queued, waiting or running jobs aged at least 45 minutes. This threshold flags possible stalls. Inspect actual progress, workflow approval and runner availability before intervening. The monitor never cancels a job.

The separate write job handles first-attempt failures for current owner or bot pushes and same-repository bot PRs. Every failed job must have stopped before project steps and have a recognized hosted runner failure annotation. Unknown results, cancellations, stale heads, partial listings, test and scan failures require inspection. The job requests failed jobs and their dependents once. It never reads artifacts or logs, executes PR code, approves checks or changes merge policy.

Inspect the original attempt and rerun before resolving a triage issue. Missing permissions or API failures stop recovery. Disable CI recovery to suspend retries and monitoring without changing required checks.
