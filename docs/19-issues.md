# Public issue workflow

Search [existing issues](https://github.com/mlauritsen/Software-development-Workflow-Public/issues) first. Include an observable outcome and a test. Keep credentials, identifying logs and sensitive vulnerability details out of public reports.

Maintainers remove `needs triage`, assign priority (P1 first), role and risk where known, and add `work item` when accepted. Prefix the title with a free WI number after checking open and closed issues and records. Issue numbers and WI numbers are independent.

Use branches like `feat/WI-125-export` or `fix/WI-126-import`. Run `./scripts/New-WorkItem.ps1 -Id WI-125 -Title 'Export results'` with the allocated ID. Link the issue in the record. Commit each item separately.

## Link a change to an issue

End the commit summary with `[refs #42]` for partial work or `[done #42]` to close issue 42 when the PR merges into main. For example, use `feat(WI-125): Export results [done #42]`. The bot reads all non-merge commits introduced by the branch in reverse Git log order. The last explicit marker per issue wins. Unmarked commits do not change links. Use one issue per commit. Avoid GitHub closing keywords in the commit itself.

For owner pushes on feat/ and fix/ branches, the bot refreshes the PR description after successful checks. Keep human notes in comments. For manual PRs, add the issue links yourself.

Review the PR links before approving. Reopen any incorrectly closed issue and document the correction. Merge approval never grants release authority. Adopting projects can still use local records offline.

## Refresh approved branches

[Reviewed delivery queue](../.github/workflows/delivery-queue.yml) runs after successful owner review signals and reconciliation, with a half-hour recovery schedule. Run it manually on main to retry. Preview with `python scripts/delivery_queue.py` using authenticated GitHub CLI.

Only same-repository Actions bot PRs on feat/ or fix/ with native auto-merge enabled are candidates. A current approved PR takes priority. Otherwise the oldest behind PR with an owner approval for its current head can receive a merge from main. The job rechecks the queue and pins the expected head. GitHub enforces checks, reviews and merging. No queue job approves a review.

If the queue stops, inspect the selected PR for conflicts, failed checks or a stale approval. [GitHub can require workflow approval](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow) after a bot update. Verify the new head before allowing checks. If GitHub denies an update, use Update branch on the reviewed PR and inspect permissions. Disable the queue workflow to suspend automatic refresh. Existing native auto-merge settings remain independent.

## Recover missed closures

Pushes to main and merged PR closures wake reconciliation. When bot events are suppressed, successful owner review signals and PR checks also look for a matching merged bot head for up to 40 seconds. The read-only signal job cannot close issues. Both write jobs fetch trusted main again and validate merge parents independently. A six-hour schedule covers late merges and missed events. Run **Reconcile bot merges** on main to check immediately. It examines the last seven days of two-parent bot PR merges carrying this policy. The second parent must match the reviewed head.

For a missed closure, check the work item label, title prefix, commit marker and PR description. Reopened issues and histories with 100 or more events require manual triage. Reopen any incorrectly closed issue. No automatic closure grants release approval.

## Recover missed CI

A separate job with Actions write access checks for both push runs on each verified merge. It dispatches only missing workflows on main. Each dispatch is named **Verify merge** followed by the tested commit. A delayed run can use a newer main workflow definition. Use its title and evidence for the tested revision. Only the bot on main can select a historical checkout. Leave the reserved input blank for normal manual runs.

Recovery preserves failures and cancellations. Inspect the logs and rerun the affected jobs on GitHub. If a merge was missed, use **Reconcile bot merges** within seven days. Reconciliation requires no project token or personal secret.

Reconciliation reports open completion markers with conflicting metadata, reopened or truncated histories and unconfirmed closures in the Actions summary. Inspect warnings before changing any issue. Explicit reopenings remain under human control.

## Daily workflow health

Open [Daily workflow health](https://github.com/mlauritsen/Software-development-Workflow-Public/actions/workflows/daily-health.yml) and read the run summary. Scheduled daily at 06:23 UTC, it also supports manual runs on main and local preview with `python scripts/daily_health.py` and authenticated GitHub CLI.

Review blocked items by priority, failed and pending check results across open main PRs, and merged bot completion links pointing to missing, mismatched or open issues. Inspect reopenings before acting. Counts include optional checks. Unavailable sections fail the run while preserving partial results. The report never changes issues or reads the private delivery board.

## Delivery board

Run `python scripts/delivery_status.py` locally with GitHub CLI read access to the owner's project. Exit 1 reports missing items, missing statuses and inconsistencies between public issue state and board columns. An incomplete project listing or access error stops the audit. After a merge, check reconciliation warnings first and allow the board automation to catch up before correcting status. Keep project credentials and board reports out of public Actions.

The [delivery board](https://github.com/users/mlauritsen/projects/1) tracks Todo, In Progress and Done. Project access is separate from public repository access. Issue forms request automatic addition for reporters with project write access. For outside reports, triage the issue and add it using the Projects sidebar. To automate outside intake, enable the project's Auto-add to project workflow for this repository with filter <code>is:issue is:open</code>.

Move accepted work to In Progress when starting. Check the linked PR and let issue closure update the board. Moving an issue manually to Done may close it. Reopen prematurely closed work and restore its correct status.

## Triage failed checks

[Failure triage](../.github/workflows/failure-triage.yml) watches completed failures in Workflow kit checks, DevSecOps and Verdict pilot. It handles same-repository pushes, PRs, dispatches and schedules after the workflow lands on main. It ignores fork runs, cancellations, setup-only test failures and unrelated jobs. It never changes the result of the source run.

The [classifier](../scripts/failure_triage.py) creates one open bot issue per recognized test suite or scan family. Multiple platforms share the first report. Review all affected jobs and split independent causes into separate work items during triage. Test issues link to the first failing attempt. Security jobs produce a generic review task even when the scanner itself fails. Investigate privately using the Actions history. Never put security diagnostics in the issue. The reporter reads job metadata only and does not collect individual alerts or nonblocking scanner output.

Use the [triage queue](https://github.com/mlauritsen/Software-development-Workflow-Public/issues?q=is%3Aissue+is%3Aopen+label%3A%22needs+triage%22). Preserve the hidden first line when editing the description. Assign a WI identifier and priority after assessment. Close only after verification. Later failures can open a new report. Duplicate events predating closure are ignored.

If issue creation fails, check repository Issues, labels and workflow permissions. Rerun the failed triage job. A full concurrency queue or more than 10,000 matching history entries requires manual reconciliation. To stop automatic filing, disable Triage failed checks. CI and merge requirements continue independently.
