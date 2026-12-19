# Contributing

Follow the [issue workflow](docs/19-issues.md) for toolkit changes.

1. Identify or create a work item and its acceptance criteria. Fixes should describe reproduction and the intended behavior.
2. Review the [delivery procedure](docs/03-delivery.md) and affected decisions.
3. Make a focused change on a short-lived branch. Keep main releasable.
4. Run `powershell -NoProfile -File scripts/Invoke-Verification.ps1` (or `pwsh`) for this kit and inspect the JSON evidence. For application work, also run the real project checks described in its engineering setup.
5. Follow the [one-item commit policy](docs/16-work-item-commits.md). Install the commit hook and run the staged checks.
6. Complete the [pull request checklist](.github/pull_request_template.md), link evidence, and request the appropriate reviewer.
7. Update relevant documentation and records in the same change.

For workflow changes, verify that the instructions are actionable, template links resolve, and examples remain explicitly illustrative. New required files must be added to the checker's inventory. Do not record a passing workflow check as evidence of application correctness.

For script behavior changes, add a meaningful failure or invariant case to the [automation suite](tests/Test-Automation.ps1). Follow the [agent development loop](docs/08-agent-workflow.md), update the [feature map](docs/09-feature-map.md), and link recurring corrections to an enforced control.

For role-based changes, follow the [role workflow](docs/10-role-workflow.md), preserve the separation of author/test/audit contexts, and record actual role/session identities. Schema-valid handoffs and AI recommendations are not human gate approvals.

Run the [Robot integration/validation suite](tests/robot/workflow_acceptance.robot) using the [setup/run guide](docs/11-robot-testing.md), retain its XML/HTML results, and keep scenario/requirement tags current. Use Given/When/Then domain steps and real boundaries with isolated synthetic data. Record dry-run, stubs, missing scenarios, and stakeholder acceptance separately; preserve failed runs rather than rerunning over their outputs.

Report sensitive vulnerabilities through the project's private security channel once it is established. Do not open a public issue containing exploit details, credentials, or personal data.
