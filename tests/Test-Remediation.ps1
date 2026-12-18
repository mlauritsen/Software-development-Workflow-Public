$ErrorActionPreference = 'Stop'
$fixture = @{
    root = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString('N'))
    revision = 'a' * 40
    fingerprint = 'f' * 64
}
$null = New-Item -ItemType Directory -Path (Join-Path $fixture.root 'records') -Force
function gh {
    $global:LASTEXITCODE = 0
    if ($args[1] -eq 'list') {
        @{ databaseId = 123; headSha = $fixture.revision; status = 'completed'; conclusion = 'failure'; attempt = 2 } | ConvertTo-Json
    } elseif ($args[1] -eq 'download' -and $args[2] -eq 123 -and $args[4] -eq "security-$($fixture.revision)-2") {
        $data = @{ schemaVersion = 1; scannedRevision = $fixture.revision; findings = @(
            @{ fingerprint = $fixture.fingerprint; check = 'sast'; excepted = $false }
            @{ fingerprint = 'b' * 64; check = 'iac'; excepted = $true }
        ) }
        $data | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $args[-1] 'security-report.json')
    } else { throw 'Unexpected gh operation' }
}
foreach ($iteration in 1, 2) {
    try {
        & (Join-Path $PSScriptRoot '../scripts/Import-Remediation.ps1') -Watch -Attempts 1 -ProjectRoot $fixture.root -Revision $fixture.revision
        throw 'Blocked scan accepted'
    } catch { if ($_ -notlike '*CI blocked*') { throw } }
}
$items = @(Get-ChildItem (Join-Path $fixture.root 'records') -Directory)
if ($items.Count -ne 1) { throw 'Import did not deduplicate findings' }

$scriptPath = Join-Path $PSScriptRoot '../scripts/Import-Remediation.ps1'
$history = Join-Path $items[0].FullName 'scan-history.jsonl'
$report = Join-Path $fixture.root 'sample.json'
$sample = @{ schemaVersion = 1; passed = $true; errors = @{}; exceptions = @(); findings = @(); checks = @{} }
function git {
    $global:LASTEXITCODE = 0
    if ($args -contains 'rev-parse') { return $fixture.revision }
    if ($args -contains 'ls-files') { return }
    if ($args -notcontains 'merge-base') { throw 'Unexpected git operation' }
}
function Invoke-ScanFixture {
    $sample.scannedRevision = $fixture.revision
    $sample | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $report
    & $scriptPath -Report $report -ProjectRoot $fixture.root -Revision $fixture.revision -Reconcile -SuccessfulRun
}
$fixture.revision = 'b' * 40
Invoke-ScanFixture
if (Test-Path $history) { throw 'Partial scan closed finding' }
foreach ($name in 'sast', 'secrets', 'dependencies', 'licenses', 'iac', 'sbom') { $sample.checks[$name] = 'passed' }
Invoke-ScanFixture
Invoke-ScanFixture
$fixture.revision = 'c' * 40
$sample.findings = @(@{ fingerprint = $fixture.fingerprint; check = 'sast'; excepted = $false })
Invoke-ScanFixture
$events = @(Get-Content -LiteralPath $history | ForEach-Object { $_ | ConvertFrom-Json })
if ($events.Count -ne 2 -or $events[0].state -ne 'closed' -or $events[1].state -ne 'open') { throw 'Unexpected remediation history' }

$fixture.revision = 'd' * 40
$sample.scannedRevision = $fixture.revision
$sample.findings = @()
$sample | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $report
$export = Join-Path $PSScriptRoot '../scripts/Export-ScanReview.ps1'
$params = @{ ProjectRoot = $fixture.root; Report = $report; Revision = $fixture.revision; Ref = 'refs/heads/main'; DefaultBranch = 'main' }
$pr = & $export @params -Event pull_request -Outcome success
$failed = & $export @params -Event push -Outcome failure
$scheduled = & $export @params -Event schedule -Outcome success
if ($pr.changes.Count -or $failed.changes.Count -or $scheduled.changes.Count -ne 1 -or $scheduled.changes[0] -notmatch ' closed$') { throw 'Wrong closure authority' }

& $scriptPath -Report $report -ProjectRoot $fixture.root -Revision $fixture.revision -Reconcile -SuccessfulRun -ArchiveClosed
$archive = Join-Path $fixture.root ".workflow-evidence/remediation/$($items[0].Name)/scan-history.jsonl"
if ((Test-Path $history) -or !(Test-Path $archive)) { throw 'Archive missing' }
$fixture.revision = 'e' * 40
$sample.findings = @(@{ fingerprint = $fixture.fingerprint; check = 'sast'; excepted = $false })
Invoke-ScanFixture
if ((Test-Path $archive) -or (Get-Content $history -Tail 1 | ConvertFrom-Json).state -ne 'open' -or @(Get-Content $history).Count -ne 4) { throw 'Recurrence history lost' }
