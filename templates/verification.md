# Verification and validation: {{WORK_ITEM_ID}}

Owner: TODO | Candidate revision/digest: TODO | Requirement baseline: TODO

## Plan

- In-scope requirements and critical journeys: TODO
- Methods (inspection, analysis, demonstration, test): TODO
- Environment/configuration/tool versions: TODO
- Test data, permissions, and differences from production: TODO
- Required reviewer independence: TODO
- Test Engineer execution identity, QA auditor identity, and Safety/Security review obligations: TODO
- Feature-map entry, reusable driver, applicable control IDs, and exact commands: TODO
- Selected test framework and version, stack/runtime fit, alternatives/rationale, reproducible dependency/setup method, discovery/filtering, focused/full-suite commands, and report locations: TODO
- Robot Framework/Python and driver-library versions for integration/executable validation; `.robot` suites/resources, requirement tags, real/simulated boundaries, environment/fixtures, readiness/teardown, exact CLI/selectors, and XML/HTML report locations: TODO
- Coding standard, static analyzer/linter and formatter names/versions, selection rationale, reproducible setup, shared configuration paths/hashes, checked scope/exclusions, diagnostic thresholds, local/CI commands, required check names, and report locations: TODO
- Pass/fail thresholds and release-blocking severity definitions: TODO

## Results

| Test ID / requirement | Setup and action | Expected result | Actual result | Revision / environment / timestamp | Evidence link | Pass/fail / defect |
| --- | --- | --- | --- | --- | --- | --- |
| TEST-001 / REQ-001 | TODO | TODO | Not run | TODO | Pending | Pending |

Record positive, negative, boundary, permission, compatibility, migration, and recovery cases as applicable. Preserve failed runs and link the confirming rerun after a fix.

For generated/property cases, record seed, invariant, budget, and minimized reproduction. For model/proof evidence, record assumptions, checked properties, tool versions, and the mapping to implementation. Use runtime evidence to establish integrated behavior. Mark unused methods Not applicable with a reason.

## Robot integration and validation evidence

| Requirement / scenario ID and layer | Suite/resource/library revision / candidate identity | Environment, data, real or simulated boundaries | Given / When / Then expected outcome | Command / selectors / UTC time / exit code | Actual result / defect / XML and HTML evidence |
| --- | --- | --- | --- | --- | --- |
| TODO / integration | TODO | TODO | TODO | Not run | Pending |
| TODO / validation | TODO | TODO | TODO | Not run | Pending |

Use Robot Framework Gherkin-style scenarios. Retain `output.xml`, `log.html`, and `report.html`, earlier failures and confirming reruns. Dry-run/keyword wiring is not runtime evidence; disclose stubs and unexercised boundaries. Link necessary manual/representative-user observations and the separate stakeholder acceptance decision below. Missing drivers/environments and required unexecuted/failed scenarios block readiness.

## Static analysis and formatting evidence

| Check | Tool/version and configuration identity | Candidate / file scope | Command / UTC time / exit code | Actual diagnostics, drift, or corrections | Evidence / exception |
| --- | --- | --- | --- | --- | --- |
| Static analysis / lint | TODO | TODO | Not run | Pending | Pending |
| Formatting check: no file writes | TODO | TODO | Not run | Pending | Pending |

For initial/changed tooling, link the seeded issue/drift rejection and valid-input acceptance demonstrations. Record reviewed fixes and scoped suppressions/exclusions. Missing tools/configuration, blocking findings, and drift block readiness where applicable. Keep analysis results separate from formatting and behavioral-test results; do not infer one from another.

## Developer TDD evidence

Software Engineering supplies this index; Test Engineering inspects it separately from its independent verification, and QA audits it. Preserve expected red runs as historical artifacts. The role handoff's final `checks` must describe current outcomes, not relabel a historical expected failure as an unresolved final failure.

| Requirement / test ID | Phase: red, green, refactor | Source/test revision or hashes / UTC time | Command | Expected / actual result and intended failure reason | Retained evidence |
| --- | --- | --- | --- | --- | --- |
| TODO | Red: before implementation | TODO | TODO | Not run | Pending |
| TODO | Green: smallest implementation | TODO | TODO | Not run | Pending |
| TODO | Refactor: regression check | TODO | TODO | Not run | Pending |

For non-executable work, record TDD Not applicable with rationale. For executable work where TDD was not followed, record the deviation and link the applicable exception/review decision; do not fabricate a previous red run.

## User validation

- Representative users, tasks, intended environment, and consent/data handling: TODO
- Outcome measure and acceptance criterion: TODO
- Observations, unmet needs, and evidence: TODO
- Stakeholder decision, name, and date: TODO

## Conclusion

- Coverage gaps and unverified assumptions: TODO
- Remaining defects and approved exceptions: TODO
- Reviewer, accepted candidate, and readiness decision: TODO
