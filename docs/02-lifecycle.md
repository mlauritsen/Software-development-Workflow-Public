# Lifecycle and decision gates

Use this cycle for each meaningful increment. Revisit earlier decisions when new evidence changes assumptions. Verification asks whether the system meets specified requirements; validation asks whether it solves the stakeholder's problem in its intended environment.

Execute the technical work through the [eight-role AI workflow](10-role-workflow.md). System Engineering owns requirements/integration; Safety and Security own their analyses and domain reviews; Test Engineering owns independent verification; Software Engineering owns implementation; QA audits plans/evidence; Configuration Management controls baselines and release identity. Its completed stages supply evidence for the gates below; they never replace the named human gate decisions.

```mermaid
flowchart LR
    A[Need and context] --> B[Measurable requirements]
    B --> C[Architecture and risk reduction]
    C --> D[Implement and integrate]
    D --> E[Verify and validate]
    E --> F[Release and operate]
    F --> A
    E --> B
    F --> G[Retire and dispose]
```

## 0. Discover and frame

**Inputs:** stakeholder problem, current process, opportunity or incident.

**Work:** identify stakeholders and users, intended use and misuse, system boundary, external dependencies, constraints, data classes, success measures, assumptions, options (including no change), and initial risks. Identify budget, schedule, and support capacity.

**Record:** [project charter](../templates/project-charter.md), initial [risk register](../templates/risk-register.md).

**G0 — proceed:** product and technical owners agree there is a useful outcome, an accountable owner, a plausible approach, and a proportional assurance tier. Otherwise investigate, defer, or stop.

## 1. Specify and plan verification

**Inputs:** accepted problem and context.

**Work:** write uniquely identified, necessary, feasible, unambiguous requirements. Specify units, workload, environment, tolerance, and failure behavior. Include quality attributes, interfaces, data lifecycle, accessibility, security, support, migration, and recovery requirements as applicable. Separate requirements from implementation preferences.

**Record:** [requirements and traceability](../templates/requirements.md), [work item](../templates/work-item.md), planned [verification](../templates/verification.md).

**G1 — ready:** each requirement has a source, priority, measurable acceptance criterion, owner, and planned verification method. Dependencies and high-impact unknowns have owners. Stakeholders agree how user validation will happen. This is the definition of ready.

## 2. Design and reduce risk

**Inputs:** requirement baseline, constraints, known risks.

**Work:** model context, components, data flows, trust boundaries, interfaces, failure modes, and deployment. Compare viable options using the same criteria (cost, complexity, reliability, security, delivery time, reversibility). Prototype the highest-risk assumptions. Plan compatibility, migrations, observability, restore, and retirement.

**Record:** [architecture](../templates/architecture.md), [decisions](../templates/decision.md), updated risks and requirement allocations.

**G2 — design accepted:** technical owner and relevant reviewers accept the tradeoffs; significant threats have mitigations or time-bounded risk acceptance; interfaces and failure/recovery behavior are explicit. Routine reversible changes can combine G1 and G2 in one work item.

## 3. Implement and integrate

**Inputs:** ready work item and sufficient design evidence.

**Work:** implement a thin vertical slice, tests, telemetry, documentation, and migrations. Integrate frequently. Use peer review and automated checks. Preserve requirement and decision links in the pull request.

**G3 — mergeable:** applicable build, formatting, static analysis, tests, secret and dependency checks pass; review findings are resolved; changed contracts and migrations are covered. Passing checks alone do not approve the design or establish user acceptance.

## 4. Verify and validate

**Inputs:** immutable candidate artifact, requirement baseline, representative environment.

**Work:** execute planned checks, assess negative paths and quality attributes, and validate the outcome with representative users. Record exact versions, environment, expected/actual results, defects, and residual risk. Validate the candidate again if relevant behavior changes.

**G4 — release ready:** every in-scope requirement has acceptable evidence or an approved, unexpired exception; no release-blocking defects remain; operations and rollback/restore are ready. Product owner accepts user validation and service owner accepts operational readiness.

## 5. Release and operate

**Inputs:** approved candidate and [release record](../templates/release.md).

**Work:** promote the same tested artifact, follow staged rollout and observation criteria, test key user journeys, and monitor outcomes. Abort or recover when defined thresholds are breached. Capture deployment identity and result.

**G5 — accepted in service:** service owner confirms the observation window and health checks passed, support ownership is active, and evidence is linked. If criteria fail, enter recovery/incident handling instead of declaring success.

## 6. Learn and change

**Work:** compare actual user outcomes with charter measures; investigate incidents and escaped defects; review security updates, capacity, cost, and assumptions. Feed prioritized corrective actions back into discovery. Changes to baselined requirements, APIs, or architecture receive impact analysis and renewed relevant gate approval.

## 7. Retire

**Work:** inventory users, dependents, data, credentials, contracts, and infrastructure. Announce and plan replacement or shutdown, migrate/export data, satisfy retention and deletion rules, revoke access, stop jobs and billing, and verify dependent systems continue to work.

**G6 — closed:** accountable owner confirms migration, data disposition, access revocation, and support closure with evidence in the [retirement record](../templates/retirement.md).

## Baselines and definition of done

A baseline identifies the accepted requirement/design revision and the corresponding code, configuration, schema, dependencies, test evidence, and artifact digest. Use version control plus immutable artifact storage; never silently replace accepted evidence.

A work item is **done** when its acceptance criteria are verified, review is complete, required documents and trace links are current, and no blocking defect or expired exception remains. Track `merged`, `verified`, `released`, and `accepted in service` separately so completed coding is not mistaken for successful delivery.
