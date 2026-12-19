# Public issue workflow

Search [existing issues](https://github.com/mlauritsen/Software-development-Workflow-Public/issues) first. Include an observable outcome and a test. Keep credentials, identifying logs and sensitive vulnerability details out of public reports.

Maintainers remove `needs triage`, assign priority (P1 first), role and risk where known, and add `work item` when accepted. Prefix the title with a free WI number after checking open and closed issues and records. Issue numbers and WI numbers are independent.

Use branches like `feat/WI-125-export` or `fix/WI-126-import`. Run `./scripts/New-WorkItem.ps1 -Id WI-125 -Title 'Export results'` with the allocated ID. Link the issue in the record. Commit each item separately.

## Link a change to an issue

End the commit summary with `[refs #42]` for partial work or `[done #42]` to close issue 42 when the PR merges into main. For example, use `feat(WI-125): Export results [done #42]`. The bot reads all non-merge commits introduced by the branch in reverse Git log order. The last explicit marker per issue wins. Unmarked commits do not change links. Use one issue per commit. Avoid GitHub closing keywords in the commit itself.

For owner pushes on feat/ and fix/ branches, the bot refreshes the PR description after successful checks. Keep human notes in comments. For manual PRs, add the issue links yourself.

Review the PR links before approving. Reopen any incorrectly closed issue and document the correction. Merge approval never grants release authority. Adopting projects can still use local records offline.

## Recover missed closures

The owner review signal has no write permissions and reads no source. It wakes the main-branch reconciler. A six-hour schedule covers late merges and missed events. Run **Reconcile bot merges** on main to check immediately. It examines the last seven days of two-parent bot PR merges carrying this policy. The second parent must match the reviewed head.

For a missed closure, check the work item label, title prefix, commit marker and PR description. Reopened issues and histories with 100 or more events require manual triage. Reopen any incorrectly closed issue. No automatic closure grants release approval.

## Recover missed CI

A separate job with Actions write access checks for both push runs on each verified merge. It dispatches only missing workflows on main. Each dispatch is named **Verify merge** followed by the tested commit. A delayed run can use a newer main workflow definition. Use its title and evidence for the tested revision. Only the bot on main can select a historical checkout. Leave the reserved input blank for normal manual runs.

Recovery preserves failures and cancellations. Inspect the logs and rerun the affected jobs on GitHub. If a merge was missed, use **Reconcile bot merges** within seven days. Reconciliation requires no project token or personal secret.

## Delivery board

The [delivery board](https://github.com/users/mlauritsen/projects/1) tracks Todo, In Progress and Done. Project access is separate from public repository access. Issue forms request automatic addition for reporters with project write access. For outside reports, triage the issue and add it using the Projects sidebar. To automate outside intake, enable the project's Auto-add to project workflow for this repository with filter <code>is:issue is:open</code>.

Move accepted work to In Progress when starting. Check the linked PR and let issue closure update the board. Moving an issue manually to Done may close it. Reopen prematurely closed work and restore its correct status.
