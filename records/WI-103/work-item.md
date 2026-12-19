# WI-103 Triage failed checks without publishing diagnostics

[Issue #11](https://github.com/mlauritsen/Software-development-Workflow-Public/issues/11)

- REQ-001. Create one open issue per failing check family, including across matrix jobs, retries and PR runs. A distinct failure after closure starts a new issue. Preserve the original record.
- REQ-002. Only use fixed public descriptions. Security reports must contain no diagnostic text, artifact links or affected paths. Never execute a failed revision with issue write access.
- REQ-003. Ignore other repositories, forks, cancellations, successful runs and unrelated jobs. Leave the source workflow result unchanged.

See [operating notes](../../docs/19-issues.md) for triage, privacy and recovery. The test suite initially failed to import the missing implementation. Eight offline tests passed after implementation. Read-only replay classified run 50397568249 as offline, and ignored cancelled run 50404039266 and successful run 50484335559. No real failure was induced or issue created during replay. Live creation requires a qualifying failure after deployment.
