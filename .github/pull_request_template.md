## Problem and resulting behavior

Describe the concrete trigger and before/after behavior. Link the work item and requirement IDs.

## Evidence

List commands/checks actually run, their results, and evidence links. Identify checks not run and why. For user-visible work, include relevant validation evidence.

For behavior changes, name the selected test framework/version and link requirement-based red (intended failure before implementation), green, and post-refactor regression evidence. For prose-only work, explain why TDD is Not applicable; disclose test-after work or deviations truthfully.

For integration/executable validation, link Robot Framework Given/When/Then scenarios and requirement tags, actual candidate/environment and real/stubbed boundaries, exact command/selection, and XML/HTML results. Identify unexecuted cases and remaining manual validation/human acceptance; dry-run is not runtime evidence.

Name the analyzer/linter and formatter versions and shared configuration; link actual analysis and non-mutating formatting-check results, scope, corrected findings, and any justified suppressions/exceptions. Distinguish checks not run from passing checks. For tooling changes, include evidence that a seeded issue/drift fails and valid input passes.

Link the feature-map entry and reusable driver. For a recurring correction, name the enforced control and the regression case that rejects the old behavior. Include runtime/state-transition evidence where relevant; distinguish measured results from model assumptions and unexecuted plans.

For role-based work, link the System/Safety/Security/DevSecOps/Software/Test/QA/Configuration handoffs and the reviewed candidate identity. Identify distinct author, test, and audit contexts and any required independent human review. Record remaining human decisions explicitly.

## Risk and operation

State risk tier, affected contracts/data, security/privacy impact, migration, observability, rollout, and recovery. Link decisions and any time-bounded exceptions.

## Review checklist

- [ ] Scope and measurable acceptance criteria are clear.
- [ ] Applicable tests/checks pass; failure paths and permissions are covered.
- [ ] Requirements, decisions, traceability, and operational documentation are current.
- [ ] Compatibility and data migration/recovery are addressed or justified as not applicable.
- [ ] No secrets or restricted data are included.
- [ ] Required reviewers and remaining release conditions are identified.
