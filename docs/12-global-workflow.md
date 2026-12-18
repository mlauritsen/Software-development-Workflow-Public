# Keep the workflow outside every application workspace

Maintain this toolkit in its own folder. Install its coordinator skill once for your user, then open application folders normally in VS Code with Codex. The toolkit is not added to the application's workspace and its implementation is not copied into the application. Project-specific records, tests, tool configuration, and evidence remain with that application.

## User-level installation

From the toolkit folder, preview and perform registration:

```powershell
powershell -NoProfile -File scripts/Install-WorkflowSkill.ps1 -WhatIf
powershell -NoProfile -File scripts/Install-WorkflowSkill.ps1
```

Use the process-scoped execution-policy option from the [README](../README.md) where required. The installer registers the [coordinator skill](../skills/software-development-workflow/SKILL.md) under the user's `.agents/skills/software-development-workflow/`, with UI metadata and a generated `workflow-location.json` containing the actual external toolkit path. It adds a small scoped startup rule to the active Codex home instruction file, preserving unrelated content. It respects a nonempty global override file and a configured `CODEX_HOME`; explicit `-UserHome` uses that synthetic/user profile by default. `-CodexHome` can select a non-default Codex profile explicitly.

Existing managed files and instructions are backed up before changes. An unrelated skill occupying the same directory, malformed managed markers, or unknown ownership blocks installation. Repeating the same install does not duplicate the instruction block. The installer does not change VS Code application settings, sandbox permissions, model credentials, or unrelated user configuration. Global-file writes still require the host's normal filesystem permission.

[Codex skill discovery](https://learn.chatgpt.com/docs/build-skills) supports user-level skills across repositories; [global instructions](https://learn.chatgpt.com/docs/agent-configuration/agents-md) supply the scoped startup default. If discovery is stale, reload VS Code or start a fresh Codex session. The installation files can be verified on disk; testing the host's next-session skill catalog is a separate check.

## Start from a new VS Code workspace

Open the application's folder and say:

```text
Use $software-development-workflow to start a new software project in this workspace.
```

The scoped global rule also selects the skill for an ordinary new-software-project request. Merely opening a folder does not launch agents, create records, or consume a model budget. Existing project instructions and explicit user scope continue to apply. For other AI extensions in VS Code, add that extension's own discovery adapter; this registration targets Codex.

The coordinator identifies the application folder, checks existing instructions/files, obtains the intended-use context needed for a risk tier, and runs the external project starter. It does not silently initialize over an existing project, invent requirements/approvals, or immediately begin coding before system definition.

The equivalent command is run from any folder with the actual external script path:

```powershell
& 'FULL_TOOLKIT_PATH/scripts/Initialize-SoftwareProject.ps1' -ProjectRoot 'FULL_PROJECT_PATH' -Name 'My software project' -RiskTier A
```

Replace the two illustrative paths with actual paths and select the assessed tier. The application folder must exist. Use `-DraftOnly` for stakeholder intake. All tiers start in draft mode. Complete the requirements table before explicit initialization. Startup creates the following files.

- [Project pipeline](17-devsecops.md) files under `.devsecops/` and, for GitHub, `.github/workflows/devsecops.yml`. Draft startup includes these files. Use `-PipelineProvider Portable` for another provider.
- `software-workflow.json`: local toolkit location hint, package version, and content fingerprint.
- `records/project-charter.md`: a fresh project charter template with the project name; decisions and owners remain Draft/TODO.
- `records/WI-001/`: the five project records. After intake run `Invoke-AIWorkflow.ps1 -ProjectRoot $project -Action Initialize -Id WI-001 -RiskTier A` using the assessed tier. All runs enforce traceability.

No shared role definitions, workflow scripts, documentation tree, Python environment, historical kit records, or skill installation is copied into the application. Application code, integration scenarios, library choices, lint/format rules, and the application build, test and hosting configuration remain project work planned through the roles. Existing project setup targets are never overwritten; after an I/O/setup failure, inspect any newly written records before deciding recovery rather than deleting project data automatically.

## Shared assets and project state

The [generator](../scripts/New-WorkItem.ps1) and [role coordinator](../scripts/Invoke-AIWorkflow.ps1) accept separate roots:

```powershell
& 'FULL_TOOLKIT_PATH/scripts/Invoke-AIWorkflow.ps1' -WorkflowRoot 'FULL_TOOLKIT_PATH' -ProjectRoot 'FULL_PROJECT_PATH' -Action Brief -Id WI-001 -Stage system-definition
& 'FULL_TOOLKIT_PATH/scripts/New-WorkItem.ps1' -WorkflowRoot 'FULL_TOOLKIT_PATH' -ProjectRoot 'FULL_PROJECT_PATH' -Id WI-002 -Title 'Next useful outcome'
```

`WorkflowRoot` supplies roles, templates, package identity, and scripts. `ProjectRoot` supplies the project's charter, work-item records, captured inputs, role state, and outputs. Briefs report both roots and point to the project's captured context. Legacy `-RepositoryRoot` still selects one root for both, and cannot be mixed with explicit roots. The same-root CLI syntax is preserved. Older state versions require their original package. See [migration](15-verification-and-recovery.md).

All eight role responsibilities, TDD, analyzer/formatter requirements, Robot integration/validation, separate contexts, and human gate authority remain governed by the [role workflow](10-role-workflow.md). The coordinator prepares and validates tasks; the selected host supplies actual model/context execution and access controls. Installation does not itself execute or approve eight role assessments.

## Versioning and upgrades

The coordinator now reads stage-specific [pstack skills](13-pstack-integration.md) from a pinned snapshot in the external toolkit. Application startup still copies no shared skill library. Refresh the installed coordinator with the same installer after updating the toolkit; existing project/run pins still require an explicit migration, not an automatic hash rewrite.

[workflow-package.json](../workflow-package.json) identifies the local toolkit package; its version is not a claim that a public release exists. The package fingerprint covers the manifest, foundational instructions, Robot dependency, and maintained scripts/roles/templates/docs/skills. It excludes project records, virtual environments, and run evidence. The [common helper](../scripts/Workflow.Common.ps1) verifies each project's pin before writes; external role runs also capture their package identity.

Editing shared implementation/policy can make an existing project's pin incompatible even if the displayed version was not changed. That must fail visibly, not silently change its engineering process. Keep the matching immutable toolkit copy or review a deliberate migration of project/run baselines. Do not update fingerprints merely to silence an error. The location hint can differ on another machine when the same package bytes/version are supplied explicitly; it is not a globally portable drive-letter guarantee. Byte-level fingerprints also require consistent package contents/line endings.

For team or CI distribution, publish a reviewed immutable package/version and install that matching package on the target host; CI cannot access a developer's local files or user profile. A plugin can distribute the same coordinator later. Those distribution/hosting steps are separate from this local user registration.

## Verification and recovery

The [Robot integration suite](../tests/robot/workflow_acceptance.robot) exercises separate roots, project-only startup, stale-package rejection, temporary-profile registration, preservation/idempotency, and unrelated-skill refusal in isolated fixtures. The [PowerShell verifier](../scripts/Invoke-Verification.ps1) keeps the legacy checks and evidence path. No new application workspace is populated during these tests outside the fixture directory.

To stop automatic selection, remove only the clearly delimited `software-development-workflow` block from the active global instructions. To uninstall this skill, remove only its managed skill directory after checking the location marker; keep project records and the external toolkit. Existing backups preserve pre-install user content. These are reversible user-level operations, not a reason to remove application evidence or reset role state.

## Versioned runtime candidates

Run `python -B scripts/package_workflow.py build dist` in a full checkout. The ZIP and SHA-256 sidecar describe committed HEAD. The runtime excludes project records and repository tests. Keep a checkout for toolkit development and self-tests.

Obtain the expected digest independently from a trusted build. The accompanying checksum alone cannot authenticate a download. From a trusted checkout run `python -B scripts/package_workflow.py install ARCHIVE.zip NEW_DIRECTORY TRUSTED_SHA256` under an existing parent, then `pwsh -File NEW_DIRECTORY/scripts/Invoke-AIWorkflow.ps1 -Action Validate`. Keep the prior directory for rollback. Installation does not update project pins or authorize release.

### Upgrade an existing project

Use PowerShell 7 and Python 3.9 or newer. Only proceed with an independently trusted SHA-256 digest. Unlike extraction, even a preview executes code from the verified archive. Use a private installation parent outside the project and retain the old kit.

```text
python -B scripts/package_workflow.py upgrade ARCHIVE.zip NEW_DIRECTORY TRUSTED_SHA256 PROJECT
python -B scripts/package_workflow.py upgrade ARCHIVE.zip NEW_DIRECTORY TRUSTED_SHA256 PROJECT --expected-pin PIN_HASH --target-fingerprint TARGET_FINGERPRINT
```

Review the first command's destination, `pinHash`, `target.fingerprint` and unfinished work before the second command. Stop workers during the upgrade. The second command repeats the checks, installs alongside the previous kit and updates the project pin. Keep its backup ID and resulting pin hash for `Update-WorkflowProject.ps1 -Action Rollback`. If final migration fails, inspect the project pin and the new directory before retrying. Existing installations are never overwritten.

## Adopt an existing repository

Start in a disposable clone of a reviewed revision. Run the application's own tests first. Check existing CI, hooks and records paths before initializing. Use `-GitPolicy None -PipelineProvider Portable` for a manual integration. Preserve the current checks and review every new file before staging. Keep machine-specific pins and private evidence out of shared history. If the application already has a workflow pin, use the upgrade procedure instead.

The initializer refuses a file or directory link at `records` and conflicting record destinations before generating CI. If it reports `review custom gate` under automatic policy selection, inspect the existing gate, its dependencies and its behavior in a clean staged checkout before enabling it. Restore the original checkout by discarding the disposable clone.

For the Certifi rehearsal, use Git, PowerShell 7 and a trusted Python installation with pip's bundled `certifi/tests/test_certify.py`. Run `python -B tests/adopt_certifi.py`. No installation or network access is required. The script fails if the upstream tests are unavailable. CI runs the separate dependency-free adoption regressions.
