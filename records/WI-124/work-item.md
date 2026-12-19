# WI-124 Gate expensive CI jobs and reduce transient artifact retention

[Issue #10](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/10)

Verify all 13 required contexts on the public workflow change. Keep fresh security, Windows, Linux and smoke runs. Test matrix and revision invariants in test_public_checks.py and supersession in test_ci_concurrency.py.
