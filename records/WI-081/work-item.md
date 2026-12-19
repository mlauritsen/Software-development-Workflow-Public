# WI-081 Report release blockers for a tested revision

[Issue #17](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/17)

Run `python scripts/release_readiness.py SHA evidence.json` with GitHub CLI and PowerShell 7. Record revision, unresolvedRisks (array) and decision (status, owner, record). A nonzero result blocks readiness. The report checks the supplied attestations for completeness. Verify their authenticity separately and never publish decision files with sensitive details. No release is authorized by this report.
