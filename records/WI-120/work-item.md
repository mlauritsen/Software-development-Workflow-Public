# WI-120 Verify vendored inventory and license before packaging

[Issue #27](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/27)

Reject altered, missing or untracked vendored files and mismatched attribution. The lock is reviewed source data. Hash matching establishes consistency, not upstream trust. Test modified licenses and lock mismatches with test_vendor_inventory.py.
