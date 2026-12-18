# Day-to-day delivery

## Plan a change

Create a [work item](../templates/work-item.md). Link the user need, requirement IDs, current behavior, intended result, exclusions, risk tier, dependencies, acceptance criteria, and test approach. For a defect, reproduce it and add a regression check where useful. For uncertain work, time-box an experiment with a decision criterion.

Before changing an accepted requirement or interface, identify affected consumers, data, tests, deployment, operations, and stakeholders. Record who accepts the change. Version externally consumed contracts and communicate deprecation timelines.

## Implement

1. Update from main; create a short-lived branch such as `feat/WI-001-export` or `fix/WI-002-timeout`.
2. Build a small vertical slice. Use feature flags when unfinished functionality must merge safely; give every flag an owner and removal date.
3. Validate input at trust boundaries; enforce authorization server-side; use safe defaults and explicit failure behavior.
4. Use pinned dependencies and a lockfile where supported. Document toolchain versions and a reproducible local build command. Configure an appropriate static analyzer/linter and automated formatter with shared versioned rules/style settings. Run analysis and correct blocking issues; apply formatting locally, review edits, then run a non-mutating formatting check. Use the same pinned tools/configuration in required CI checks; see [code-quality tooling](04-verification.md).
5. Use an appropriate test framework and TDD for behavior changes: write and execute a requirement-linked failing test first, implement the smallest passing change, then refactor while keeping focused and affected regression checks green. Include negative paths and integration boundaries; avoid tests that merely duplicate implementation. Follow the [framework selection and evidence procedure](04-verification.md).
6. Keep secrets, production personal data, build output, and local environment state out of version control. Maintain a stack-specific ignore file.
7. Update operational notes and records with the behavior change. Keep commits understandable and avoid unrelated refactors.

## Commit ownership

Follow [one work item per commit](16-work-item-commits.md). Include a single canonical ID in the subject. Commit implementation, tests, documentation and record changes together when possible. Keep follow-ups scoped to the same ID. Verify the staged tree before every commit. Only a reviewed, recorded exception can cover genuinely inseparable items. Never mix unrelated changes.

## Review

The author provides a concise problem/result description, requirement links, evidence, risk, and migration/recovery notes. The reviewer checks the design and tests, not only style:

- Does this satisfy the stated need and measurable requirement?
- Are boundaries, permissions, error handling, concurrency, and resource limits correct?
- Are backward compatibility, schema changes, third-party behavior, and retries safe?
- Can operators detect and diagnose failure without leaking sensitive data?
- Are tests credible for the consequence of failure? Are there untested assumptions?
- Is the solution understandable, maintainable, and proportionate?

Use [the pull request template](../.github/pull_request_template.md). Record blockers distinctly from suggestions. Require re-review after material changes. Configure protected branches so changes cannot bypass required CI and review; see [automation](06-automation.md).

## Merge and release

Prefer trunk-based development with short-lived branches. Keep main buildable and releasable; fix or revert a break promptly. Choose a consistent merge policy that preserves traceability. Use release branches only for a documented support need, and track fixes across maintained versions.

Merging does not authorize production release. Release follows the project's risk-tier policy and the [operations procedure](05-operations.md). Emergency fixes still need a work item, focused evidence, named release authority, and recovery plan; record any temporary exception and complete deferred review promptly with a deadline.

## AI-assisted work

Assign work using the [eight-role workflow](10-role-workflow.md). Plan tests and QA expectations before implementation, establish the configuration baseline, and route the implementation candidate through Test Engineering, Safety/Security review, QA audit, and Configuration Management. Reopen affected stages when findings change their inputs; do not let the code author write the independent verdict.

Follow the [agent development loop](08-agent-workflow.md). Locate the feature and its reusable driver in the [feature map](09-feature-map.md), reproduce the behavior, implement a focused change, and exercise it with inspectable evidence. Each recurring correction should become an API constraint, static rule, or regression case where useful; capture enforcement and its limits using the [engineering-control template](../templates/engineering-control.md).

Use AI to help draft requirements, compare options, implement bounded changes, and identify test cases. The accountable human owns the outcome. Give the agent the work item, constraints, relevant decisions, and acceptance criteria. Inspect generated code, dependencies, citations, and commands. Treat generated results as unverified until checks or source evidence support them.

Never send credentials, restricted code, or personal data to an unapproved service. Do not accept agent claims of tests passing without actual execution evidence. High-risk approval requires a qualified human. Keep the same review and assurance standard regardless of who or what authored the change.
