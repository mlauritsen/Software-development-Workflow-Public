# {{WORK_ITEM_ID}}: {{TITLE}}

Status: Draft | Owner: TODO | Risk tier: TODO | Target increment: TODO

## Problem and scope

- Stakeholder need and source: TODO
- Current behavior / reproduction: TODO
- Intended outcome: TODO
- Included / excluded: TODO
- Requirement IDs: TODO (see [requirements](requirements.md))
- Dependencies and affected consumers: TODO

## Acceptance and design

- Measurable acceptance criteria, including failure behavior: TODO
- Design/decision links: TODO
- Security, privacy, accessibility, and operational impact: TODO
- Data migration and compatibility impact: TODO
- Assumptions, experiment results, and [risks](risk-register.md): TODO
- Planned [verification](verification.md) and user validation: TODO
- Test framework/version, rationale, reproducible setup, and planned requirement-linked red-green-refactor evidence: TODO
- Robot Framework Gherkin-style integration/validation scenarios, requirement tags, suite/driver dependencies, representative environment, expected outcomes, reports, and human validation acceptance owner: TODO
- Coding standard, analyzer/linter and formatter versions/configuration, checked scope, blocking rules, and reproducible local/CI check commands: TODO
- Recovery approach: TODO

## AI role assignments and handoffs

Assign a distinct agent/session context to each role. Record actual identities, not invented names. Human acceptance/release authority is separate. Initialize this bundle with `& $externalCoordinator -ProjectRoot $project -Action Initialize -Id {{WORK_ITEM_ID}} -RiskTier A -RequireTraceability` using the assessed tier; record the generated `ai-workflow/state.json` location here: TODO.

| Role | Agent/session ID | Accountable human / required independence | Output / findings |
| --- | --- | --- | --- |
| System Engineer | Unassigned | TODO | Pending |
| Safety Engineer | Unassigned | TODO | Pending |
| Security Engineer | Unassigned | TODO | Pending |
| Software Engineer | Unassigned | TODO | Pending |
| Quality Assurance | Unassigned | TODO | Pending |
| Test Engineer | Unassigned | TODO | Pending |
| Configuration Manager | Unassigned | TODO | Pending |

Baseline changes and role disagreements return to the originating stage with rationale. Reopen affected dependents, preserve prior evidence, and obtain fresh input fingerprints. AI recommendations do not approve the gates below.

## Gate decisions

Record the decision, date, person, baseline revision, evidence links, and rationale. Use `Not applicable` with a reason only where the selected tier permits it. A checkbox is not an approval signature.

| Gate | Status | Decision maker / date | Evidence and rationale |
| --- | --- | --- | --- |
| G1 Ready | Pending | TODO | TODO |
| G2 Design accepted | Pending | TODO | TODO |
| G3 Mergeable | Pending | TODO | TODO |
| G4 Release ready | Pending | TODO | TODO |
| G5 Accepted in service | Pending | TODO | TODO |

## Implementation and closure

- Pull request / commits: TODO
- Test runs and unresolved defects: TODO
- [Release record](release.md): TODO
- Documentation/support updates: TODO
- Follow-up items and outcome measurement date: TODO
