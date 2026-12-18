param([string]$SaveCheckpoint)
$ErrorActionPreference = 'Stop'
$scripts = Join-Path $PSScriptRoot '../scripts'
$demo = & (Join-Path $scripts 'Start-WorkflowDemo.ps1') | ConvertFrom-Json
$adapters = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $adapters
$cmd = Join-Path $scripts 'Invoke-RoleQueue.ps1'
$params = @{ ProjectRoot = $demo.projectRoot; Id = 'WI-001'; AdapterDirectory = $adapters }
$estimate = & $cmd @params -EstimateOnly | ConvertFrom-Json
if ($estimate.firstAttemptUnits -ne 3 -or $estimate.profile -ne 'Lightweight' -or
    (Test-Path "$($demo.projectRoot)/.workflow-evidence/dispatch/credits.jsonl")) { throw 'Preview ran work.' }
$driver = Join-Path $adapters 'system-engineer.ps1'
[IO.File]::WriteAllText($driver, '[IO.File]::WriteAllText($env:WORKFLOW_USAGE_PATH, "1"); [Console]::Error.WriteLine("private-synthetic-marker"); exit 8')
try { & $cmd @params; throw 'Adapter failure ignored' }
catch { if ($_ -notlike '*Adapter failed*') { throw } }
[IO.File]::WriteAllText($driver, @'
param($BriefPath, $SubmissionPath)
$b = Get-Content -Raw -LiteralPath $BriefPath | ConvertFrom-Json
$t = $b.handoffTemplate
$t.actorId = 'synthetic-queue-system'
$t.disposition = 'ready'
$t.summary = 'Synthetic test only. Captured the greeting requirements.'
$t.trace[0].status = 'addressed'
$t.trace[0].rationale = 'Defined the greeting.'
$t.trace[0].evidencePaths = @($b.requiredOutput)
$path = Join-Path $b.runRoot $b.requiredOutput
$null = New-Item -ItemType Directory -Force -Path (Split-Path $path)
[IO.File]::WriteAllText($path, 'Synthetic system definition for REQ-001. Print exactly one greeting.')
[IO.File]::WriteAllText($SubmissionPath, ($t | ConvertTo-Json -Depth 20))
'@)
$paused = & $cmd @params -MaxStages 1 -PauseBeforeSubmit | ConvertFrom-Json
if ($paused.stages[0].status -eq 'completed') { throw 'Pause ignored' }
$estimate = & $cmd @params -EstimateOnly -MaxStages 1 | ConvertFrom-Json
if (!$estimate.checkpoint -or $estimate.includingRetries -ne 0 -or $estimate.chargedUnits -ne 2) { throw 'Checkpoint double charged.' }
$checkpoint = Get-ChildItem (Join-Path $demo.projectRoot '.workflow-evidence/dispatch') -Recurse -Filter checkpoint.json
$file = Join-Path $checkpoint.DirectoryName 'submission.json'
$body = [IO.File]::ReadAllText($file)
[IO.File]::AppendAllText($file, ' ')
try { & $cmd @params; throw 'Changed submission accepted' }
catch { if ($_ -notlike '*Checkpoint changed*') { throw } }
[IO.File]::WriteAllText($file, $body)
if ($SaveCheckpoint) {
    [IO.Compression.ZipFile]::CreateFromDirectory($demo.projectRoot, $SaveCheckpoint)
    return
}
[IO.File]::WriteAllText($driver, 'exit 9')
$state = & $cmd @params -MaxStages 1 | ConvertFrom-Json
if ($state.stages[0].status -ne 'completed' -or $state.humanReleaseDecision -ne 'pending') { throw 'Resume failed' }
try { & $cmd @params; throw 'Skipped adapter validation' }
catch { if ($_ -notlike '*Missing trusted adapter*') { throw } }

$logs = @(Get-ChildItem (Join-Path $demo.projectRoot '.workflow-evidence/dispatch/WI-001') -Recurse -Filter execution.json)
if ($logs.Count -ne 2) { throw 'Attempt history incomplete' }
$raw = @($logs | ForEach-Object { Get-Content $_.FullName -Raw })
if ($raw -match 'private-synthetic-marker') { throw 'Raw process output retained' }
$records = @($raw | ForEach-Object { $_ | ConvertFrom-Json })
$failed = @($records | Where-Object outcome -EQ 'nonzero-exit')
if ($failed.Count -ne 1 -or $failed[0].exitCode -ne 8 -or $records.outcome -notcontains 'submission-produced') { throw 'Resume lost diagnostics' }
$measure = @(Get-ChildItem (Join-Path $demo.projectRoot '.workflow-evidence/dispatch/WI-001') -Recurse -Filter usage.txt)
if ($measure.Count -ne 1 -or [IO.File]::ReadAllText($measure[0].FullName) -ne '1') { throw 'Failed attempt usage lost' }
