# WI-131 Report stalled workflows and retry verified runner setup failures

[Issue #45](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/45)

Check the [recovery policy](../../docs/23-ci-recovery.md). Require a current head, trusted workflow and first attempt. Test setup-only failure, stale or cancelled runs, untrusted origins and repeated attempts. No retries based on log content.
