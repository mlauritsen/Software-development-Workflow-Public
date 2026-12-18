[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$reports = $env:WORKFLOW_REPORT_DIRECTORY
if (!$reports -or !$env:WORKFLOW_STAGED_TREE) { throw 'Use this gate through the installed commit hook.' }
$root = Split-Path -Parent $PSScriptRoot
$shell = (Get-Process -Id $PID).Path
$python = Join-Path $env:WORKFLOW_PROJECT_ROOT '.venv-robot/Scripts/python.exe'
if (!(Test-Path -LiteralPath $python)) { $python = Join-Path $env:WORKFLOW_PROJECT_ROOT '.venv-robot/bin/python' }
if (!(Test-Path -LiteralPath $python)) { $python = 'python' }
$pin = [IO.File]::ReadAllText((Join-Path $root 'requirements-robot.txt')).Trim()
if ($pin -cnotmatch '^robotframework==([0-9]+\.[0-9]+\.[0-9]+)$') { throw 'Expected exactly one pinned Robot version.' }
& $python -B -c "import robot,sys; sys.exit(robot.__version__ != sys.argv[1])" $Matches[1]
if ($LASTEXITCODE) { throw 'Install the pinned Robot dependency before committing.' }
foreach ($check in 'Analyze', 'Format', 'Unit') {
    & $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'Invoke-Quality.ps1') -Check $check -ReportDirectory $reports
    if ($LASTEXITCODE) { throw "$check failed." }
}
& $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tests/Test-Portability.ps1')
if ($LASTEXITCODE) { throw 'Portability checks failed.' }
& $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'Invoke-Verification.ps1') -ReportPath (Join-Path $reports 'verification.json') -SourceRevision $env:WORKFLOW_STAGED_TREE
if ($LASTEXITCODE) { throw 'Workflow verification failed.' }
& $python -B -m robot --variable "POWERSHELL_EXE:$([IO.Path]::GetFileName($shell))" --outputdir (Join-Path $reports 'robot') (Join-Path $root 'tests/robot')
if ($LASTEXITCODE) { throw 'Robot acceptance checks failed.' }
