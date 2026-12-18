[CmdletBinding()]
param([Parameter(Mandatory)][string]$ReportDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$reports = [IO.Path]::GetFullPath($ReportDirectory)
$null = New-Item -ItemType Directory -Path $reports -Force
function Invoke-StackCheck([string]$Tool, [string[]]$Arguments) {
    & $Tool @Arguments
    if ($LASTEXITCODE) { throw "$Tool $($Arguments[0]) failed." }
}
Push-Location $root
try {
    if (Test-Path 'go.mod') {
        Invoke-StackCheck go @('mod', 'verify')
        $sources = @(Get-ChildItem -File -Recurse -Filter '*.go' | Where-Object { $_.FullName -notmatch '[/\\]vendor[/\\]' })
        if (!$sources.Count) { throw 'Missing Go sources.' }
        foreach ($source in $sources) {
            if (Invoke-StackCheck gofmt @('-l', $source.FullName)) { throw 'Go formatting required.' }
        }
        Invoke-StackCheck go @('vet', '-mod=readonly', './...')
        Invoke-StackCheck go @('build', '-mod=readonly', './...')
        $events = @(Invoke-StackCheck go @('test', '-json', '-mod=readonly', './...'))
        [IO.File]::WriteAllLines((Join-Path $reports 'go.jsonl'), [string[]]$events)
        if (!@($events | ForEach-Object { $_ | ConvertFrom-Json } | Where-Object { $_.Test -and $_.Action -eq 'pass' }).Count) { throw 'Missing passing Go tests.' }
    }
    if (Test-Path 'pom.xml') {
        Invoke-StackCheck mvn @('-B', '-ntp', '-DfailIfNoTests=true', 'clean', 'spotless:check', 'checkstyle:check', 'verify')
        $results = @(Get-ChildItem -Recurse -File -Filter 'TEST-*.xml' | Where-Object { $_.Directory.Name -eq 'surefire-reports' })
        $total = 0
        foreach ($file in $results) {
            [xml]$xml = Get-Content -LiteralPath $file.FullName -Raw
            $total += $xml.SelectNodes('/testsuite/testcase[not(skipped or failure or error)]').Count
        }
        if (!$total) { throw 'Missing passing Maven tests.' }
        [IO.File]::WriteAllText((Join-Path $reports 'maven.json'), (@{ passedTests = $total } | ConvertTo-Json))
    }
    $projects = @(Get-ChildItem -File | Where-Object { $_.Extension -in '.sln', '.slnx' })
    if (!$projects.Count) { $projects = @(Get-ChildItem -File -Filter '*.csproj') }
    if ($projects.Count -gt 1) { throw 'Choose one .NET entry point in the project adapter.' }
    if ($projects.Count) {
        $entry = $projects[0].FullName
        $out = Join-Path $reports ('dotnet-' + [Guid]::NewGuid().ToString('N'))
        Invoke-StackCheck dotnet @('restore', $entry, '--locked-mode')
        Invoke-StackCheck dotnet @('format', $entry, '--no-restore', '--verify-no-changes')
        Invoke-StackCheck dotnet @('build', $entry, '--no-restore', '-warnaserror')
        Invoke-StackCheck dotnet @('test', $entry, '--no-build', '--logger', 'trx', '--results-directory', $out)
        $count = 0
        foreach ($file in Get-ChildItem -LiteralPath $out -Filter '*.trx' -File -Recurse) {
            [xml]$xml = Get-Content -LiteralPath $file.FullName -Raw
            $count += [int]$xml.TestRun.ResultSummary.Counters.passed
        }
        if (!$count) { throw 'Missing passing .NET tests.' }
    }
} finally { Pop-Location }
