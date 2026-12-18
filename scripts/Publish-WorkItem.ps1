[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidateSet('Enable', 'Disable', 'Retry', 'Auto', 'Confirm')][string]$Action,
    [string]$ProjectRoot = (Get-Location).Path,
    [string]$CheckScript,
    [string]$ExpectedCommit
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Workflow.Common.ps1')
. (Join-Path $PSScriptRoot 'modules/Commits.ps1')
. (Join-Path $PSScriptRoot 'modules/Evidence.ps1')

function Get-ReviewTarget($Root, $Branch, $Policy) {
    if (!$Branch -or $Branch -in 'main', 'master') { throw 'Select a tracked review branch outside main and master.' }
    $remote = Invoke-PolicyGit $Root @('config', '--get', "branch.$Branch.remote")
    $ref = "refs/heads/$Branch"
    $upstream = @(Invoke-PolicyGit $Root @('config', '--get-all', "branch.$Branch.merge"))
    if ($remote -cnotmatch '^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$' -or $upstream.Count -ne 1 -or $upstream[0] -cne $ref) {
        throw 'A single same-name upstream branch is required.'
    }
    $urls = @(Invoke-PolicyGit $Root @('remote', 'get-url', '--push', '--all', $remote))
    $fetch = @(Invoke-PolicyGit $Root @('remote', 'get-url', '--all', $remote))
    if ($urls.Count -ne 1 -or $fetch.Count -ne 1 -or $fetch[0] -cne $urls[0]) { throw 'Use one matching fetch and push destination.' }
    $digest = Get-TextHash $urls[0]
    if ($Policy -and ($Policy.remote -cne $remote -or $Policy.urlHash -cne $digest)) { throw 'Publication destination changed. Review it before enabling again.' }
    $refs = @(Invoke-PolicyGit $Root @('ls-remote', '--symref', $remote, 'HEAD', $ref))
    $default = @($refs | Where-Object { $_ -cmatch '^ref: refs/heads/.+\tHEAD$' })
    if ($default.Count -ne 1 -or $default[0] -ceq "ref: $ref`tHEAD") { throw 'Cannot publish to the default branch or determine a safe review target.' }
    $tip = @($refs | Where-Object { $_.EndsWith("`t$ref", [StringComparison]::Ordinal) })
    if ($tip.Count -ne 1) { throw 'The remote review branch must already exist.' }
    [pscustomobject]@{ remote = $remote; urlHash = $digest; tip = ($tip[0] -split "`t")[0]; ref = $ref }
}

$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
$gitDir = Invoke-PolicyGit $root @('rev-parse', '--absolute-git-dir')
$settings = Join-Path $gitDir 'workflow-publish.json'
$receipt = Join-Path $gitDir 'workflow-publish-ready.json'
$kit = Split-Path -Parent $PSScriptRoot
$branch = Invoke-PolicyGit $root @('branch', '--show-current')
$policy = $null
if (Test-Path -LiteralPath $settings) { $policy = [IO.File]::ReadAllText($settings) | ConvertFrom-Json }
if ($Action -eq 'Disable') {
    if ($policy -and $PSCmdlet.ShouldProcess($policy.branch, 'Disable automatic publication in this worktree')) {
        Remove-Item -LiteralPath $settings
        Write-Output "Automatic publication disabled for $($policy.branch)."
    }
    return
}
if ($Action -eq 'Enable') {
    if ($policy -and $policy.branch -cne $branch) { throw 'Disable the existing publication target before changing branches.' }
    if (!$CheckScript -and $root -eq $kit) { $CheckScript = 'scripts/Invoke-CommitChecks.ps1' }
    Assert-WorkflowProjectPin $kit $root
    $target = Get-ReviewTarget $root $branch $null
    if ($target.tip -cne (Invoke-PolicyGit $root @('rev-parse', 'HEAD'))) { throw 'Synchronize the review branch before enabling publication.' }
    if ($PSCmdlet.ShouldProcess("$($target.remote)/$branch", 'Enable automatic publication of verified commits')) {
        & (Join-Path $PSScriptRoot 'Install-CommitPolicy.ps1') -ProjectRoot $root -CheckScript $CheckScript -WithPublishHook
        Write-WorkflowJson $settings ([ordered]@{
            id = [Guid]::NewGuid().ToString('N'); branch = $branch; remote = $target.remote
            urlHash = $target.urlHash; check = $CheckScript
        })
        Write-Output "Automatic publication enabled for $($target.remote)/$branch."
    }
    return
}
if (!$policy -or !$branch -or $policy.branch -cne $branch) {
    if ($Action -eq 'Retry') { throw 'Publication is not enabled on this branch.' }
    return
}
$ready = $null
if (Test-Path -LiteralPath $receipt) { $ready = [IO.File]::ReadAllText($receipt) | ConvertFrom-Json }
if ($Action -eq 'Confirm') {
    if (!$ExpectedCommit -or !$ready.published -or $ready.policy -cne $policy.id -or $ready.commit -cne $ExpectedCommit) {
        throw "Committed $ExpectedCommit locally. Publication unconfirmed. Inspect the hook output and use Publish-WorkItem.ps1 -Action Retry."
    }
    return
}
Assert-WorkflowProjectPin $kit $root
$sha = Invoke-PolicyGit $root @('rev-parse', 'HEAD')
$tree = Invoke-PolicyGit $root @('rev-parse', "$sha^{tree}")
$parents = Invoke-PolicyGit $root @('show', '-s', '--format=%P', $sha)
if (!$ready -or $ready.policy -cne $policy.id -or !$parents -or $ready.parent -cne $parents -or
    $ready.tree -cne $tree -or ($ready.commit -and $ready.commit -cne $sha)) {
    throw 'No matching verified single-parent commit. Kept local.'
}
$gate = [IO.File]::ReadAllText($ready.report) | ConvertFrom-Json
$owner = Get-CommitOwnership $root $sha
if ($gate.exitCode -isnot [int] -and $gate.exitCode -isnot [long]) { throw 'Missing check result.' }
if ($gate.exitCode -ne 0 -or $gate.tree -cne $tree -or $gate.check -cne $policy.check -or $owner.Id -cne $ready.workItem) {
    throw 'Verification evidence does not match the commit. Kept local.'
}
if (!$PSCmdlet.ShouldProcess("$($policy.remote)/$branch", "Publish $sha")) { return }
$ready.commit = $sha
Write-WorkflowJson $receipt $ready
$target = Get-ReviewTarget $root $branch $policy
if ($target.tip -cne $sha) {
    if ($target.tip -cne $parents) { throw 'Remote tip differs from the verified parent. Review local and remote commits before publishing.' }
    # Explicit non-forced refspec restricts publication to the checked commit.
    & git -C $root push --no-follow-tags --recurse-submodules=no $target.remote "${sha}:$($target.ref)"
    if ($LASTEXITCODE) { throw "Push failed. $sha remains local. Retry with Publish-WorkItem.ps1 -Action Retry." }
    $target = Get-ReviewTarget $root $branch $policy
    if ($target.tip -cne $sha) { throw "Unable to confirm remote commit $sha." }
}
$ready.published = $true
Write-WorkflowJson $receipt $ready
Write-Output "Published $($owner.Id) at $sha to $($target.remote)/$branch."

# Keep the verified push receipt independent from the asynchronous CI verdict.
if ($Action -in 'Auto', 'Retry') {
    Push-Location $root
    try {
        . (Join-Path $PSScriptRoot 'modules/HostedCI.ps1')
        if (Get-HostedRepository $target.remote) {
            $worker = Join-Path $PSScriptRoot 'Invoke-PublishedCI.ps1'
            $options = @{
                FilePath = (Get-Process -Id $PID).Path
                WorkingDirectory = $root
                ArgumentList = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $worker + '"'), '-Revision', $sha, '-Remote', $target.remote)
            }
            if ([IO.Path]::DirectorySeparatorChar -eq '\') { $options.WindowStyle = 'Hidden' }
            Start-Process @options
            Write-Output "Tracking GitHub Actions under .workflow-evidence/ci/$sha"
        }
    } catch { Write-Warning 'CI worker did not start. Run Invoke-PublishedCI.ps1 to collect the result.' }
    finally { Pop-Location }
}
