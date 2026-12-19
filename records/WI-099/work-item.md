# WI-099 Link work items to branches, commits and pull requests

[Issue #6](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/6)

Resolve explicit issue references from the branch commit range. Include each unique issue in the bot PR without using issue text as code.

Append [refs #N] to a work-item subject. Only structured IDs cross from the read-only checkout to the privileged job. Verify with tests/test_issue_links.py.
