[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$reports = $env:WORKFLOW_REPORT_DIRECTORY
if (!$reports) {
    if ($env:RUNNER_TEMP) { $reports = Join-Path $env:RUNNER_TEMP 'application' }
    else { $reports = Join-Path $root ('.workflow-evidence/' + [Guid]::NewGuid().ToString('N')) }
}
$null = New-Item -ItemType Directory -Path $reports -Force
function Invoke-ProjectCheck([string]$Tool, [string[]]$Arguments) {
    & $Tool @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Tool $($Arguments[0]) failed." }
}
Push-Location $root
try {
    & (Join-Path $PSScriptRoot 'check-tools.ps1') -BeforeInstall:($env:GITHUB_ACTIONS -eq 'true')
    $node = Test-Path -LiteralPath 'package.json'
    $python = (Test-Path -LiteralPath 'pyproject.toml') -or (Test-Path -LiteralPath 'requirements.txt')
    if (!$python) { $python = @(Get-ChildItem -Path 'tests/test_*.py' -ErrorAction SilentlyContinue).Count -gt 0 }
    $compiled = @(Get-ChildItem -File | Where-Object { $_.Name -match '^(go\.mod|pom\.xml|.+\.(slnx?|csproj))$' })
    if (!$node -and !$python -and !$compiled.Count) { throw 'No supported application stack yet. Configure ci/verify.ps1 before delivery.' }
    if ($env:GITHUB_ACTIONS -eq 'true') {
        foreach ($file in 'requirements.txt', 'requirements-dev.txt') {
            if (Test-Path -LiteralPath $file) { Invoke-ProjectCheck python @('-m', 'pip', 'install', '--require-hashes', '-r', $file) }
        }
        Invoke-ProjectCheck python @('-m', 'pip', 'install', 'robotframework==7.5.1', 'ruff==0.11.10')
    }
    if ($compiled.Count) { & (Join-Path $PSScriptRoot 'verify-compiled.ps1') -ReportDirectory $reports }
    if ($node) {
        if (!(Test-Path -LiteralPath 'package-lock.json')) { throw 'Commit package-lock.json.' }
        if ($env:GITHUB_ACTIONS -eq 'true') { Invoke-ProjectCheck npm @('ci') }
        foreach ($task in 'lint', 'format:check', 'build', 'test') { Invoke-ProjectCheck npm @('run', $task) }
    }
    if ($python) {
        Invoke-ProjectCheck python @('-m', 'ruff', 'check', '.')
        Invoke-ProjectCheck python @('-m', 'ruff', 'format', '--check', '.')
        Invoke-ProjectCheck python @('-B', '-c', 'import unittest,sys; suite=unittest.defaultTestLoader.discover(sys.argv[1]); sys.exit(not (suite.countTestCases() and unittest.TextTestRunner().run(suite).wasSuccessful()))', 'tests')
    }
    Invoke-ProjectCheck python @('-B', '-m', 'robot', '--outputdir', $reports, 'tests/robot')
    [IO.File]::WriteAllText((Join-Path $reports 'checks.json'), (@{ node = $node; python = $python; compiled = @($compiled.Name); passed = $true } | ConvertTo-Json))
} finally { Pop-Location }
