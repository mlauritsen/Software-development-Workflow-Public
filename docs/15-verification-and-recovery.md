# Working with a 0.5 toolkit

## Baselines and requirements

Start with [the demo](../scripts/Start-WorkflowDemo.ps1) or [external setup](12-global-workflow.md). New runs use state version 2 and handoff template version 1. Tier A permits the legacy untraced path for manual use. Hands-off delivery must specify `-RequireTraceability`. Tiers B and C draft first and always require traceability.

Provide one UTF-8 Markdown table with the first three columns shown below. The parser also accepts headerless rows beginning with REQ-. Escape a literal pipe with `\|`. Each requirement has one ID, one source and a measurable acceptance limit. A trace may link several tests. Place each optional relationship in its own trailing cell.

| ID | Source | Acceptance | Relation |
| --- | --- | --- | --- |
| REQ-001 | Interview, export case | Export starts with a header | supersedes=WI-001/REQ-001 |
| REQ-002 | Export format decision | Encode header as UTF-8 | derived-from=REQ-001 |

A derived parent must exist in this run and cycles fail. A supersession records the previous ID for review across work items. The coordinator does not attest to the contents of the old project. Reviewers check the link and rationale. The captured requirements are immutable. If their live bytes change, restore exactly those inputs or start a fresh reviewed work item. Preserve the previous item. Within the same baseline, use `Reopen` to rework interpretations and record the reason.

## Candidate verification

Run from the toolkit with an application directory and existing work item.

```powershell
$cli = './scripts/Invoke-AIWorkflow.ps1'
$context = @{ ProjectRoot = $project; Id = $id }
& $cli @context -Action Resume
& $cli @context -Action Candidate
& $cli @context -Action ValidateEvidence
& $cli @context -Action Trace
```

Save submissions and reports inside `records/WI-.../ai-workflow/stages/STAGE/`. Finish product edits, build outputs and source commits before final verification. Use `Candidate` immediately before checks and preserve its `id` in `candidateId` on the implementation handoff. A new brief also supplies this ID. Keep it unchanged for later stages. Report `toolVersions` as an array of actual tool/version strings for implementation and test execution. Each final `checks` entry must reference an included artifact. The implementation handoff archives the manifest. Later handoffs retain the same identity and their check results. A Git project needs a first commit. The revision is the latest commit touching non-record paths. Non-Git projects report null and use the tree digest. Hashes include uncommitted files. Review cleanliness separately before delivery.

Each file contributes its relative name and byte hash. Classification of dependency, configuration and build files is descriptive. Unrecognized files still affect the hash. Reserve root `records`, `software-workflow.json`, Git metadata, `.workflow-evidence`, `.workflow-check-temp`, `.venv`, `.venv-robot`, `__pycache__` and local `.env` files for non-product data. Keep real inputs outside those exclusions. Avoid linked files. Keep secrets outside the project. A large workspace is scanned in full, so use a dedicated project root. Pin line endings in application repositories. Use `**/ai-workflow/inputs/** -text` and `**/ai-workflow/history/** -text` in application Git attributes to preserve snapshots.

Changes after implementation automatically reopen it and all successors on the next operational command. A stale submission or evidence-validation call fails. Other operations show the refreshed state. Reopening increments revisions even if the inputs are otherwise identical. Review the reason in the next brief. The `Trace` JSON contains the complete evidence chain, superseded attempts and a `matrix` with per-stage coverage, implementation status and executed test links. Render the `matrixMarkdown` field directly as a Markdown table. Use separate evidence files to distinguish individual tests, or a common report covering several requirements. Reviewers still verify content, scope and provenance.

## Tier obligations

Every tier uses all fifteen stages. The brief supplies guidance and additional required files under the assigned stage. Include each required file in `artifactPaths` and record unavailable evidence as blocked.

| Tier | Safety analysis | Test execution | Quality review |
| --- | --- | --- | --- |
| A | Concise screening | Automated verification | Review evidence and recovery |
| B | Detailed assessment | restore-test.md | independent-review.md |
| C | domain-hazards.md | recovery-demonstration.md | qualified-review.md |

Collect actual qualified human review where required. The file check cannot establish competence or grant acceptance. No command grants a human release decision.

## Recovery

`Diagnose` and `MigrationPlan` inspect state and package compatibility without modifying records. `Resume` returns a current ready brief or status when nothing is ready. `ValidateEvidence` checks captured bytes, state consistency and current candidate binding. Incomplete runs return exit 1 with `integrityValid`, `complete` and `incompleteStages`. Complete runs await human review. Use `Status` to check progress.

Recover missing bytes from controlled backups. An interrupted initial setup requires inspection of any partial files. Preserve old data and start separately when recovery is uncertain. For migration, retain the matching original toolkit and project branch, compare the diagnostics and review changed controls. Start a separate project baseline with the target package and new work item, preserving references to the predecessor. Repeat verification. Roll back by returning to the original branch and toolkit. No hash rewriting or automatic migration is supported.

## Local and CI quality

Run the [README commands](../README.md). The dependency-free regression runner still runs separately. The [installer](../scripts/Install-QualityTools.ps1) checks SHA-256 before extracting PSScriptAnalyzer 1.24.0 and Pester 5.7.1. Use a trusted private tool directory. The [quality runner](../scripts/Invoke-Quality.ps1) scans every ps1, psm1 and psd1 under scripts and tests. All diagnostics in [the rule set](../scripts/Analysis.psd1), missing tools, configuration errors, skipped or failed unit cases and [formatting drift](../scripts/Formatting.psd1) fail their own gates. The formatter standardizes separators, operators, parenthesis and brace spacing and trailing whitespace. Only `-Check Format -Fix` rewrites files. Review its diff and rerun all gates. Reports go to fresh folders under .workflow-evidence by default. CI keeps separate reports for 30 days. Hosted branch protection is configured independently.
