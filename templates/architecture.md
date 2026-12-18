# System architecture: {{PROJECT_NAME}}

Owner: TODO | Revision/date: TODO | Requirement baseline: TODO

## Context and boundaries

Describe users, external systems, trust boundaries, deployment environments, and dependencies. Add a context diagram. Distinguish owned components from external services and identify each interface owner.

## Components, data, and interfaces

- Component responsibilities and requirement allocation: TODO
- Data flow, classification, retention/deletion, backup, and residency: TODO
- Interface contracts, versioning, errors, units, authorization, timeout/retry/idempotency: TODO
- Concurrency, transactions, consistency, and failure behavior: TODO
- Deployment topology, configuration, and secrets handling: TODO

## Quality attributes and tradeoffs

- Measurable quality targets and capacity assumptions: TODO
- Alternatives and decision links: TODO
- Cost, complexity, technical debt, and reversibility: TODO
- Prototypes/experiments and remaining uncertainty: TODO

## Threats and failure modes

For each data flow and trust boundary, consider spoofing, tampering, disclosure, unavailable dependencies, privilege misuse, malformed input, overload, and partial failure. For critical systems, perform domain-specific hazard analysis with qualified reviewers.

| Threat/failure | Cause and affected requirement | Consequence | Mitigation | Verification | Residual risk / owner |
| --- | --- | --- | --- | --- | --- |
| TODO | TODO | TODO | TODO | TODO | TODO |

## Lifecycle readiness

- Observability, alerting, and diagnosis: TODO
- Migration, rollout, backward compatibility, and recovery: TODO
- Dependency support and update strategy: TODO
- Data portability, deprecation, and retirement: TODO
- Reviewer, decision, date, and accepted revision: TODO
