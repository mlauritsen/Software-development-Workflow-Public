# WI-108 Preview merged branch cleanup without deleting refs

[Issue #16](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/16)

Run `python scripts/branch_cleanup.py NUMBER` with a merged PR number. Keep automatic deletion off pending owner signoff. The preview rejects protected, active, advanced and unmerged refs. Check again immediately before any manual cleanup because refs can change. Record the head SHA first. For accidental removal use Restore branch on the merged PR or fetch refs/pull/NUMBER/head, verify the saved SHA and push it to a new recovery branch without force.
