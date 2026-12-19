# WI-112 Audit main rules and Actions permissions

[Issue #22](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/22)

Run `python scripts/audit_repository.py` with authenticated gh and pwsh. Exit 1 means drift or incomplete visibility. Inspect settings with a maintainer before changing anything. The report compares the named ruleset and does not enumerate other inherited policies.
