[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$MessageFile,
    [Parameter(Mandatory)][string]$CheckScript
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'modules/Commits.ps1')
. (Join-Path $PSScriptRoot 'Workflow.Common.ps1')
$root = (Get-Location).Path
Assert-WorkflowProjectPin (Split-Path -Parent $PSScriptRoot) $root
$tree = Invoke-PolicyGit $root @('write-tree')
$merge = Invoke-PolicyGit $root @('rev-parse', '--git-path', 'MERGE_HEAD')
if (!(Test-Path -LiteralPath $merge -PathType Leaf)) {
    $verified = & (Join-Path $PSScriptRoot 'Test-WorkItemCommit.ps1') -ProjectRoot $root -MessageFile $MessageFile
    if ($verified.tree -cne $tree) { throw 'Index changed during validation. Retry the commit.' }
}
if ($CheckScript -cnotmatch '^[a-zA-Z0-9_-]+(/[a-zA-Z0-9_-]+)*\.ps1$') { throw 'Invalid verification script path.' }
$parent = [IO.Path]::GetTempPath()
$export = Join-Path $parent ('workflow-index-' + [Guid]::NewGuid().ToString('N'))
$null = New-Item -Path $export -ItemType Directory
$reports = Join-Path $root ('.workflow-evidence/commit-' + [Guid]::NewGuid().ToString('N'))
$null = New-Item -Path $reports -ItemType Directory
Write-Output "Checking staged Git tree $tree. Reports in $reports"
try {
    $prefix = $export.Replace('\', '/') + '/'
    Invoke-PolicyGit $root @('checkout-index', '--all', '--ignore-skip-worktree-bits', "--prefix=$prefix")
    $file = Join-Path $export $CheckScript
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing staged gate $CheckScript." }
    # A nested Git test must never see the caller's index or working tree.
    $local = @(Invoke-PolicyGit $root @('rev-parse', '--local-env-vars'))
    $saved = @{}
    Push-Location $export
    try {
        foreach ($name in $local) {
            $saved[$name] = [Environment]::GetEnvironmentVariable($name)
            [Environment]::SetEnvironmentVariable($name, [NullString]::Value)
        }
        $env:WORKFLOW_PROJECT_ROOT = $root
        $env:WORKFLOW_REPORT_DIRECTORY = $reports
        $env:WORKFLOW_STAGED_TREE = $tree
        & (Get-Process -Id $PID).Path -NoProfile -ExecutionPolicy Bypass -File $file
        $exitCode = $LASTEXITCODE
    } finally {
        Pop-Location
        foreach ($name in $saved.Keys) {
            if ($null -ne $saved[$name]) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
        }
    }
    Write-WorkflowJson (Join-Path $reports 'gate.json') ([ordered]@{ tree = $tree; check = $CheckScript; exitCode = $exitCode })
    if ($exitCode -ne 0) { throw "Required staged checks failed with exit $exitCode." }
    if ((Invoke-PolicyGit $root @('write-tree')) -cne $tree) { throw 'Index changed during checks. Retry the commit.' }
    $gitDir = Invoke-PolicyGit $root @('rev-parse', '--absolute-git-dir')
    $settings = Join-Path $gitDir 'workflow-publish.json'
    if ($verified -and (Test-Path -LiteralPath $settings)) {
        $policy = [IO.File]::ReadAllText($settings) | ConvertFrom-Json
        $branch = Invoke-PolicyGit $root @('branch', '--show-current')
        if ($branch -and $policy.branch -ceq $branch -and $policy.check -ceq $CheckScript) {
            Write-WorkflowJson (Join-Path $gitDir 'workflow-publish-ready.json') ([ordered]@{
                policy = $policy.id; tree = $tree; parent = Invoke-PolicyGit $root @('rev-parse', 'HEAD')
                workItem = $verified.workItemId; report = Join-Path $reports 'gate.json'
                commit = $null; published = $false
            })
        }
    }
} finally {
    $resolved = (Resolve-Path -LiteralPath $export).Path
    if ((Split-Path -Parent $resolved) -eq $parent.TrimEnd('\', '/') -and (Split-Path -Leaf $resolved) -cmatch '^workflow-index-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
