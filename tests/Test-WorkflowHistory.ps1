$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../scripts/modules/History.ps1')
$dir = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString('N'))
$run = @{ head_sha = 'a' * 40; run_attempt = 1; id = 42; status = 'completed'; conclusion = 'failure'; event = 'pull_request'
    path = '.github/workflows/devsecops.yml'; created_at = '2026-12-01T01:00:00Z'; updated_at = '2026-12-01T01:02:00Z' }
$files = @(@{ id = 1; expired = $true; name = "security-$('b' * 40)-1" })
$params = @{ Directory = $dir; Repository = 'fixture/repo'; Workflow = 'devsecops.yml'; Run = $run; Artifacts = $files; Revision = $run.head_sha }
$first = Save-WorkflowHistory @params
$null = Save-WorkflowHistory @params
if ($first.artifacts[0].state -ne 'expired' -or $first.seconds -ne 120 -or $first.conclusion -ne 'failure') { throw 'Unexpected receipt.' }
$run.run_attempt = 2
$run.conclusion = 'success'
$null = Save-WorkflowHistory @params
if (@(Get-ChildItem $dir -Recurse -Filter '*.json').Count -ne 2) { throw 'History lost.' }
$run.head_sha = 'c' * 40
try { $null = Save-WorkflowHistory @params; throw 'Wrong SHA accepted' }
catch { if ($_ -notlike '*Unexpected hosted run*') { throw } }

$counter = @{ calls = 0 }
Invoke-HistoryWrite {
    $counter.calls++
    if ($counter.calls -lt 3) { throw [IO.IOException]::new('Busy') }
}
if ($counter.calls -ne 3) { throw 'Retry failed' }
$project = Join-Path $dir 'app'
$null = New-Item -Type Directory -Path $project
$null = & (Join-Path $PSScriptRoot '../scripts/Initialize-SoftwareProject.ps1') -ProjectRoot $project -RiskTier A -Name 'Portable' -GitPolicy None
git -C $project init -q
$path = Join-Path $project 'records/WI-001/requirements.md'
[IO.File]::WriteAllText($path, "one`r`ntwo`n")
git -C $project -c core.autocrlf=true add -- records
$original = git -C $project hash-object --no-filters $path
if (!$original -or (git -C $project rev-parse ':records/WI-001/requirements.md') -cne $original) { throw 'Git changed record bytes' }
