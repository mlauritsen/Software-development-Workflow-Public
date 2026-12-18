[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string[]]$RequiredChecks,
    [switch]$CreateDraft,
    [string]$BodyFile
)
$ErrorActionPreference = 'Stop'
function Read-HostingJson([string[]]$Arguments) {
    $data = & gh @Arguments
    if ($LASTEXITCODE) { throw 'Cannot verify hosting data. Check gh authentication and repository permissions.' }
    return ($data -join "`n" | ConvertFrom-Json)
}
$repo = Read-HostingJson @('repo', 'view', '--json', 'nameWithOwner,defaultBranchRef')
$base = $repo.defaultBranchRef.name
$name = $repo.nameWithOwner
if (!$base -or !$name) { throw 'Cannot identify GitHub repository.' }
if ($name -ieq 'mlauritsen/Software-development-Workflow-Public') {
    & (Join-Path $PSScriptRoot 'Set-WorkflowBranchProtection.ps1') -Repository $name -Action Verify -AdditionalChecks $RequiredChecks
} else {
    $endpoint = "repos/$name/branches/" + [Uri]::EscapeDataString($base)
    $protection = Read-HostingJson @('api', "$endpoint/protection")
    $missing = @($RequiredChecks | Where-Object { !$_.Trim() -or $protection.required_status_checks.contexts -cnotcontains $_ })
    if (!$RequiredChecks.Count -or $missing.Count -or $protection.required_pull_request_reviews.required_approving_review_count -lt 1 -or
        $protection.allow_force_pushes.enabled -ne $false -or $protection.allow_deletions.enabled -ne $false) {
        throw "Protection incomplete or unknown on $base. Missing checks: $($missing -join ', ')"
    }
    Write-Output "Protection checks passed for $name/$base"
}
if (!$CreateDraft) { return }
$branch = & git branch --show-current
if ($LASTEXITCODE -or !$branch -or $branch -eq $base) { throw 'Use a published review branch.' }
$sha = & git rev-parse HEAD
$remote = Read-HostingJson @('api', "repos/$name/branches/$([Uri]::EscapeDataString($branch))")
if (!$sha -or $remote.commit.sha -cne $sha) { throw 'Publish and verify this revision first.' }
$existing = Read-HostingJson @('pr', 'list', '--repo', $name, '--head', $branch, '--base', $base, '--state', 'open', '--json', 'url,headRefOid')
if ($existing) {
    if ($existing.headRefOid -cne $sha) { throw 'Open review refers to another revision.' }
    Write-Output $existing.url
    return
}
if (!$BodyFile -or !(Test-Path -LiteralPath $BodyFile -PathType Leaf)) { throw 'Supply the reviewed pull request body.' }
$title = & git log -1 --format=%s
if ($PSCmdlet.ShouldProcess("$name/$branch", 'Create draft pull request')) {
    & gh pr create --repo $name --base $base --head $branch --draft --title $title --body-file $BodyFile
    if ($LASTEXITCODE) { throw 'Draft creation failed.' }
}
