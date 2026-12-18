[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$Id,
    [Parameter(Mandatory)][ValidatePattern('^[a-z][a-z0-9-]*$')][string]$Type,
    [Parameter(Mandatory)][string]$Summary,
    [string]$ProjectRoot = (Get-Location).Path,
    [string]$CheckScript
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Workflow.Common.ps1')
. (Join-Path $PSScriptRoot 'modules/Commits.ps1')
Assert-WorkItemId $Id
if ($Summary -match '[\r\n]' -or [string]::IsNullOrWhiteSpace($Summary)) { throw 'Provide a single-line commit summary.' }
$subject = "$Type($Id): $($Summary.Trim())"
$null = Read-WorkItemMessage $subject
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
$paths = @(Invoke-PolicyGit $root @('diff', '--cached', '--name-only', '--no-renames'))
if (!$paths.Count) { throw 'Stage the files for this work item before committing.' }
if ($PSCmdlet.ShouldProcess("$root ($($paths.Count) staged paths)", $subject)) {
    $null = & (Join-Path $PSScriptRoot 'Install-CommitPolicy.ps1') -ProjectRoot $root -CheckScript $CheckScript
    & git -C $root commit -m $subject
    if ($LASTEXITCODE) { throw "Git commit failed for $Id." }
    $sha = Invoke-PolicyGit $root @('rev-parse', 'HEAD')
    $info = Get-CommitOwnership $root $sha
    if ($info.Id -cne $Id) { throw 'Unexpected committed work item. Inspect the repository.' }
    Write-Output "Recorded $Id at $sha"
    # Git ignores post-commit exit codes. Surface an unpublished commit to automation.
    & (Join-Path $PSScriptRoot 'Publish-WorkItem.ps1') -ProjectRoot $root -Action Confirm -ExpectedCommit $sha
}
