$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path (Join-Path $root 'ci') -Force
$scriptPath = Join-Path $root 'ci/verify-compiled.ps1'
Copy-Item (Join-Path $PSScriptRoot '../templates/devsecops/verify-compiled.ps1') $scriptPath
$out = Join-Path $root 'results'
if (Get-Command go -ErrorAction SilentlyContinue) {
    [IO.File]::WriteAllText((Join-Path $root 'go.mod'), "module example.invalid/unit`n`ngo 1.20`n")
    [IO.File]::WriteAllText((Join-Path $root 'unit.go'), "package unit`n")
    [IO.File]::WriteAllText((Join-Path $root 'unit_test.go'), "package unit`n`nimport `"testing`"`n`nfunc TestOne(t *testing.T) {}`n")
    & $scriptPath -ReportDirectory $out
    if (!(Test-Path (Join-Path $out 'go.jsonl'))) { throw 'Go results missing.' }
} elseif ($env:GITHUB_ACTIONS -eq 'true') { throw 'Go is required on the hosted adapter test runner.' }
function mvn {
    if ($args -notcontains 'verify' -or $args -notcontains 'spotless:check' -or $args -notcontains 'checkstyle:check') { throw 'Missing Maven gate' }
    $null = New-Item -ItemType Directory -Path 'surefire-reports' -Force
    Set-Content 'surefire-reports/TEST-example.xml' '<testsuite><testcase/></testsuite>'
    $global:LASTEXITCODE = 0
}
function dotnet {
    $global:LASTEXITCODE = 0
    if ($args[0] -eq 'test') {
        $null = New-Item -ItemType Directory -Path $args[-1]
        Set-Content (Join-Path $args[-1] 'example.trx') '<TestRun><ResultSummary><Counters passed="1"/></ResultSummary></TestRun>'
    }
}
Set-Content (Join-Path $root 'example.csproj') 'fixture'
Set-Content (Join-Path $root 'pom.xml') 'fixture'
& $scriptPath -ReportDirectory $out
if (!(Test-Path (Join-Path $out 'maven.json')) -or !(Get-ChildItem -Path $out -Recurse -Filter '*.trx')) { throw 'Missing tool results' }
