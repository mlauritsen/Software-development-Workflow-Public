#Requires -Version 7
[CmdletBinding()]
param([string]$Archive = $env:WORKFLOW_RECOVERY_FIXTURE)
$ErrorActionPreference = 'Stop'
$base = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $base
if (!$Archive) {
    $Archive = Join-Path $base 'paused.zip'
    & "$PSScriptRoot/../Test-RoleQueue.ps1" -SaveCheckpoint $Archive
}
$source = Join-Path $base 'source'
$clone = Join-Path $base 'clone'
[IO.Compression.ZipFile]::ExtractToDirectory($Archive, $source)
function Invoke-RecoveryGit {
    & git -C $source -c core.autocrlf=false @args
    if ($LASTEXITCODE) { throw 'Recovery fixture Git operation failed.' }
}
Invoke-RecoveryGit init -q
Invoke-RecoveryGit add -f -- records software-workflow.json
Invoke-RecoveryGit -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm synthetic
Invoke-RecoveryGit clone -q --no-local $source $clone
Copy-Item -LiteralPath "$source/.workflow-evidence" -Destination $clone -Recurse -Force
$ledger = Join-Path $clone '.workflow-evidence/dispatch/credits.jsonl'
$before = (Get-FileHash $ledger).Hash
$adapters = Join-Path $base 'adapters'
$null = New-Item -ItemType Directory -Path $adapters
[IO.File]::WriteAllText("$adapters/system-engineer.ps1", 'exit 9')
$cmd = Join-Path $PSScriptRoot '../../scripts/Invoke-RoleQueue.ps1'
$state = & $cmd -Id WI-001 -MaxStages 1 -AdapterDirectory $adapters -ProjectRoot $clone | ConvertFrom-Json
if ($state.stages[0].status -ne 'completed' -or $state.humanReleaseDecision -ne 'pending' -or
    (Get-FileHash $ledger).Hash -cne $before) { throw 'Recovery changed budget or outcome.' }
Write-Output 'Recovered without another dispatch.'
