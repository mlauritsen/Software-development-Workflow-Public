# Verification and validation strategy

## Plan from requirements

Test Engineering owns the verification plan and execution; QA audits whether the plan and resulting evidence are sufficient; Safety/Security evaluate their domain obligations against that evidence. Software Engineering supplies developer tests and fixes. Configuration Management identifies the exact candidate and evidence baseline. Use the [role handoff contract](10-role-workflow.md) to preserve these boundaries.

For every requirement choose a verification method: inspection, analysis, demonstration, or test. Define the expected result before execution. Name the environment, representative data, tools, tolerances, and evaluator. Safety or regulatory claims may need additional validated tools, independence, and formal evidence.

Keep bidirectional traceability in the [requirements table](../templates/requirements.md): need -> requirement -> design/decision -> change -> test/evidence -> release. A test should name the requirement it supports, and the requirement should link to the evidence. An empty cell is a visible gap, not implied acceptance.

## Choose a test framework and develop test-first

Before implementation, the Software Engineer and Test Engineer record the developer unit-test framework decision in `test-design.md`; Software Engineering owns developer-test use and Test Engineering owns the independent verification plan. Prefer the existing supported project framework when it fits. If none fits, choose one appropriate to the actual stack rather than writing another bespoke assertion harness. Assess supported runtimes, test layers, isolation/fixtures, async support where relevant, deterministic execution, discovery/filtering, diagnostics, reporting, dependency maintenance, and CI compatibility. The user's separate choice for integration and executable validation is **Robot Framework with Gherkin-style scenarios**, described in the [Robot procedure](11-robot-testing.md).

Record framework names/versions, rationale, reproducible setup, configuration, focused/full-suite commands, and report locations. Configuration Management baselines them; QA audits suitability and reproducibility. Unit-test tooling remains stack-specific; Robot is required for the integration/validation layers. The kit's existing dependency-free PowerShell regression harness remains a separate compatibility check, not the default testing pattern for an adopted product. The runnable Robot suite adds actual CLI integration coverage without claiming it tests a product application.

For each behavior increment or defect fix, use small **red-green-refactor** cycles:

1. **Red:** write a test derived from a requirement or invariant before changing the implementation. Execute it against the current behavior and verify failure for the intended missing behavior. A broken test setup, import, or runner is not the intended red result; repair the setup and rerun.
2. **Green:** implement the smallest change that satisfies the assertion, then execute the same test. Do not relax the test to accommodate the implementation.
3. **Refactor:** improve the design with the test passing, and rerun the focused and affected regression suites. Record a no-op refactor decision when no cleanup is needed; the regression run is still required.

In `implementation.md`, link requirement/test IDs to red, green, and post-refactor commands, revisions or source/test hashes, UTC times, actual outcomes, and retained output. Preserve failed and successful runs. Red proves the test detected the intended missing behavior at that revision; it does not prove overall adequacy. Test Engineering performs independent verification of the resulting candidate, and QA audits the TDD evidence.

The expected historical red run belongs in the TDD evidence index and retained artifacts. The role handoff's `checks` array contains the final current checks; a successful final handoff must not list an unresolved failed check as passing or hide it as an expected red run. The coordinator checks handoff structure, not the authenticity or chronology of claimed TDD; Test Engineering/QA must inspect the content.

TDD may be Not applicable for prose-only changes or other genuinely non-executable work, with rationale. For executable work where test-first development cannot be followed, record the deviation and apply the existing exception/review policy. Tests added after implementation remain useful, but must be described truthfully as test-after. No retrospective red result, test execution, or exception approval may be invented.

## Static analysis and consistent formatting

Before implementation, Software Engineering selects an appropriate static analyzer/linter and coding-standard formatter with Test Engineering. Prefer established project tooling where it meets the language/toolchain needs. Record the coding-standard baseline, tool names and exact versions, rationale, reproducible installation, committed rules/style configuration and hashes, owned source/test scope, justified generated/vendor exclusions, diagnostic thresholds, exact commands, and report locations in `test-design.md` and `implementation.md`. Configuration Management baselines these choices and QA audits them.

Use the tools for their different purposes: analysis finds potential code defects, unsafe patterns, maintainability or rule violations; formatting makes the source layout consistent. A formatter does not establish semantic correctness, and a syntax parser does not substitute for a configured analyzer. One tool may provide both capabilities, but both checks and their results must be explicit. Select tools that actually support the project's languages rather than applying one formatter to every repository.

The developer loop is: run the analyzer, investigate and fix blocking diagnostics, apply the formatter locally, review the resulting diff, rerun affected tests, then run the analyzer and a non-mutating formatter check on the final candidate. Automated fixes need review; do not bundle an unrelated repository-wide reformat with a behavior change. For a legacy codebase, identify the agreed initial scope/baseline and prevent new violations without hiding unresolved blocking issues.

CI must use the same pinned versions/configuration and fail required checks for blocking diagnostics, configuration/tool errors, or formatting drift. The formatting CI step checks the committed source; it does not silently rewrite files to turn a failing check green. Prove the tooling integration with a representative synthetic code issue and misformatted input that fail, plus valid input that passes. These demonstrations are required when configuring or changing tooling, not new tests for every prose edit. Editor/on-save hooks are convenient additions, not replacements for reproducible CLI and CI checks.

Retain candidate revision/hashes, scope, configuration identity, commands, UTC times, exit codes, diagnostics, formatting result, fixes, and exceptions. Suppressions must be narrow and justified; skipped controls follow the existing owner/approver/expiry policy. Missing tools or runs are blockers where applicable, not passing results. Test Engineering inspects the results and reproduces relevant checks; QA verifies coverage, thresholds, exception handling, and CI enforcement. Project hosting protections must make the checks required before claiming they block merging.

For a C/C++ application, [clang-tidy](https://clang.llvm.org/extra/clang-tidy/) is an example analyzer and [clang-format](https://clang.llvm.org/docs/ClangFormat.html) an example formatter. After selecting pinned versions and project rules/style files, illustrative commands are:

```text
clang-tidy src/example.cpp -p build --warnings-as-errors='*'
clang-format --style=file -i src/example.cpp
clang-format --style=file --dry-run --Werror src/example.cpp
```

The analyzer example needs the real compilation database/build configuration; choose its checks and diagnostic policy deliberately. The formatter uses the project's `.clang-format` configuration. Expand the checked file list to the defined source/test scope. These examples are not installed tools or executed evidence for this PowerShell kit. Select corresponding supported tools for other languages.

The toolkit uses [Invoke-Quality.ps1](../scripts/Invoke-Quality.ps1) for PSScriptAnalyzer analysis and formatting checks and Pester unit tests. The [commit gate](../scripts/Invoke-CommitChecks.ps1) also checks package portability, automated workflow behavior and the Robot suite on the staged tree. Applications provide their own stack checks. Retain evidence for each required check, including failures.

## Layer checks by purpose

| Layer | What it establishes | When |
| --- | --- | --- |
| Formatting, lint, type/static analysis | Mechanical consistency and common defects | Local and pull request |
| Unit/property tests | Rules, invariants, boundary and error cases | Local and pull request |
| Integration/contract tests | Storage, API, queues, identity, and consumer compatibility | Pull request; full suite before release |
| End-to-end tests | A small set of critical user journeys | Candidate and post-deployment smoke checks |
| Performance and resilience | Latency/throughput/resource bounds and recovery under stated load/faults | Relevant changes and scheduled baseline runs |
| Security/privacy/accessibility | Threat mitigations, data controls, and usable access | Automated checks plus targeted expert/manual review |
| User acceptance | Intended users can achieve the intended outcome | Before accepting the increment |
| Recovery/migration exercises | Restore integrity, upgrade safety, and operational recovery | Before affected release and periodically |

Use production-like environments where behavior depends on infrastructure. Clearly record differences and their risk. Use synthetic or approved anonymized data. Isolate tests, control time and randomness when needed, and preserve failed-run diagnostics without secrets.

## Evidence rules

For this kit, run `powershell -NoProfile -File scripts/Invoke-Verification.ps1` (or `pwsh`). The [runner](../scripts/Invoke-Verification.ps1) combines structural checks with [automation regression tests](../tests/Test-Automation.ps1) and records JSON evidence. The [feature map](09-feature-map.md) identifies commands and invariants. For an application, add its actual tests and driver; passing kit checks provides no application evidence.

Record the requirement ID, test ID, source revision, artifact digest, configuration, environment, execution date, expected/actual results, and evidence location. Link defects and reruns; preserve earlier failures. A passing result for an older artifact does not automatically apply to a new candidate.

Coverage is diagnostic, not proof of correctness. Choose coverage goals based on critical behavior and code risk. Do not impose an arbitrary universal percentage. Where mutation or property-based testing adds confidence, target critical logic first.

Flaky tests receive an owner and deadline. A quarantine needs an explicit exception and substitute evidence for affected requirements. Retrying until green without investigation is not acceptance.

## Release blockers

- Failed required checks or missing evidence for a release-critical requirement.
- Unresolved critical security exposure, intolerable hazard, or data-loss risk.
- Broken critical user journey, incompatible migration, or unusable recovery plan.
- Missing operating owner, required approval, or expired relevant exception.

Define project-specific defect severity and thresholds before release. Accept residual risk explicitly with an owner and rationale. For Tier C, apply the domain's prescribed acceptance and independence rules.

## Validation

Use Robot Framework Given/When/Then scenarios for executable validation/acceptance tasks, with requirement tags, representative environment/data, explicit outcomes, and retained XML/HTML reports. Follow the [Robot procedure](11-robot-testing.md). Keep automated outcomes, real boundary coverage, manual observations, and the human acceptance decision distinct.

Use realistic tasks with representative users, including accessibility needs. Observe whether they achieve the outcome in the intended context, and compare against the charter's success measures. Record unexpected behavior and unmet needs even when all specification tests pass. Feed those findings into requirements rather than rewriting results to imply success.
