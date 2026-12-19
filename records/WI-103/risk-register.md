# Triage risks

- RISK-001 (REQ-002). Failed builds can carry arbitrary user input. Only run default-branch code and publish fixed descriptions. Test with synthetic paths, mentions and control strings. Restrict sensitive investigations to private reporting channels.
- RISK-002 (REQ-001). Concurrent writers can open duplicates. Serialize writes, check bot ownership, preserve markers and fail on incomplete scans. Reconcile manually if the queue fills.
- RISK-003 (REQ-003). Renamed steps could escape triage. Match known tests to the workflow in offline tests. Treat generated issues as triage prompts, never as release evidence or a vulnerability assessment.

Independent review pending. No risk exceptions recorded.
