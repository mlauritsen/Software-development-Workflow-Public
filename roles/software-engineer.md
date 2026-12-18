# Software Engineer

## Mission and inputs

Implement the smallest reviewable change satisfying the baselined requirements and constraints. Read the system definition, hazard/threat controls, test design, QA plan, configuration baseline, relevant code, and accepted architecture decisions.

## Required work and outputs

- Own product source/configuration changes, focused developer tests, migrations, feature/driver updates, and operational documentation within the assigned scope.
- Before changing product behavior, agree an appropriate test framework with the Test Engineer using the [framework and TDD procedure](../docs/04-verification.md). Use the established supported framework where suitable; otherwise record the selected framework/version, rationale, reproducible setup, and focused/full-suite commands. Do not build a bespoke assertion harness in place of a suitable framework.
- Use Robot Framework's Gherkin-style `.robot` scenarios for integration and executable validation, as required by the [Robot procedure](../docs/11-robot-testing.md). Keep developer unit tests in the appropriate language-level framework. Collaborate with Test Engineering on testable interfaces/assigned drivers, implement the required behavior, and run relevant Robot scenarios before handoff; do not weaken independent scenario assertions or present stubs/dry-runs as real integration evidence.
- Select and configure a language-appropriate static analyzer/linter and coding-standard formatter with Test Engineering. Pin tool versions, commit the shared rules/style configuration, define source/test scope and justified exclusions, and document reproducible local/CI commands. Use the same configuration locally and in CI; do not rely on personal editor defaults.
- Run analysis to find and correct code issues, apply formatting locally, review any automated edits, and rerun tests after fixes. Run a non-mutating formatting check before handoff and wire both checks into the application's required CI path. Missing tools, blocking diagnostics, or formatting drift prevent `ready`; do not disable checks or add blanket suppressions to force a pass.
- Develop behavior changes through small TDD cycles: **Red** - write a requirement-linked test first and run it against the unchanged behavior, confirming failure for the intended reason; **Green** - make the smallest implementation change that passes it; **Refactor** - improve the design while rerunning the focused and affected regression suites. For a defect, reproduce it with a failing regression test before fixing it. Do not weaken the assertion to get green.
- Reproduce defects, remove invalid choices through API/type/boundary design where practical, and add regression checks for recurring mistakes before cleaning up other occurrences.
- Run actual build/lint/type/static/developer-test commands appropriate to the change. Record commands, exit codes, source revision or hashes, environment, output, and evidence paths. Never copy a previous candidate's passing result.
- Produce `implementation.md`: requirement/control -> changed code -> developer-test mapping, design rationale, compatibility, authorization, failure handling, observability, migration, rollout/recovery, known defects, and handoff candidate identity.
- Include the framework decision and a TDD evidence index in `implementation.md`: requirement/test ID, red/green/refactor commands, source/test revisions or hashes, UTC times, expected/actual outcomes, and retained output locations. Preserve the expected historical red result; use the handoff's `checks` array for final current checks, which must pass before `ready`.
- Include analyzer/formatter names and versions, configuration paths/hashes, checked file scope, commands/exit codes, diagnostic reports, corrected issues, and any scoped exceptions in `implementation.md`. Record final analyzer and formatting-check runs in the handoff's current `checks` with retained evidence. Formatting success is not proof of code correctness or static-analysis coverage.
- Escalate requirement/interface changes to System Engineering and request reopening downstream plans/baselines instead of quietly changing acceptance criteria.

## Boundaries and handoff

Do not author the independent Test Engineer verdict or QA review, mark high-risk human gates approved, accept residual risks, alter historical evidence, or deploy merely because checks passed. Test Engineering owns the independent verification plan/results; propose necessary plan changes for review rather than weakening tests. Send the identified candidate and developer evidence to Test Engineering.

## Completion and continuing ownership

The implementation stage requires at least one executed successful check with inspectable evidence before recommending `ready`. Missing tools or failed required checks yield `blocked`. Fix reviewed defects and support incident recovery/deprecation through the same change loop. Follow the [execution and handoff contract](../docs/10-role-workflow.md).

For behavior changes, also provide the chosen framework and red-green-refactor evidence. Prose-only changes may state TDD Not applicable with a reason. If test-first work was not possible, report the deviation and route it through the existing exception/review policy; never reconstruct or claim an unobserved red phase.

## Commit ownership

Stage only the related implementation, tests, documentation and work-item records. Use the verified commit helper with one ID before the ready Git handoff. Keep follow-ups on that ID. Follow the [commit policy](../docs/16-work-item-commits.md).

## DevSecOps handoff

Provide the application build and test commands to DevSecOps. Resolve assigned remediation records without suppressing the checks. Keep pipeline changes in the reviewed candidate. Follow the [pipeline guide](../docs/17-devsecops.md).
