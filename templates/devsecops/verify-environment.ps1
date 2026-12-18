[CmdletBinding()]
param([ValidateRange(1, 900)][int]$TimeoutSeconds = 120)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$out = if ($env:RUNNER_TEMP) { Join-Path $env:RUNNER_TEMP 'environment' } else { Join-Path $root '.workflow-evidence/environment' }
$null = New-Item -ItemType Directory -Force -Path $out
$key = [Guid]::NewGuid().ToString('N')
$report = Join-Path $out "$key.json"
$test = Join-Path $PSScriptRoot 'environment-test.py'
$data = @{ passed = $false; revision = $env:GITHUB_SHA }
try {
    & (Join-Path $PSScriptRoot 'check-tools.ps1') -BeforeInstall
    if (!(Test-Path -LiteralPath $test -PathType Leaf) -or (Get-Item -LiteralPath $test).LinkType) { throw 'Provide a reviewed ci/environment-test.py.' }
    $data.probeSHA256 = (Get-FileHash -LiteralPath $test).Hash
    & python -I -B -c @'
import os, subprocess, sys, tempfile
with tempfile.TemporaryDirectory() as folder:
    env = {k: os.environ[k] for k in ("SYSTEMROOT", "WINDIR") if k in os.environ}
    env.update(HOME=folder, TMPDIR=folder, TMP=folder, TEMP=folder)
    subprocess.run([sys.executable, "-I", "-B", sys.argv[1], folder], cwd=folder, env=env,
                   stdin=subprocess.DEVNULL, timeout=int(sys.argv[2]), check=True)
'@ $test $TimeoutSeconds
    if ($LASTEXITCODE) { throw 'Environment verification failed.' }
    $data.passed = $true
} finally { [IO.File]::WriteAllText($report, ($data | ConvertTo-Json)) }
