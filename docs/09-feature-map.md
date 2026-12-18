# Feature map: workflow kit

These are the kit's actual CLI features. Run commands from the repository root using Windows PowerShell 5.1 or PowerShell 7 (`pwsh` in place of `powershell`). The [shared verification command](../scripts/Invoke-Verification.ps1) exercises the structure checker and automation suite.

| Feature / user intent | Entry point and command | Observable result / invariant | Failure paths and evidence |
| --- | --- | --- | --- |
| FEAT-001: create linked work records | [Generator](../scripts/New-WorkItem.ps1): `./scripts/New-WorkItem.ps1 -ProjectRoot $project -Id $unusedId -Title 'My next outcome'` | Five linked records in a new directory; literal ID/title substitutions; previous records preserved | GEN-001 through GEN-006 in the [suite](../tests/Test-Automation.ps1); rejects duplicates, invalid inputs, and missing templates |
| FEAT-002: check kit integrity | [Checker](../scripts/Test-Workflow.ps1): `powershell -NoProfile -File scripts/Test-Workflow.ps1` | Required files are nonempty, maintained PowerShell parses, checked local link targets exist with exact case inside the repository | CHK-001 through CHK-009 in the [suite](../tests/Test-Automation.ps1); nonzero exit for a violation |
| FEAT-003: verify and collect evidence | [Runner](../scripts/Invoke-Verification.ps1): `powershell -NoProfile -File scripts/Invoke-Verification.ps1` | Both checks run using the active runtime; fresh JSON records source hashes, environment, commands, and results; any failed check fails the run | RUN-001 through RUN-004 in the [suite](../tests/Test-Automation.ps1); preserves failed-check diagnostics and refuses evidence overwrite |
| FEAT-004: coordinate separate AI engineering roles | [Role runner](../scripts/Invoke-AIWorkflow.ps1): `./scripts/Start-WorkflowDemo.ps1` | Eight roles and fifteen dependency-ordered stages; separate actor labels, input fingerprints, retained handoffs, and downstream rework; terminal state awaits human decision | ROLE-001 through ROLE-011 in the [suite](../tests/Test-Automation.ps1); see the [execution guide](10-role-workflow.md) |
| FEAT-005: execute integration/validation scenarios | [Robot suite](../tests/robot/workflow_acceptance.robot): selected Python `-m robot --outputdir .workflow-evidence/robot-RUN_ID tests/robot` | Real kit CLI boundaries exercised with Gherkin-style steps, requirement tags, isolated fixtures, normal failure status, and XML/HTML results | Duplicate and premature-task rejection plus missing-manifest failure; [Robot setup and evidence guide](11-robot-testing.md) |
| FEAT-006: start a project without copying the toolkit | [Starter](../scripts/Initialize-SoftwareProject.ps1): `-WorkflowRoot TOOLKIT -ProjectRoot APPLICATION -Name NAME -RiskTier A` | Project-local draft records, package reference and pending role run; shared implementation stays external | Robot external roots/startup/pin/isolation/overwrite cases; [global guide](12-global-workflow.md) |
| FEAT-007: make the coordinator available across workspaces | [Installer](../scripts/Install-WorkflowSkill.ps1): preview with `-WhatIf`, then register for the user | Managed user skill/location and scoped startup rule, preserving other instructions | Temporary-profile preservation, override, reinstall, collision and installed-pointer startup cases |
| FEAT-008: use pinned pstack skills inside owned role stages | [Role runner](../scripts/Invoke-AIWorkflow.ps1): existing `Brief` command | Stage-specific readable skills, source revision/hashes, adapter instructions, and implementation playbooks; altered/missing sources or mappings fail before state writes | WI-003/REQ-001 through REQ-004 in the integration record; Robot brief, tamper, inventory, mapping, pin and external-root cases |
| FEAT-009 demo and recovery | [Demo](../scripts/Start-WorkflowDemo.ps1), `Resume`, `Diagnose`, `MigrationPlan` | Fresh project, revision-aware brief and read-only migration advice | Robot onboarding, ROLE-012 and tier unit cases |
| FEAT-010 trace and candidate | [Coordinator](../scripts/Invoke-AIWorkflow.ps1), `Trace`, `Candidate`, `ValidateEvidence` | All rows validated, matrix and candidate-bound release evidence | ROLE-009, Robot mixed input, Pester lineage and identity |
| FEAT-011 quality and portability | [Quality gate](../scripts/Invoke-Quality.ps1), [checkout test](../tests/Test-Portability.ps1) | Static rules, drift and unit failures stop CI. Equivalent checkouts match. | Pester quality probes and opposite autocrlf checkouts |

The WI-016 record adds FEAT-012. The [commit helper](../scripts/Commit-WorkItem.ps1) invokes the hook on staged paths. The [real Git scenarios](../tests/robot/commit_policy.robot) cover staged checks, ownership, exceptions, existing hooks and invalid intermediate commits.

See WI-006 through WI-015 and the [recovery procedure](15-verification-and-recovery.md).

Requirements: WI-001/REQ-001 through REQ-005 in the implementation record. Controls: CTRL-001 through CTRL-004 in the [agent workflow](08-agent-workflow.md).

The role extension is traced to WI-001/REQ-006 through REQ-009 in the same record. Workflow state guards are structural controls, not proof of identity, evidence authenticity, or engineering correctness.

FEAT-014 links WI-018 to [DevSecOps](17-devsecops.md), the [pipeline generator](../scripts/New-DevSecOpsPipeline.ps1), [scan tests](../tests/test_pipeline.py) and [startup scenarios](../tests/robot/workflow_acceptance.robot).

FEAT-013 links WI-017 to the [review branch publisher](../scripts/Publish-WorkItem.ps1) and [Git publication scenarios](../tests/robot/commit_policy.robot).

Robot integration/validation and required-asset coverage are traced to WI-001/REQ-012 and REQ-013 in the same implementation record. They exercise the kit; adopted applications need their own component and stakeholder scenarios.

External roots and global availability are traced to WI-002/REQ-001 through REQ-006. User registration/discovery does not start role work until requested or establish human gate approval.

The lifecycle of a generated work item is described in the [gate procedure](02-lifecycle.md). Creating the files leaves them Draft/Pending. The generator and checker do not move them through approval states.

For a product, replace this map with user-facing features and the real application driver using the [template](../templates/feature-map.md). Keep the stable feature IDs when names or locations change.
