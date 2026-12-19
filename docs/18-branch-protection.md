# Protection for main

## CI resource policy

Validate commit ownership before allocating the Windows and Linux matrices. Failed ownership checks block the merge. Security runs independently. Retain the full matrix for all paths, including documentation that participates in toolkit packaging and fingerprinting. Push results cannot substitute for the PR merge tree or the actual merge commit. Reuse pip downloads only, never a passing verdict.

New runs supersede older checks on the same review ref. Keep main, manual runs and retries isolated. Keep transient verification reports for 14 days, the checkpoint for one day and the candidate package under the repository retention policy. Preserve any evidence needed for longer-term audits separately.

## Local guard

Run `./scripts/Install-CommitPolicy.ps1` from this toolkit checkout to install the managed commit and pre-push hooks. Other projects can explicitly select `-ProtectMain` with their project root and check script. A pre-existing custom hook requires manual integration. The guard rejects an entire push when any destination is `refs/heads/main`, including deletion. Use a review branch instead.

This guard only covers participating clones. Web merges, other clients and clones without active hooks require server enforcement.

## GitHub ruleset

The kit requires all 13 GitHub Actions contexts, including security and each workflow matrix combination, against an up-to-date branch. It requires a pull request, at least one approval, stale approval dismissal and resolved discussions. Only the public toolkit repository allows the latest pusher to review a PR authored by a different account, including a bot. All other repositories additionally require approval from someone other than the latest pusher. It blocks force pushes and deletion and grants no bypass.

Use an independently reviewed checkout. Before activation, verify the repository plan supports branch rulesets, an independent reviewer is available, and all expected check names are being reported. Missing checks block merging. See [GitHub repository rules](https://docs.github.com/en/rest/repos/rules). Authenticate GitHub CLI for github.com with repository administration write access to apply and to inspect bypass settings. No admin credential belongs in CI.

```powershell
$repo = 'mlauritsen/Software-development-Workflow-Public'
./scripts/Set-WorkflowBranchProtection.ps1 -Repository $repo -Action Plan
./scripts/Set-WorkflowBranchProtection.ps1 -Repository $repo -Action Apply -WhatIf
./scripts/Set-WorkflowBranchProtection.ps1 -Repository $repo -Action Apply
./scripts/Set-WorkflowBranchProtection.ps1 -Repository $repo -Action Verify
```

Plan runs offline. Verify is the default and fails on absent or unverifiable controls. Apply creates the named ruleset only when missing, then reads it back. Existing rulesets and classic protections remain intact. A conflicting named ruleset requires administrator reconciliation. When adding jobs, update the required context list and review the existing GitHub ruleset together.

Retain the ruleset ID and the result from Verify. Confirm a test pull request stays blocked without review or with a failing check. Confirm fresh approval and passing checks allow merging. If a rule needs correction, have the administrator edit the named ruleset under repository settings, preserve other rules and record the decision. Never change visibility as a workaround.

## Current limit

GitHub rejected both ruleset and classic protection requests for this private repository with HTTP 403 under the current plan. Server enforcement remains pending. Local tests simulate GitHub API responses and use disposable Git repositories for push checks.

## Read-only audit

Run `pwsh -File scripts/Install-CommitPolicy.ps1 -VerifyOnly -ProtectMain` in the toolkit. Include `-WithPublishHook` if configured. For another clone supply its project root and check script. Resolve missing, modified, redirected or inactive hooks before pushing. Inspect custom hooks manually before reinstalling.

Run the hosted Verify command above separately. Local verification checks the current configuration only. It cannot prove past pushes used hooks, detect every one-off skip or establish that anyone approved a merge. Treat unavailable hosted controls as unverified.
