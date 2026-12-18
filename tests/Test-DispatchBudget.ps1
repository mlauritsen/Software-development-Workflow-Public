$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../scripts/modules/DispatchBudget.ps1')
$dir = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $dir
$config = Get-DispatchBudget $dir
$config.creditLimit = 1
$config.timeoutSeconds = 1
$driver = Join-Path $dir 'sleep.ps1'
[IO.File]::WriteAllText($driver, 'Start-Sleep -Seconds 20')
Reserve-DispatchCredit $config $dir @{ stageId = 'test' }
if (Invoke-BoundedAdapter $config $driver $driver $driver) { throw 'Timeout ignored.' }
try { Reserve-DispatchCredit $config $dir @{ stageId = 'other' }; throw 'Limit ignored' }
catch { if ($_ -notlike '*budget exhausted*') { throw } }

$timeout = Get-Content (Join-Path $dir 'execution.json') -Raw | ConvertFrom-Json
if ($timeout.outcome -ne 'timeout' -or $timeout.timeoutSeconds -ne 1 -or !$timeout.startedUtc -or !$timeout.finishedUtc) { throw 'Missing timeout diagnostics' }
$missing = New-Item -ItemType Directory -Path (Join-Path $dir 'missing')
[IO.File]::WriteAllText($driver, 'exit 0')
$config.timeoutSeconds = 15
if (Invoke-BoundedAdapter $config $driver $driver (Join-Path $missing.FullName 'submission.json')) { throw 'Missing file accepted' }
$record = Get-Content (Join-Path $missing.FullName 'execution.json') -Raw | ConvertFrom-Json
if ($record.outcome -ne 'missing-submission' -or $record.exitCode -ne 0) { throw 'Missing output not diagnosed' }

$attemptId = 'a' * 32
$usageDir = New-Item -ItemType Directory -Path (Join-Path $dir "WI-001/$attemptId")
$usageFile = Join-Path $usageDir.FullName 'usage.txt'
$config.creditLimit = 4
Reserve-DispatchCredit $config $dir @{ workItemId = 'WI-001' } $attemptId
[IO.File]::WriteAllText($usageFile, '3')
try { Reserve-DispatchCredit $config $dir @{}; throw 'Overage lost' }
catch { if ($_ -notlike '*budget exhausted*') { throw } }
$config.retryLimit = 1
$estimate = Get-DispatchEstimate $config $dir 2 $false
if ($estimate.chargedUnits -ne 4 -or $estimate.availableUnits -ne 0 -or
    $estimate.includingRetries -ne 4 -or !$estimate.budgetWarning) { throw 'Incorrect overage estimate.' }
[IO.File]::WriteAllText($usageFile, '-2')
try { Reserve-DispatchCredit $config $dir @{}; throw 'Negative usage accepted' }
catch { if ($_ -notlike '*Invalid adapter usage*') { throw } }

foreach ($pair in @('A Lightweight', 'B Standard', 'C Full')) {
    $tier, $expected = $pair.Split(' ')
    $mode = Get-DispatchProfile $tier Auto
    if ($mode.name -ne $expected) { throw 'Wrong profile' }
}
if ((Get-DispatchProfile A Full).name -ne 'Full') { throw 'Explicit escalation lost' }
foreach ($tier in 'B', 'C', 'Unknown') {
    try { Get-DispatchProfile $tier Lightweight; throw 'Downgrade accepted' }
    catch { if ($_ -notlike '*risk tier*') { throw } }
}
