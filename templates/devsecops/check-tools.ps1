[CmdletBinding()]
param([switch]$Security, [switch]$BeforeInstall)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tools = @('git', 'python')
if ($Security) { $tools += 'docker' }
if (Test-Path (Join-Path $root 'package.json')) { $tools += @('node', 'npm') }
if (Test-Path (Join-Path $root 'pom.xml')) { $tools += @('java', 'mvn') }
if (Test-Path (Join-Path $root 'go.mod')) { $tools += @('go', 'gofmt') }
if (Get-ChildItem -LiteralPath $root -File | Where-Object { $_.Extension -in '.sln', '.slnx', '.csproj' }) { $tools += 'dotnet' }
foreach ($tool in $tools) {
    if (!(Get-Command $tool -CommandType Application -ErrorAction SilentlyContinue)) { throw "Missing required tool $tool." }
}
& python -B -c 'import sys; sys.exit(sys.version_info < (3, 10))'
if ($LASTEXITCODE) { throw 'Python 3.10 or later required.' }
if (!$BeforeInstall) {
    & python -B -c 'import robot'
    if ($LASTEXITCODE) { throw 'Install Robot Framework.' }
    if ((Test-Path (Join-Path $root 'pyproject.toml')) -or (Test-Path (Join-Path $root 'requirements.txt')) -or
        (Test-Path (Join-Path $root 'tests/test_*.py'))) {
        & python -B -m ruff --version
        if ($LASTEXITCODE) { throw 'Install Ruff.' }
    }
}
if ($Security) {
    & docker info --format '{{.ServerVersion}}'
    if ($LASTEXITCODE) { throw 'Docker engine unavailable.' }
}
