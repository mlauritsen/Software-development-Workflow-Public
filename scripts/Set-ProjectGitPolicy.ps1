[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$ProjectRoot,
    [ValidateSet('Auto', 'None', 'Commit', 'Publish')][string]$GitPolicy = 'Auto',
    [string]$CheckScript = 'ci/verify.ps1'
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath $ProjectRoot).Path
if ($GitPolicy -eq 'None') { return 'manual' }
$repo = Test-Path -LiteralPath (Join-Path $project '.git')
if ($GitPolicy -eq 'Auto' -and !$repo) { return 'no Git root' }
$check = Join-Path $project $CheckScript
if ($GitPolicy -eq 'Auto') {
    . (Join-Path $PSScriptRoot 'Workflow.Common.ps1')
    $template = Join-Path (Split-Path -Parent $PSScriptRoot) 'templates/devsecops/verify.ps1'
    if (!(Test-Path -LiteralPath $check -PathType Leaf) -or (Get-WorkflowFileHash $template) -cne (Get-WorkflowFileHash $check)) { return 'review custom gate' }
}
if (!$PSCmdlet.ShouldProcess($project, "Configure $GitPolicy work item policy")) { return }
if (!$repo -and $GitPolicy -eq 'Commit') {
    & git init --quiet $project
    if ($LASTEXITCODE) { throw 'Git initialization failed.' }
}
if ($GitPolicy -eq 'Publish') {
    $null = & (Join-Path $PSScriptRoot 'Publish-WorkItem.ps1') -ProjectRoot $project -Action Enable -CheckScript $CheckScript
    return 'publish'
}
$null = & (Join-Path $PSScriptRoot 'Install-CommitPolicy.ps1') -ProjectRoot $project -CheckScript $CheckScript
return 'commit'
