$ErrorActionPreference = 'Stop'
$fixture = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $fixture
$generator = Join-Path $PSScriptRoot '../scripts/New-DevSecOpsPipeline.ps1'
$null = & $generator -ProjectRoot $fixture -Provider Portable
$scriptPath = Join-Path $fixture 'ci/verify-environment.ps1'
$env:RUNNER_TEMP = $fixture
try { & $scriptPath; throw 'Missing probe accepted' }
catch { if ($_ -notlike '*Provide a reviewed*') { throw } }
[IO.File]::WriteAllText((Join-Path $fixture 'ci/environment-test.py'), 'import sys, pathlib; assert pathlib.Path(sys.argv[1]) == pathlib.Path.cwd()')
& $scriptPath
$reports = @(Get-ChildItem (Join-Path $fixture 'environment') -File | ForEach-Object { Get-Content $_.FullName -Raw | ConvertFrom-Json })
if ($reports.Count -ne 2 -or @($reports | Where-Object passed).Count -ne 1) { throw 'Unexpected environment results' }
