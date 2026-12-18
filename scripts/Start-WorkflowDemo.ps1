[CmdletBinding()]
param([string]$ProjectRoot)

$ErrorActionPreference = 'Stop'
if (!$ProjectRoot) {
    $ProjectRoot = Join-Path ([IO.Path]::GetTempPath()) ('workflow-demo-' + [Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $ProjectRoot
}
if (@(Get-ChildItem -LiteralPath $ProjectRoot -Force).Count) { throw 'Choose an empty demo directory.' }
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
$null = & (Join-Path $PSScriptRoot 'Initialize-SoftwareProject.ps1') -ProjectRoot $ProjectRoot -Name 'Workflow demo' -RiskTier A -DraftOnly
[IO.File]::WriteAllText((Join-Path $ProjectRoot 'records/WI-001/requirements.md'), '| REQ-001 | Demo request | Print exactly one greeting on startup |')
$cli = Join-Path $PSScriptRoot 'Invoke-AIWorkflow.ps1'
$null = & $cli -Action Initialize -Id WI-001 -ProjectRoot $ProjectRoot -RiskTier A -RequireTraceability
& $cli -Action Resume -Id WI-001 -ProjectRoot $ProjectRoot
