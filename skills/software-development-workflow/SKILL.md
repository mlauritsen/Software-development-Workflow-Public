---
name: software-development-workflow
description: Start a new software project in the current VS Code/Codex workspace or coordinate its eight-role engineering workflow using a separately installed workflow toolkit. Use for project startup and explicit lifecycle/role-workflow requests, not every small edit in an unrelated repository.
---

# Software development workflow

Keep the workflow toolkit outside application workspaces. Read `workflow-location.json` beside this installed skill and use its `workflowRoot` as the shared toolkit location. The installer creates that location file. If it or the toolkit is unavailable, report the setup gap instead of guessing a path or copying a different workflow into the project.

## Start a project

For a request to build software or deliver a capability hands-off, follow the shared toolkit's `docs/14-hands-off-delivery.md` from stakeholder intake through repository delivery. Do not stop after drafting requirements or initializing the run. Do not activate full delivery for routine edits unless requested.

Identify the current application's workspace folder as `ProjectRoot`; use an explicit user-selected root for multi-root workspaces. Follow its applicable instructions. Read the shared toolkit's `docs/12-global-workflow.md` for command details and its `docs/01-operating-model.md` for risk tailoring. Do not add the toolkit as a workspace folder or copy its scripts, roles, templates, docs, environments, or historical records into the application.

Inspect existing project files. Infer the project name where clear and obtain enough intended-use context to choose an explicit risk tier; disclose assumptions and ask about material uncertainty. Do not invent stakeholder requirements or approval. If `software-workflow.json` already exists, use the existing project/run after verifying its pin instead of initializing over it.

Read `docs/15-verification-and-recovery.md` for the candidate and version contract. For a new project, invoke the shared `scripts/Initialize-SoftwareProject.ps1` with explicit `-WorkflowRoot`, `-ProjectRoot`, `-Name`, and `-RiskTier`. Read `docs/17-devsecops.md`, select the project provider and review generated files. Require independent Security review of DevSecOps checks. Preserve existing CI. Use `-DraftOnly` for hands-off delivery. Tiers B and C always start as drafts. After completing intake in draft records, explicitly Initialize with the assessed tier and `-RequireTraceability`. All tiers start as drafts and require explicit initialization after intake. Respect its overwrite and package-mismatch failures; do not edit hashes to silence them or delete existing records to retry.

Obtain `system-definition` using the shared `scripts/Invoke-AIWorkflow.ps1 -Action Brief -Id WI-001 -Stage system-definition`, again passing both roots. Read the captured project inputs and the assigned role brief. The initial task is requirements/system definition, not immediate implementation.

## Continue role work

Use the shared CLI's Status/Brief/Submit/Reopen commands and `docs/10-role-workflow.md`. Keep System, Safety, Security, DevSecOps, Software, Quality Assurance, Test, and Configuration responsibilities distinct. When full role execution/delegation is requested and permitted by the host, use distinct role contexts and actual identities. If the host cannot supply them, report the limitation; never label one context as independent eight-agent review.

Load only the current role's guidance and relevant project evidence. Developer work uses an appropriate unit framework and TDD plus the selected analyzer/formatter. Integration and executable validation use Robot Framework's Given/When/Then `.robot` suites, as described in shared `docs/11-robot-testing.md`. Project-specific tests, tool settings, requirements, evidence, and role state belong to the project.

Role briefs include a pinned `pstack` skill context. Read its `adapterInstructions` first, then only the selected skill files whose `when` conditions apply. Use the actual source paths from the brief, not assumed Cursor commands or model names. Software Engineering chooses the matching supplied implementation playbook. Record applied skills, upstream revision, adaptations, and real evidence in the stage artifact. See the shared toolkit's `docs/13-pstack-integration.md` for routing and host translation. Pstack does not authorize delegation, shipping, product fixes by reviewers, weaker TDD, or changes to Robot/role/release requirements.

For authorized Git commits follow `docs/16-work-item-commits.md`. Use the shared commit helper with the reviewed application gate and stage only related paths. Verify the SHA in Trace. Keep source and later evidence commits under the same work-item ID. Never silently skip a hook or combine unrelated changes. When automatic publication is requested, enable `scripts/Publish-WorkItem.ps1` on the authorized synchronized review branch, confirm the remote SHA and resolve failures before committing again.

Pins identify the shared package used by a project. On mismatch, restore the matching toolkit version/location or report the need for an explicit migration. Preserve history and human gate authority. Global availability does not grant deployment permission, risk acceptance, extra tools, or independent human approval.
