# One work item per commit

Start with a single change, its tests, documentation, evidence index and `records/WI-016/work-item.md`. Stage only related files. Substitute your own ID. The [helper](../scripts/Commit-WorkItem.ps1) installs the local hook if needed, generates the subject, runs Git on your index and reports the resulting SHA. It leaves staging to you and preserves Git history. Publication is off until enabled for the review branch.

```powershell
git diff --cached --stat
./scripts/Commit-WorkItem.ps1 -Type feat -Id WI-016 -Summary 'Enforce one work item per commit'
```

Use `-WhatIf` for a preview. To enable plain Git commits in a fresh clone run `./scripts/Install-CommitPolicy.ps1`. Install the [quality tools](../scripts/Install-QualityTools.ps1) and [Robot environment](11-robot-testing.md) first. Git runs the [staged gate](../scripts/Invoke-CommitGate.ps1) via pwsh or Windows PowerShell. Keep the toolkit path available. The installer preserves existing hooks and custom hook directories. If a repository already has a commit-msg hook, call the staged gate from that hook, passing the message file, project-relative check script and propagating failure. When uninstalling, disable automatic publication first. Remove only managed hooks after inspecting their contents. Preserve unrelated hook logic.

## Automatic publication

Use the [publisher](../scripts/Publish-WorkItem.ps1) once in a trusted clone after reviewing the destination and any automation triggered by pushes. Start on an existing review branch synchronized with a same-name upstream. One branch per worktree can be enabled. The remote must have one matching fetch and push URL and advertise its default branch. The default branch, main and master are excluded. External applications pass the same `-ProjectRoot` and `-CheckScript` used by their installed gate.

```powershell
./scripts/Publish-WorkItem.ps1 -Action Enable
```

Each successful ordinary commit on that branch now triggers a post-commit hook, whether made by Git or the commit helper. Review what you stage before committing. The hook checks the work-item ID, parent, tree and gate result, confirms the configured destination, pushes the exact SHA and verifies the remote tip. Other branches stay local. The hook never creates a new remote branch, sends tags, merges, force-pushes or deploys. Repository hosting may run its own automation on push.

For HTTPS GitHub remotes the hook starts [a monitor](../scripts/Invoke-PublishedCI.ps1) for the pushed SHA. It reads GitHub with the configured local Git credential helper or GH_TOKEN. Check the [dashboard](../scripts/workflow_status.py) for the hosted outcome. Push success does not indicate CI success. If the checkout advances before reconciliation, the monitor preserves the result and skips stale remediation edits. Review generated records individually before committing.

If a push fails, the local commit survives. Git may still return success for the commit. The helper returns failure when publication is unconfirmed. Keep the gate report in `.workflow-evidence`, resolve the network or permission issue and retry before making another commit.

```powershell
./scripts/Publish-WorkItem.ps1 -Action Retry
```

Retry verifies the same commit and is safe if it already reached the remote. A different parent, changed destination, missing gate or multiple outstanding commits requires manual review and synchronization. Inspect the diff and history before resolving divergence. Re-enable only on a synchronized branch. Local settings and the latest verification reference live in the worktree Git directory. Disabling clears the setting and leaves the commit checks active. To uninstall the dormant publication hook, remove only the managed `post-commit` file after checking other worktrees.

```powershell
./scripts/Publish-WorkItem.ps1 -Action Disable
```

## External applications

From the application Git root, use the matching shared toolkit. Pick a reviewed PowerShell verification script tracked in the application that runs all required checks, returns a nonzero exit for missing tools, failures and incomplete execution, and uses the supplied report directory. Use forward slashes with letters, digits, underscores and hyphens in path components. The installer refuses unknown pins. Do not overwrite shared project settings or auto-install hooks on folder open.

```powershell
& "$kit/scripts/Install-CommitPolicy.ps1" -ProjectRoot $project -CheckScript scripts/Verify.ps1
& "$kit/scripts/Commit-WorkItem.ps1" -ProjectRoot $project -CheckScript scripts/Verify.ps1 -Id WI-001 -Type fix -Summary 'Reject invalid inputs'
```

The gate runs reviewed project code from a temporary export of the index without .git or unstaged edits. Keep generated files in the disposable export or the report directory. The environment supplies WORKFLOW_PROJECT_ROOT for local tools, WORKFLOW_REPORT_DIRECTORY under .workflow-evidence and WORKFLOW_STAGED_TREE for the Git tree ID. Ignore .workflow-evidence in your repository. The toolkit gate runs static analysis, formatting, unit, portability, structural, regression and Robot checks. Platform matrices and hosted controls still run separately.

See [protection for main](18-branch-protection.md) for the local push guard and GitHub ruleset.

## Ownership and exceptions

Use `type(WI-016): description`. The type starts with a lowercase letter. An optional breaking-change exclamation mark can follow the closing parenthesis. Keep the uppercase ID throughout the subject and body. A large item can use multiple focused commits with the same ID, including later evidence-only commits. Each referenced item must have a nonempty regular work-item record in that commit. Changing, deleting or renaming a record in another work-item directory counts toward ownership. A message alone cannot establish semantic scope. QA reviews the actual diff, tests, linked evidence and any exceptions.

First split unrelated changes. For genuinely inseparable changes only, include a new or changed `records/WI-016/commit-exception.json` under the primary ID. Required fields are `subject` matching the exact first line, `ids` listing every affected ID, `owner`, `reviewer`, `rationale` and `expires` as a quoted UTC date in YYYY-MM-DD format. Expiry is evaluated for the proposed or recorded commit date. The reviewer must verify real authorization and the documented justification. The file supplies no approval by itself. The exception never skips tests.

## CI and traceability

The [range validator](../scripts/Test-WorkItemCommit.ps1) defaults to the latest non-merge commit. For an application CI job, check out complete history and supply `-ProjectRoot $project -Base $before -Head $head` with full SHAs. On a new branch, use an all-zero base and an optional explicit pre-adoption `-LegacyTip`. In this repository the [CI job](../.github/workflows/workflow-checks.yml) checks every new non-merge commit in push and PR ranges. The public history is checked from its first commit. Git merges retain their constituent commits. Squash and rebase subjects must follow the policy. Make this job and all verification jobs required in repository hosting settings. A local hook can be bypassed.

For a traced Git-backed run, commit the product and its work-item record before submitting a ready implementation. The coordinator checks ownership of the source revision and rejects uncommitted product edits. `Trace` includes the full audited source SHA in every matrix row. Reopening implementation removes the active SHA until reverified. Configuration Management verifies that SHA and links any later records-only commit separately. Non-Git projects retain content hashes with a null Git revision.
