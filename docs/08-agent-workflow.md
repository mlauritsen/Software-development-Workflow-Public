# Agent development with enforceable checks

Use this loop alongside the [lifecycle gates](02-lifecycle.md). It adapts Lauren Tan's [All Code Is Slop (Except Mine)](https://www.youtube.com/watch?v=O_zcc6Xl12g), using the [official talk and transcript](https://ai.engineer/talks/O_zcc6Xl12g-all-code-is-slop-except-mine). The source prioritizes API and architecture constraints, deterministic checks, runtime/formal verification, and a small amount of prose; it also demonstrates feature maps and reusable drivers. The procedure below is this kit's implementation, not a claim to reproduce the speaker's private system.

## The working loop

Use the [eight-role execution layer](10-role-workflow.md) to assign this loop: System Engineering frames it; Safety/Security allocate constraints; Test Engineering plans independent verification; QA checks the plan; Configuration Management baselines it; Software Engineering implements; then verification/domain reviews/QA feed the release dossier. Keep separate role contexts and evidence-bearing handoffs.

1. Select one measurable requirement and its risk tier. Find the behavior in the [feature map](09-feature-map.md); add a missing entry before changing a feature.
2. Reproduce the existing behavior through its documented CLI or test driver. Record the expected result, failure cases, and source revision. For a new feature, establish a failing acceptance case first where practical.
3. Choose the strongest useful control: remove the invalid choice through an API/type/boundary, enforce a static rule, or add a behavioral test. Reserve written guidance for decisions requiring judgment.
4. Implement a small change and run focused checks. When correcting a recurring agent mistake, add the regression case or boundary check before cleaning up other occurrences. Record the control with the [engineering-control template](../templates/engineering-control.md).
5. Exercise the feature as a user would using its reusable driver. Inspect output, state transitions, error paths, and relevant resource bounds. For a UI, capture screenshots/video where they establish behavior; for a CLI, keep command output and resulting files. A screenshot alone cannot establish authorization, race safety, or data integrity.
6. Run the shared verification entry point, inspect its evidence, and update feature/control links. A failed required check blocks readiness; correct the issue rather than retrying until green.
7. Present the behavior, evidence, residual uncertainty, and risk to the reviewer. Apply the existing gate and release authority rules. Feed escaped defects back into this loop as new reproducible cases.

## Run this kit

From the repository root:

```powershell
powershell -NoProfile -File scripts/Invoke-Verification.ps1
# PowerShell 7, including Linux:
pwsh -NoProfile -File scripts/Invoke-Verification.ps1
```

On Windows, the process-scoped execution-policy option described in the [README](../README.md) may be needed. The runner launches checks using its own PowerShell executable, so each CI matrix leg exercises that runtime. It continues to the second check after a first-check failure, returns nonzero if any check failed, and writes a new JSON evidence file under `.workflow-evidence/`. An explicit existing report path is rejected.

```powershell
powershell -NoProfile -File scripts/Invoke-Verification.ps1 -SourceRevision YOUR_ACTUAL_REVISION
```

`GITHUB_SHA` supplies the revision in GitHub Actions. Without a supplied revision it remains unknown; source file SHA-256 hashes still identify the maintained inputs captured at the start. Do not edit those inputs during verification. The report contains commands, exit codes, output, UTC times, platform, runtime, and hashes. It is diagnostic evidence, not a signed attestation or approval. Do not add checks that print secrets or private data. Fatal setup errors, cancellation, or job termination can prevent a report; a missing report is an evidence gap.

## Controls implemented in this kit

| Control | Recurring mistake prevented | Enforcement | Negative evidence |
| --- | --- | --- | --- |
| CTRL-001 | Broken PowerShell can look like a valid nonempty file | Parse all scripts under the maintained script/test trees | CHK-006 and CHK-007 introduce invalid syntax |
| CTRL-002 | A local Windows link works while its repository casing is wrong | Exact-case local paths inside the repository | CHK-004, CHK-005, and CHK-008 break a target or boundary |
| CTRL-003 | Record creation overwrites previous work or leaves incomplete input-driven output | ID/title validation, existing-directory refusal, read inputs before writing | GEN-002 through GEN-006 |
| CTRL-004 | A green claim hides a failed or unexecuted command | Shared runner records both check results and fails on any nonzero exit | RUN-001 through RUN-004 use isolated synthetic commands |

Run the [automation suite](../tests/Test-Automation.ps1) to execute these cases. It does not infer approvals from records or validate an application. The work item records this increment's requirements and remaining limits.

## Apply to an application

Copy the [feature-map template](../templates/feature-map.md), populate it from real user journeys, and connect exact build, lint, type, dependency-boundary, and behavioral-test commands to the project's CI. Use a driver that can reset synthetic data, enter known states, perform actions, and return inspectable results. Keep setup/teardown deterministic and never target production by default.

For stateful features, specify allowed and forbidden transitions and test them. Add generated/property cases for meaningful invariants with a recorded seed and a minimized failing example. Consider TLA+ when interleavings or distributed states are the main risk; consider proof tools for bounded algorithm properties. Record assumptions and the relationship between model and implementation. These tools are choices for a real problem, not prerequisites or proof that the deployed system is correct.

Once repeatable checks protect the inner loop, consider a sandboxed outer loop: release candidate -> exercise/fuzz -> preserve a reproduction -> propose a focused fix -> run required checks -> review under the established policy. Define a time/cost budget, stop conditions, allowed paths, and recovery before enabling it. This kit supplies no agent service, credentials, unattended loop, automatic merge, or deployment integration. The [operating model](01-operating-model.md) continues to govern reviewer independence and release authority.

Local role orchestration is provided by the [role workflow CLI](../scripts/Invoke-AIWorkflow.ps1); the agent/model host remains a separate execution boundary.

## Judge improvement

Compare escaped defects, reverts, recovery, user-journey correctness, and representative latency/resource measurements over time. Record check duration and flaky failures so verification remains usable. PR volume and token allocation describe effort; they are not acceptance targets. Add one useful enforced control for a repeated failure, then measure whether it reduced that failure.
