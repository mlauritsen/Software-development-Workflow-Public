# WI-126 Recover missing post-merge checks for verified revisions

[Issue #30](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/30)

Run both suites against the merged SHA and keep all required matrix checks. An existing run, including a failure, prevents redispatch. Verify deduplication and missing workflows with test_reconcile_merges.py.
