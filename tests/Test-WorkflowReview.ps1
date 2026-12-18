$ErrorActionPreference = 'Stop'
$review = Join-Path $PSScriptRoot '../scripts/New-WorkflowReview.ps1'
$fixture = @{ count = 0; existing = $false; reviews = 1 }
function git {
    $global:LASTEXITCODE = 0
    switch ($args[0]) {
        branch { 'review' }
        'rev-parse' { 'd' * 40 }
        log { 'test' }
        default { throw 'unexpected git command' }
    }
}
function gh {
    $global:LASTEXITCODE = 0
    switch -Wildcard ($args -join ' ') {
        'repo view *' { '{"nameWithOwner":"fixture/repo","defaultBranchRef":{"name":"main"}}' }
        'api repos/fixture/repo/branches/main/protection' {
            @{
                required_status_checks = @{ contexts = @('security') }
                required_pull_request_reviews = @{ required_approving_review_count = $fixture.reviews }
                allow_force_pushes = @{ enabled = $false }
                allow_deletions = @{ enabled = $false }
            } | ConvertTo-Json
        }
        'api repos/fixture/repo/branches/review' { @{commit = @{sha = 'd' * 40 } } | ConvertTo-Json }
        'pr list *' {
            if ($fixture.existing) { ConvertTo-Json -InputObject @(@{headRefOid = 'd' * 40; url = 'fixture' }) }
            else { '[]' }
        }
        'pr create *' {
            if ($args -notcontains '--draft') { throw 'expected draft' }
            $fixture.count++
            $fixture.existing = $true
        }
        default { throw 'unexpected gh command' }
    }
}
foreach ($check in 'security', 'security') {
    & $review -RequiredChecks $check -CreateDraft -BodyFile $PSCommandPath
}
if ($fixture.count -ne 1) { throw 'Expected one draft' }
$fixture.reviews = 0
try { & $review -RequiredChecks security; throw 'Missing review accepted' }
catch { if ($_ -notlike '*Protection incomplete*') { throw } }
