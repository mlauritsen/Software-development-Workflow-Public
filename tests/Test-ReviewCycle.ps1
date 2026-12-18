$ErrorActionPreference = 'Stop'
$cycle = Join-Path $PSScriptRoot '../scripts/Invoke-ReviewCycle.ps1'
$fixture = @{ sha = 'a' * 40; writes = 0; approval = 'CHANGES_REQUESTED'; result = 'SUCCESS' }
$fixture.approved = $fixture.sha
$fixture.protected = $true
function git {
    $global:LASTEXITCODE = 0
    if ($args[0] -eq 'branch') { 'review' } else { $fixture.sha }
}
function gh {
    $global:LASTEXITCODE = 0
    switch -Wildcard ($args -join ' ') {
        'pr view *' {
            @{ number = 1; url = 'fixture'; headRefName = 'review'; baseRefName = 'main'; state = 'OPEN'
                headRefOid = $fixture.sha; reviewDecision = $fixture.approval; mergeStateStatus = 'CLEAN'
                author = @{ login = 'writer' }
                latestReviews = @(@{ id = 'review'; author = @{ login = 'other' }; state = 'APPROVED' })
                reviews = @(@{ id = 'review'; commit = @{ oid = $fixture.approved }; state = 'APPROVED' })
                statusCheckRollup = @(@{ name = 'security'; conclusion = $fixture.result })
            } | ConvertTo-Json -Depth 7
        }
        'repo view *' { '{"nameWithOwner":"fixture/repo","defaultBranchRef":{"name":"main"}}' }
        'api */protection' { if (!$fixture.protected) { throw 'Access denied' }; '{"required_status_checks":{"contexts":["security"]},"required_pull_request_reviews":{"required_approving_review_count":1},"allow_force_pushes":{"enabled":false},"allow_deletions":{"enabled":false}}' }
        'pr merge *' {
            if ($args -notcontains '--match-head-commit' -or $args[-1] -ne $fixture.sha) { throw 'Unbound merge' }
            $fixture.writes++
        }
        default { throw 'Unexpected mutation' }
    }
}
function Assert-Blocked([string]$Revision) {
    try { $null = & $cycle -Action Merge -AuthorizedRevision $Revision; throw 'Unexpected merge' }
    catch { if ($_ -notlike '*No matching authorization*') { throw } }
}
Assert-Blocked $fixture.sha
$fixture.approval = 'APPROVED'
Assert-Blocked ('b' * 40)
$fixture.result = 'FAILURE'
Assert-Blocked $fixture.sha
$fixture.result = 'SUCCESS'
$fixture.approved = 'c' * 40
Assert-Blocked $fixture.sha
$fixture.approved = $fixture.sha
$status = & $cycle -RequiredChecks security, robot | ConvertFrom-Json
if ($status.canRequestMerge -or $status.missingChecks -notcontains 'robot') { throw 'Missing check accepted' }
$fixture.protected = $false
Assert-Blocked $fixture.sha
$fixture.protected = $true
$null = & $cycle -Action Merge -AuthorizedRevision $fixture.sha
if ($fixture.writes -ne 1) { throw 'Expected exactly one authorized mock merge' }
