# Operating model

## Engineering principles

1. Start with the stakeholder outcome and the whole system: people, software, infrastructure, data, external services, and operating environment.
2. Separate the problem from the proposed solution. Validate the need before optimizing implementation.
3. Define measurable requirements, explicit interfaces, and verifiable success criteria.
4. Make uncertainty and assumptions visible. Prototype or experiment where evidence is cheaper than commitment.
5. Maintain bidirectional links between needs, requirements, architecture decisions, implementation, tests, and release evidence.
6. Design for failure, security, privacy, accessibility, operability, and eventual retirement from the start.
7. Control baselines and changes without freezing learning. Reassess downstream impact whenever a requirement or interface changes.
8. Deliver small vertical slices, verify continuously, and validate with representative users in the intended environment.
9. Scale process to consequence and uncertainty. Documentation exists to support decisions and maintenance.

## Responsibilities

| Responsibility | Accountable role | Required contribution |
| --- | --- | --- |
| Outcomes and priorities | Product/stakeholder owner | Approves need, acceptance criteria, and user validation |
| System boundaries and technical integrity | System Engineer / named technical owner | Requirements, architecture, interfaces, allocation, impact analysis |
| Harm prevention and safety assurance | Safety Engineer / named qualified human owner | Hazards, safety constraints, safety evidence, escalation |
| Security/privacy | Security Engineer / named security/privacy owner | Threats, data controls, mitigations, security review |
| Implementation | Software Engineer / change author | Product code, developer tests, migration, telemetry, recovery |
| Process and evidence assurance | Quality Assurance / named assurance owner | Quality planning, independent evidence/process audit, nonconformities |
| Verification design and execution | Test Engineer / named verification owner | Requirement-based test plans, execution, actual results, defects |
| Baselines and configuration integrity | Configuration Manager / named configuration owner | Controlled identities, change history, evidence index, release dossier |
| Release and operations | Service owner | Release readiness, monitoring, recovery, support |

One person may hold several roles in low-risk work. Record who is accountable. A solo developer may use a separate review pass for routine work and must disclose the absence of independent review. High-risk changes require another qualified reviewer; an AI review does not supply independent human approval.

For AI execution, use distinct contexts and actor IDs for the eight roles in the [role workflow](10-role-workflow.md). A human holding several responsibilities does not justify collapsing AI author/test/audit contexts or claiming independent human assurance. The workflow's actor-label guard helps detect accidental role reuse; it does not authenticate agents or enforce filesystem permissions.

## Risk tiers

Choose a project tier and reassess each change. Use the highest consequence present; uncertainty can justify raising the tier.

| Tier | Typical context | Minimum assurance |
| --- | --- | --- |
| A: routine | Reversible internal tooling, non-sensitive data, limited outage cost | Concise records, automated checks, review pass, documented recovery |
| B: significant | Customer-facing service, personal data, payments, material availability needs | Independent review, explicit threat model, staged release, restore test, service objectives |
| C: critical | Credible injury, major financial harm, critical infrastructure, binding regulated assurance | Qualified independent assurance, domain-specific hazard analysis, controlled evidence, formal change/release authority |

Tier C is a starting signal for specialist involvement, not a safety certification. Determine applicable laws and standards, required independence, validation methods, and retention obligations before committing to the assurance plan.

## Working agreements

- Keep work items small enough to finish and validate within days. Split large changes by user outcome or risk reduction.
- Limit work in progress to team capacity; expose blockers and aging work. Prefer finishing to starting.
- Define severity and response expectations appropriate to the service, including out-of-hours ownership where needed.
- Keep a single versioned source for decisions and requirements; link from the tracker rather than duplicating conflicting copies.
- Store secrets in a secret manager and evidence containing sensitive data in access-controlled storage. Link it from the repository with retention and access rules.
- Review active work and blockers regularly; review risk and release readiness at each gate; inspect process outcomes monthly.

## Exceptions

An exception records the skipped control, reason, consequence, compensating control, owner, approver, expiry, and follow-up item. Apply it only to its stated scope. Expired exceptions block the next affected release. Never waive legal obligations or unresolved intolerable safety risks through a routine process exception.

## Measure to improve

Track deployment frequency, change lead time, change failure rate, failed-deployment recovery time, and reliability against service objectives. Also inspect escaped defects, rework, aging work, restore success, and stakeholder outcomes. Define each metric and its data source locally; compare a service to its own trend, not individual developers. Investigate changes in context rather than maximizing a score.
