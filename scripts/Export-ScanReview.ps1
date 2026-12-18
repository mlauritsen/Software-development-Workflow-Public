[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ProjectRoot,
    [Parameter(Mandatory)][string]$Report,
    [Parameter(Mandatory)][string]$Revision,
    [Parameter(Mandatory)][ValidateSet('push', 'pull_request', 'schedule', 'workflow_dispatch')][string]$Event,
    [Parameter(Mandatory)][string]$Ref,
    [Parameter(Mandatory)][string]$DefaultBranch,
    [Parameter(Mandatory)][string]$Outcome
)
$ErrorActionPreference = 'Stop'
$eligible = $Outcome -ceq 'success' -and $Event -cin 'push', 'schedule' -and $Ref -ceq "refs/heads/$DefaultBranch"
$changes = @(& (Join-Path $PSScriptRoot 'Import-Remediation.ps1') -ProjectRoot $ProjectRoot -Report $Report -Revision $Revision -Reconcile -SuccessfulRun:$eligible)
foreach ($change in $changes) {
    if ($change -cnotmatch '^(Registered WI-[0-9]+|WI-[0-9]+ (open|closed))$') { throw 'Unexpected remediation data.' }
}
[pscustomobject]@{
    revision = $Revision; source = $Event; changes = $changes
    reportSHA256 = (Get-FileHash -LiteralPath $Report).Hash
}
