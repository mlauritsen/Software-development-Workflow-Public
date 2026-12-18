# AI workflow with eight separate engineering roles

This is the role-based execution layer for the [agent loop](08-agent-workflow.md) and [lifecycle gates](02-lifecycle.md). The [machine-readable plan](../roles/workflow.json) assigns fifteen stages to eight roles. The [workflow CLI](../scripts/Invoke-AIWorkflow.ps1) creates a run, identifies ready tasks, builds role-specific briefs, records evidence-bearing handoffs, and reopens affected work without discarding history.

## Roles and ownership

| Role | Owns | Must not take over |
| --- | --- | --- |
| [System Engineer](../roles/system-engineer.md) | Stakeholder-to-system requirements, architecture/interfaces, allocation, impact analysis | Product acceptance or residual-risk authority |
| [Safety Engineer](../roles/safety-engineer.md) | Hazards, safety constraints, safety evidence review | Security analysis, implementation, human safety acceptance |
| [Security Engineer](../roles/security-engineer.md) | Threat model, security/privacy constraints, adversarial review | Safety analysis, implementation, access or exception approval |
| [DevSecOps Engineer](../roles/devsecops-engineer.md) | Pipeline design, implementation, scans, delivery evidence and recovery | Independent security review, risk acceptance or deployment approval |
| [Software Engineer](../roles/software-engineer.md) | Product implementation, developer tests, migration/operational changes | Independent verification verdict or QA audit |
| [Quality Assurance](../roles/quality-assurance.md) | Assurance plan, process/evidence audit, nonconformities | Product implementation or Test Engineering's execution verdict |
| [Test Engineer](../roles/test-engineer.md) | Requirement-based test design, independent execution, defect reproduction | Product fixes, requirement acceptance, QA sign-off |
| [Configuration Manager](../roles/configuration-manager.md) | Controlled baselines, candidate identity, change/evidence integrity, release dossier | Source/test verdict changes or release authorization |

Product/stakeholder, service, and release owners remain accountable humans. The coordinator routes tasks and findings and does not become a separate engineering authority. AI assessments are recommendations. Separate AI contexts do not meet a requirement for qualified independent human review.

## Stage graph and handoffs

Each generated brief also supplies the stage's pinned pstack skill paths, use conditions, hashes, and host/role adapter. Follow the [pstack integration procedure](13-pstack-integration.md): read the adapter first and use relevant skills inside this role, not as a replacement coordinator. Include applied skill/revision and adaptation evidence in the normal handoff artifact. Upstream delegation, TDD exceptions, PR/shipping, and review instructions remain subject to this workflow's stronger requirements and task authorization.

```mermaid
flowchart TD
    S[System Engineer: system definition] --> H[Safety Engineer: hazard analysis]
    S --> T[Security Engineer: threat analysis]
    H --> P[Test Engineer: test design]
    T --> P
    P --> D[DevSecOps: pipeline design]
    H --> D
    T --> D
    D --> Q[Quality Assurance: quality plan]
    P --> Q
    Q --> B[Configuration Manager: baseline]
    B --> DI[DevSecOps: pipeline implementation]
    D --> DI
    DI --> I[Software Engineer: implement]
    B --> I
    I --> E[Test Engineer: execute]
    E --> V[DevSecOps: pipeline verification]
    I --> V
    V --> HR[Safety Engineer: safety review]
    V --> TR[Security Engineer: security review]
    E --> HR
    E --> TR
    HR --> QR[Quality Assurance: evidence audit]
    TR --> QR
    QR --> R[Configuration Manager: release dossier]
    R --> U[Accountable human: release decision]
```

| Stage ID | Responsible role | Required artifact | Exit recommendation |
| --- | --- | --- | --- |
| `system-definition` | System Engineer | `system-definition.md` | Requirements/architecture sufficiently explicit for analysis |
| `safety-analysis` | Safety Engineer | `hazard-analysis.md` | Hazards, constraints, verification obligations, and escalation recorded |
| `security-analysis` | Security Engineer | `threat-model.md` | Threats, mitigations, permissions, and negative tests allocated |
| `test-design` | Test Engineer | `test-design.md` | Appropriate framework/version, reproducible commands, and requirement-based acceptance/failure cases selected with the developer |
| `devsecops-design` | DevSecOps Engineer | `pipeline-design.md` | Project build, coverage, thresholds and environment policy mapped |
| `quality-plan` | Quality Assurance | `quality-plan.md` | Coverage, review boundaries, and evidence rules audited |
| `configuration-baseline` | Configuration Manager | `baseline-manifest.md` | Source/requirement/design/test/configuration baseline identified |
| `devsecops-implementation` | DevSecOps Engineer | `pipeline-implementation.md` | Pipeline configured and positive and negative checks executed |
| `software-implementation` | Software Engineer | `implementation.md` | Framework-based red-green-refactor evidence and identified candidate available; final executed checks pass |
| `test-execution` | Test Engineer | `test-results.md` | Actual candidate-specific results available; executed checks required |
| `devsecops-verification` | DevSecOps Engineer | `pipeline-verification.md` and `security-report.json` | Executed [security checks](17-devsecops.md) pass for the frozen revision |
| `safety-review` | Safety Engineer | `safety-review.md` | Safety obligations assessed against candidate evidence |
| `security-review` | Security Engineer | `security-review.md` | Threat mitigations assessed against candidate evidence |
| `quality-review` | Quality Assurance | `quality-review.md` | Traceability, evidence, findings, exceptions, and review separation audited |
| `configuration-release` | Configuration Manager | `release-dossier.md` | Exact reviewable package assembled with remaining human decisions |

Safety/Security analyses can be worked in parallel after System Engineering; their post-test reviews can also be worked in parallel. Other stages follow their declared dependencies. Serialize state mutations. Roles write their own artifacts; reviewers send findings back to the owning role instead of editing its verdict.

Software Engineering owns developer TDD using an appropriate framework. Test Engineering assesses framework fit, plans acceptance cases before implementation, and independently verifies the candidate and developer evidence afterward; QA audits both the process and evidence. Follow the [framework selection and red-green-refactor procedure](04-verification.md). The stage graph plans tests early; it does not require the developer to postpone writing tests until the later independent execution stage.

Integration and executable validation use **Robot Framework with Gherkin-style `.robot` scenarios**, per the [Robot procedure](11-robot-testing.md). Test Engineering owns independent scenarios, drivers and execution; Software Engineering supplies behavior/assigned driver changes; QA audits coverage/results; Configuration Management preserves suite/library/environment and candidate identities. Unit-test tooling remains language-appropriate. Robot reports support validation but do not supply stakeholder or qualified human acceptance.

Software Engineering also configures and runs appropriate static-analysis/lint and coding-standard formatting tools. Test Engineering assesses their scope and verifies their reports, QA audits the rules/CI enforcement and exceptions, and Configuration Management preserves pinned versions/configuration. Use the [code-quality tooling procedure](04-verification.md): fix analyzer findings, format locally, and require a non-mutating CI formatting check. A passing formatter, parser, or behavioral suite is not evidence that another check ran.

## Start a run

For an application using the toolkit externally, follow [global registration and project startup](12-global-workflow.md). Pass WorkflowRoot for shared assets and ProjectRoot for that application's records on subsequent CLI calls. The same-root commands below remain supported for the kit itself and existing adopters.

Choose and justify the risk tier first. For an isolated example use `./scripts/Start-WorkflowDemo.ps1`. For a real project, complete intake before initialization. Select a fresh ID and supply the assessed tier.

```powershell
$project = Read-Host 'Application directory'
$id = Read-Host 'Unused WI number including the WI- prefix'
$cli = './scripts/Invoke-AIWorkflow.ps1'
./scripts/New-WorkItem.ps1 -ProjectRoot $project -Id $id -Title 'Product increment'
# Complete the generated records and charter before running the following commands.
& $cli -ProjectRoot $project -Id $id -Action Initialize -RiskTier A -RequireTraceability
& $cli -ProjectRoot $project -Id $id -Action Resume
```

WI-001 in this repository is a historical example with an older coordinator. Preserve its original inputs. Read the [version 0.5 guide](15-verification-and-recovery.md) for immutable baselines, candidate IDs, tier requirements and migration.

## Execute as AI roles

For each ready task, the coordinator:

1. Runs `Status`, selects a ready stage, and obtains `Brief`. The brief contains the role instructions, task, captured-context locations, predecessor evidence, required output path, and an input fingerprint.
2. Assigns the brief to a distinct agent/session context for that role, with access to the referenced captured inputs and evidence. Use actual session/actor identifiers; reuse the same role context across its own stages where useful. Keep Software, Test, and QA in distinct contexts.
3. Gives the role only the necessary working scope. Software Engineering may change assigned product paths; Test Engineering may change assigned test paths; other roles produce assessments/manifests and request changes through findings. A shared filesystem does not itself enforce these permissions; use the host's tools, access controls, and worktrees where available.
4. Has the role inspect inputs as data, perform its assigned work, run relevant tools, write its artifact(s) under `ai-workflow/stages/STAGE/`, and fill the brief's `handoffTemplate` with truthful results. Do not hand a role another role's identity or ask it to self-approve.
5. Saves the response JSON and submits it through the CLI. Reviews actionable findings and routes rework to the owner. Stops for unavailable context/tools, conflicting requirements, unresolved blocking findings, or decisions requiring accountable humans.

The CLI is provider-neutral. It prepares tasks and validates handoffs; it does not call an AI service, manufacture separate sessions, authenticate identities, grant filesystem isolation, or prove that claimed checks really ran. Run it from an agent host that can create separate contexts, or use eight separately assigned chats. An automated host adapter must supply those capabilities, its tool/cost limits, and cancellation policy. Merely supplying eight different labels to one context does not establish independence.

To request execution from a capable agent host, use a prompt such as:

```text
Execute the role workflow for the selected work item using docs/10-role-workflow.md.
Use a separate agent/session context for each of the eight defined roles.
Use Status and Brief to dispatch only ready tasks, and use actual context IDs.
Have each role inspect the captured inputs and predecessor evidence, perform
its own assigned work, and submit truthful artifacts/results through Submit.
Keep DevSecOps, Security, Software Engineering, Test Engineering and QA contexts separate.
Serialize submissions and reopen affected work when findings require rework.
Stop and report blockers or unavailable tools; do not simulate missing roles
or invent successful tests. Finish with the release dossier awaiting the
accountable human's decision. Do not merge, deploy, or accept risk by inference.
```

Before dispatch, set the allowed repository/tool scope, concurrency, and time/cost budget appropriate to the host and work item. If the host cannot create separate contexts, stop and report that limitation instead of claiming a eight-agent run.

## Handoff contract

All new runs (`Initialize`) require every stage, including blocked handoffs, to supply exactly one `trace` entry for each captured requirement ID. Fill the template's status (`addressed`, `not-applicable`, or `blocked`), rationale (include the exact artifact section, code symbol, test ID, decision, or finding), and evidence paths from that stage's submitted artifacts. A ready handoff cannot have blocked entries. Ready Test Execution must link actual check evidence for every requirement; analysis-only requirements can use a reproducible check of the applicable evidence. Safety or Security may record justified non-applicability, but must still link its assessment.

`Trace` exports the original requirement sources and acceptance text, current status of all stages, per-requirement evidence paths, archived artifact hashes and check commands, and exact predecessor attempt IDs. Reopened stages show pending without stale active links; historical handoffs remain archived. The coordinator enforces coverage and referential integrity, not the truth of stakeholder attribution or adequacy of evidence; role reviewers still verify those.

Copy the `handoffTemplate` from the current brief (based on the [JSON template](../templates/role-handoff.json)). Required fields:

- `stageId`, `roleId`, `schemaVersion`: match the planned task.
- `actorId`: actual agent/session identity. An actor already used for another role in this run is rejected, including after reopening.
- `inputFingerprint`: copied from the fresh brief. Direct and upstream rework invalidate old fingerprints. Keep the returned `candidateId` for implementation and every later stage. Implementation and test execution supply `toolVersions` as an array of strings.
- `disposition`: `ready` or `blocked`. Neither means a human gate was approved.
- `summary`, `assumptions`, `findings`: state what was done and what remains unknown. Findings contain `id`, `description`, Boolean `blocking`, and `status` (`open` or `resolved`). An open blocking finding prevents `ready`.
- `artifactPaths`: nonempty files relative to the run root, confined lexically to the assigned stage directory; include the required artifact. Use forward slashes. Keep authoritative sensitive evidence in approved controlled storage and place a safe evidence index in the stage output.
- `checks`: actual command records with `command`, integer `exitCode`, and `evidence` matching an included artifact path. Implementation and test-execution stages need at least one executed successful check before `ready`; any listed failed check prevents `ready`. Missing or unrun required checks must be reported as blockers, not assigned fabricated exit codes.

For behavior changes, `implementation.md` must identify the selected framework/version and requirement-linked red, green, and refactor evidence (commands, revisions/hashes, times, outcomes, retained artifacts). Preserve expected historical red runs in that index and `artifactPaths`; the handoff's `checks` describe final current checks. The coordinator does not prove TDD chronology or framework suitability from JSON. Test Engineering and QA inspect these explicitly, including truthful Not applicable rationale for prose-only work and disclosed deviations for executable work.

Also identify the analyzer/linter, formatter, coding standard, pinned tool/configuration identities, checked scope, diagnostics policy, findings/fixes, and justified exceptions in the implementation/evidence index. Include applicable final analyzer and non-mutating formatting-check results in current `checks` and retain their reports in `artifactPaths`. Missing execution, blocking findings, and formatting drift prevent a ready recommendation; the role reviewers inspect report content and actual CI enforcement because the generic coordinator does not authenticate tool execution or infer a tool's coverage from its command string.

For integration/validation, index requirement/scenario IDs, Robot/Python/driver versions, suite/resources, actual component boundaries, environment/data, CLI selectors, expected/actual outcomes, and XML/HTML result locations. Include the final Robot invocation/exit code in current `checks` and retain its safe evidence artifacts; failed or required unexecuted scenarios block readiness. Keep the separate human validation decision explicit. Copy only safe reports/indexes into stage artifacts when controlled evidence lives elsewhere.

For example, a completed command record has this shape (replace every value with actual execution evidence):

```json
{
  "command": "the exact command actually executed",
  "exitCode": 0,
  "evidence": "stages/test-execution/actual-command-output.txt"
}
```

Submit the role's saved JSON:

```powershell
& $cli -ProjectRoot $project -Id $id -Action Submit -Stage system-definition -SubmissionPath path-to-actual-handoff.json
```

The runner validates the contract before altering state, captures copies of artifacts and the handoff under a new history ID, records hashes/actor/time, and unlocks dependents only for `ready`. A `blocked` result is preserved and blocks its dependents. Ready/blocked claims still need evidence-content review by the responsible roles. Keep snapshots and history immutable; integrity checks reject missing or altered captured evidence.

## Rework and changed baselines

Return the issue to the earliest affected stage:

```powershell
& $cli -ProjectRoot $project -Id $id -Action Reopen -Stage software-implementation -Reason 'TEST-007 exposed an authorization failure'
```

Reopening resets that stage and all transitive dependents to pending and preserves every prior submission/artifact snapshot. Unrelated branches remain valid. Obtain fresh briefs before resubmitting. A clarification within the captured baseline reopens `system-definition`; changed hazard/threat analysis reopens its analysis stage and invalidates later plans and evidence. Include revised allocated requirements in the new system-definition artifact, preserving their IDs and rationale. Initial source-context snapshots remain the original request; a fundamentally new scope, changed tier, or revised workflow definition requires a new work item/run with reviewed inputs.

When updating role policy before any role work has started, an existing run may be archived intact and a fresh run initialized for the same work item. First verify all stages are pending, every result is null, and history is empty; preserve the complete old run under a distinct archive directory and record the reason. Do not replace its hashes or edit captured inputs to make the new definition appear compatible. A run containing role submissions requires explicit migration planning or a separate work item/run, not this unstarted-run procedure.

Do not modify historical snapshots to repair a test or verdict. If captured evidence was accidentally changed, restore the original bytes from controlled history. The runner detects integrity loss and will not bless edited evidence. Local hashes detect accidental changes; they are not tamper-proof attestation. Hosting protections and qualified reviewers remain necessary for higher-risk work.

## Gates, operations, and retirement

Map System/analysis outputs to G1/G2, implementation and tests to G3, and candidate/domain/QA reviews plus the release dossier to G4 inputs. `Status` becomes `AwaitingHumanReleaseDecision` after all fifteen stages complete. It never changes the external release decision from pending, deploys an artifact, or marks G4/G5 accepted. Named humans record required approvals and risk acceptance in the canonical work/release records under the [operating model](01-operating-model.md).

After an authorized release, Configuration Management records the actual deployed identity and observation evidence; Test Engineering verifies smoke/recovery checks; Safety/Security monitor relevant assumptions; System Engineering evaluates outcomes; QA audits completion and exceptions. G5 remains the service owner's decision. Use the [operations procedure](05-operations.md).

Incidents, emergency fixes, dependency updates, and retirement are new controlled work items using the same eight-role loop. For retirement, System Engineering identifies consumers/closure criteria; Safety/Security assess shutdown, data and access consequences; Software Engineering implements authorized migration/decommission changes; Test Engineering verifies disposition/dependencies; QA audits completeness; Configuration Management preserves the closure baseline and [retirement evidence](../templates/retirement.md). G6 remains an accountable human decision.

## Verify the workflow machinery

Run the [shared verification command](../scripts/Invoke-Verification.ps1). Structural checks validate the eight briefs and required stage dependencies; behavioral cases exercise scheduling, identity-label separation, stale handoffs, missing/failed evidence, blocking, downstream invalidation, history preservation, and the terminal pending human decision. Synthetic role results in tests validate this machinery only; they are not eight actual engineering assessments of a product.

## Role dispatch profiles

Run `scripts/Invoke-RoleQueue.ps1` with `-ProjectRoot`, `-Id` and a trusted external `-AdapterDirectory`. Auto selects the row for the captured risk tier. `-Profile` can raise the profile. Set `-MaxStages` to explicitly control the batch length. Invoke again to resume.

| Minimum tier profile | Default stages per invocation | Maximum retries per stage |
| --- | ---: | ---: |
| A Lightweight | 3 | 0 |
| B Standard | 6 | 1 |
| C Full | 15 | 3 |

The project retry limit can be stricter. Lightweight sends compact JSON. Adapters receive `WORKFLOW_PROFILE` and the existing credit ceiling. Use concise evidence for routine changes. All profiles preserve the same stage dependencies, tier-specific evidence, independent role assignments and human release decision.

After a pause or interruption, the next invocation verifies any saved checkpoint before reusing it. A changed checkpoint needs inspection. `-FreshAttempt` starts a new paid attempt. Existing reservations remain charged.

## Recover a paused run on another machine

Stop the first worker. Restore the same source, byte-identical records, toolkit pin, budget, and complete private dispatch directory (including the project ledger) from a trusted backup. Use the same toolkit fingerprint and trusted adapters on the new host. Confirm the pin and run with Test-WorkflowHealth.ps1 before restarting Invoke-RoleQueue.ps1. Keep one active writer. Never combine divergent ledgers. If the checkpoint or captured inputs differ, stop and reconcile the backup before spending more credits.

Run `pwsh -File tests/operations/Test-Recovery.ps1` for a disposable local rehearsal. Hosted checks transfer only a synthetic fixture between runners. A real backup needs authenticated, access-controlled transport.

## Preview dispatch reservations

Append `-EstimateOnly` to your normal Invoke-RoleQueue.ps1 command with the same adapter directory, profile and stage limit. This runs status and checkpoint validation and can create lock files. It never starts an adapter or reserves credits. A pending first handoff costs no new reservation unless `-FreshAttempt` is selected.

`firstAttemptUnits` assumes one attempt per new stage. `includingRetries` includes all configured retries up to the profile cap. The batch assumes all remaining stages can proceed in order. Blockers may stop it earlier. A warning before dispatch means the upper estimate exceeds available units. Reduce `-MaxStages` to limit the batch. Other workers can consume budget after preview, so the locked reservation check still runs for every attempt. Units are local limits, not provider invoices or account balances.
