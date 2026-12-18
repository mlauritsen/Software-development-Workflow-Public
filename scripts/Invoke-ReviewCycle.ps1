[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Status', 'Draft', 'Ready', 'Merge')][string]$Action = 'Status',
    [string]$BodyFile,
    [ValidatePattern('^[a-f0-9]{40}$')][string]$AuthorizedRevision,
    [string[]]$RequiredChecks = @('security')
)
$ErrorActionPreference = 'Stop'
$verify = Join-Path $PSScriptRoot 'New-WorkflowReview.ps1'
if ($Action -eq 'Draft') {
    & $verify -RequiredChecks $RequiredChecks -CreateDraft -BodyFile $BodyFile
    return
}
$branch = & git branch --show-current
$sha = & git rev-parse HEAD
if (!$branch -or $branch -in 'main', 'master' -or $sha -cnotmatch '^[a-f0-9]{40}$') { throw 'Use a review branch.' }
$data = & gh pr view --json number, url, baseRefName, headRefName, headRefOid, isCrossRepository, state, isDraft, reviewDecision, author, reviews, latestReviews, mergeStateStatus, statusCheckRollup
if ($LASTEXITCODE) { throw 'Cannot inspect pull request.' }
$pr = ($data -join "`n") | ConvertFrom-Json
if ($pr.headRefName -cne $branch -or $pr.headRefOid -cne $sha -or $pr.isCrossRepository -or $pr.state -cne 'OPEN' -or $pr.baseRefName -cne 'main') { throw 'Expected an open same-repository review targeting main for this revision.' }
$checks = @($pr.statusCheckRollup)
$failed = @($checks | Where-Object { $_.conclusion -cne 'SUCCESS' -and $_.state -cne 'SUCCESS' })
$changes = @($pr.latestReviews | Where-Object state -EQ 'CHANGES_REQUESTED')
$repository = & gh repo view --json nameWithOwner
if ($LASTEXITCODE) { throw 'Cannot identify review repository.' }
$name = (($repository -join "`n") | ConvertFrom-Json).nameWithOwner
if (!$name) { throw 'Missing repository name.' }
if ($name -ieq 'mlauritsen/Software-development-Workflow-Public') {
    $plan = & (Join-Path $PSScriptRoot 'Set-WorkflowBranchProtection.ps1') -Repository $name -Action Plan -AdditionalChecks $RequiredChecks | ConvertFrom-Json
    $RequiredChecks = @(($plan.rules | Where-Object type -EQ 'required_status_checks').parameters.required_status_checks.context)
}
$missing = @($RequiredChecks | Where-Object { $checks.name -cnotcontains $_ -and $checks.context -cnotcontains $_ })
$current = @($pr.reviews | Where-Object { $_.id -and $_.state -ceq 'APPROVED' -and $_.commit.oid -ceq $sha })
$approval = @($pr.latestReviews | Where-Object {
    $_.state -ceq 'APPROVED' -and $_.author.login -and $_.author.login -ine $pr.author.login -and $current.id -ccontains $_.id
})
$protected = $false
try {
    $null = & $verify -RequiredChecks $RequiredChecks
    $protected = $true
} catch {
    Write-Warning 'Cannot verify branch protection. Check repository rules, plan and access.'
}
$ready = $protected -and $approval.Count -gt 0 -and !$missing.Count -and !$pr.isDraft -and $pr.reviewDecision -ceq 'APPROVED' -and !$changes.Count -and
    $pr.mergeStateStatus -ceq 'CLEAN' -and $checks.Count -gt 0 -and !$failed.Count
[ordered]@{
    url = $pr.url; revision = $sha; canRequestMerge = $ready; decision = $pr.reviewDecision
    protectionVerified = $protected; currentApproval = [bool]$approval.Count; missingChecks = $missing
    pendingOrFailed = @($failed | ForEach-Object { if ($_.name) { $_.name } else { $_.context } })
    feedback = @($pr.latestReviews | Select-Object state, url, submittedAt)
    owner = if ($changes.Count) { 'software-engineer' } elseif (!$protected -or $missing.Count -or $failed.Count) { 'devsecops-engineer' } else { 'reviewer' }
} | ConvertTo-Json -Depth 5
if ($Action -eq 'Status') { return }
if ($Action -eq 'Merge' -and (!$ready -or $AuthorizedRevision -cne $sha)) { throw 'No matching authorization or incomplete review.' }
if ($Action -eq 'Ready' -and !$pr.isDraft) { return }
if (!$protected) { throw 'Protection unavailable.' }
if (!$PSCmdlet.ShouldProcess($pr.url, $Action)) { return }
if ($Action -eq 'Ready') { & gh pr ready $pr.number }
else { & gh pr merge $pr.number --merge --match-head-commit $sha }
if ($LASTEXITCODE) { throw "GitHub declined $Action." }
