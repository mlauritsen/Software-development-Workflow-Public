$ErrorActionPreference = 'Stop'
$kit = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$cmd = Join-Path $kit 'scripts/Update-WorkflowProject.ps1'
$root = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N')))
$pin = Join-Path $root.FullName 'software-workflow.json'
$old = @{ schemaVersion = 1; workflowVersion = '0.1.0'; packageFingerprint = 'A' * 64; workflowRoot = 'previous' }
[IO.File]::WriteAllText($pin, ($old | ConvertTo-Json))
$plan = & $cmd -ProjectRoot $root.FullName | ConvertFrom-Json
$argsMap = @{ ProjectRoot = $root.FullName; ExpectedPinHash = $plan.pinHash; TargetFingerprint = $plan.target.fingerprint }
if ((Get-FileHash $pin).Hash -cne $plan.pinHash) { throw 'Plan changed pin.' }
$change = & $cmd @argsMap -Action Apply | ConvertFrom-Json
try { & $cmd @argsMap -Action Apply; throw 'Stale review accepted' }
catch { if ($_ -notlike '*Pin changed*') { throw } }
$null = & $cmd -ProjectRoot $root.FullName -Action Rollback -ExpectedPinHash $change.pinHash -BackupId $change.backupId
if ((Get-FileHash $pin).Hash -cne $plan.pinHash) { throw 'Rollback not exact.' }
