# WI-129 Select one approved bot branch in a serialized Actions queue

[Issue #43](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/43)

Use the protected default branch for queue decisions. Select the oldest eligible behind PR only when no approved current PR is waiting. Never approve or merge in the selector. Test ordering, stale reviews and missing data in test_delivery_queue.py.
