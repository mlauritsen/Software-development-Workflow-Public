[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Local')]
param(
    [Parameter(Mandatory)][string]$ProjectRoot,
    [Parameter(Mandatory, ParameterSetName = 'Local')][string]$Report,
    [Parameter(Mandatory, ParameterSetName = 'Hosted')][switch]$Watch,
    [Parameter(ParameterSetName = 'Hosted')][ValidateRange(1, 120)][int]$Attempts = 30,
    [Parameter(ParameterSetName = 'Local')][switch]$Reconcile,
    [Parameter(ParameterSetName = 'Local')][switch]$ArchiveClosed,
    [Parameter(ParameterSetName = 'Local')][switch]$SuccessfulRun,
    [Parameter(Mandatory)][ValidatePattern('^[a-f0-9]{40}$')][string]$Revision
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
if ($Watch) {
    Push-Location -LiteralPath $root
    try {
        $run = & (Join-Path $PSScriptRoot 'Watch-ProjectCI.ps1') -Revision $Revision -Workflows devsecops.yml -Attempts $Attempts | ConvertFrom-Json
        if ($run.state -notin 'passed', 'blocked' -or $run.runId -notmatch '^[1-9][0-9]*$' -or $run.attempt -notmatch '^[1-9][0-9]*$') {
            throw 'No completed scan for this revision.'
        }
        if (!$PSCmdlet.ShouldProcess($run.url, 'Download the exact scan artifact')) { return }
        $dest = Join-Path $root ('.workflow-evidence/import-' + [Guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $dest
        & gh run download $run.runId --name "security-$Revision-$($run.attempt)" --dir $dest
        if ($LASTEXITCODE) { throw 'Scan artifact download failed.' }
        $Report = Join-Path $dest 'security-report.json'
        if ((Get-Item -LiteralPath $Report -Force).LinkType) { throw 'Expected a regular report.' }
    } finally { Pop-Location }
}
$scan = Get-Content -LiteralPath $Report -Raw -Encoding UTF8 | ConvertFrom-Json
if ($scan.schemaVersion -ne 1 -or $scan.scannedRevision -cne $Revision -or $scan.findings -isnot [array]) { throw 'Invalid scan or unexpected revision.' }
$records = Join-Path $root 'records'
if ((Get-Item -LiteralPath $records -Force).LinkType) { throw 'Use a local records directory.' }
if ($Reconcile -and (& git -C $root rev-parse HEAD) -cne $Revision) { throw 'Stale scan. Checkout changed.' }
$archive = Join-Path $root '.workflow-evidence/remediation'
foreach ($parent in (Join-Path $root '.workflow-evidence'), $archive) {
    if ((Test-Path -LiteralPath $parent) -and (Get-Item -Force -LiteralPath $parent).LinkType) { throw 'Unsafe archive path.' }
}
function Test-DraftFolder($Path) {
    $expected = @('finding.json', 'scan-history.jsonl', 'requirements.md', 'release.md', 'verification.md', 'risk-register.md', 'work-item.md')
    if ((Get-Item -LiteralPath $Path -Force).LinkType) { return $false }
    $files = @(Get-ChildItem -LiteralPath $Path -Force)
    return !$($files | Where-Object { $_.LinkType -or $_.PSIsContainer }) -and !(Compare-Object $expected $files.Name -CaseSensitive)
}
$items = @{}
foreach ($finding in $scan.findings) {
    $key = $finding.fingerprint
    if ($key -isnot [string] -or $key -cnotmatch '^[a-f0-9]{64}$' -or $finding.check -cnotin 'secrets', 'sast', 'dependencies', 'licenses', 'iac', 'image' -or $finding.excepted -isnot [bool]) { throw 'Invalid scan finding.' }
    if ($finding.excepted) { continue }
    $id = 'WI-' + [Convert]::ToInt64($key.Substring(0, 14), 16).ToString('D3')
    $folder = Join-Path $records $id
    if ($items.ContainsKey($id) -and $items[$id].fingerprint -cne $key) { throw "ID collision at $id." }
    $priorFolder = Join-Path $archive $id
    if ($Reconcile -and (Test-Path -LiteralPath $priorFolder)) {
        if ((Test-Path -LiteralPath $folder) -or !(Test-DraftFolder $priorFolder)) { throw 'Archive collision or unexpected contents.' }
        $old = Get-Content -LiteralPath (Join-Path $priorFolder 'finding.json') -Raw | ConvertFrom-Json
        $lastEvent = Get-Content -LiteralPath (Join-Path $priorFolder 'scan-history.jsonl') -Tail 1 | ConvertFrom-Json
        if ($old.fingerprint -cne $key -or $lastEvent.state -cne 'closed' -or $lastEvent.revision -cnotmatch '^[a-f0-9]{40}$') { throw 'Archived identity mismatch.' }
        & git -C $root merge-base --is-ancestor $lastEvent.revision $Revision
        if ($LASTEXITCODE -or $lastEvent.revision -ceq $Revision) { throw 'Unrelated or stale recurrence.' }
        if (!$PSCmdlet.ShouldProcess($id, 'Restore archived remediation')) { continue }
        [IO.Directory]::Move($priorFolder, $folder)
    }
    if (Test-Path -LiteralPath $folder) {
        $saved = Join-Path $folder 'finding.json'
        if ((Get-Item -LiteralPath $folder -Force).LinkType) { throw 'Unsafe finding directory.' }
        if (!(Test-Path -LiteralPath $saved -PathType Leaf) -or (Get-Content -LiteralPath $saved -Raw | ConvertFrom-Json).fingerprint -cne $key) { throw "Existing work item conflicts with $id." }
        continue
    }
    $items[$id] = $finding
}
foreach ($id in $items.Keys) {
    if (!$PSCmdlet.ShouldProcess($id, 'Create draft remediation bundle')) { continue }
    $item = $items[$id]
    $title = "Verify and resolve $($item.check) finding"
    $null = & (Join-Path $PSScriptRoot 'New-WorkItem.ps1') -ProjectRoot $root -Id $id -Title $title
    $folder = Join-Path $records $id
    $data = [ordered]@{ fingerprint = $item.fingerprint; revision = $Revision; check = $item.check }
    [IO.File]::WriteAllText((Join-Path $folder 'finding.json'), ($data | ConvertTo-Json))
    $requirements = Join-Path $folder 'requirements.md'
    $row = "| REQ-001 | Scan $Revision finding $($item.fingerprint) | Resolve and independently verify the finding by rerunning the original $($item.check) check. |"
    [IO.File]::WriteAllText($requirements, ([IO.File]::ReadAllText($requirements) -replace '(?m)^\| REQ-001 .+$', $row))
    Write-Output "Registered $id"
}
if ($Watch -and $run.state -ne 'passed') { throw 'CI blocked. Review the scan and remediation records.' }

if (!$Reconcile) { return }
$clean = $SuccessfulRun -and $scan.passed -is [bool] -and $scan.passed -and
    $scan.errors -is [pscustomobject] -and !@($scan.errors.PSObject.Properties).Count -and
    $scan.exceptions -is [array] -and !$scan.exceptions.Count -and !$scan.findings.Count
foreach ($check in 'secrets', 'sast', 'dependencies', 'licenses', 'iac', 'sbom') {
    if ($scan.checks.$check -cne 'passed') { $clean = $false }
}
foreach ($folder in Get-ChildItem -LiteralPath $records -Directory -Filter 'WI-*') {
    if ($folder.LinkType) { continue }
    $path = Join-Path $folder.FullName 'finding.json'
    if (!(Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path -Force).LinkType) { continue }
    $original = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
    if ($original.revision -cnotmatch '^[a-f0-9]{40}$' -or $original.fingerprint -cnotmatch '^[a-f0-9]{64}$') { throw 'Invalid finding record.' }
    $history = Join-Path $folder.FullName 'scan-history.jsonl'
    $state = 'open'
    $prior = $original.revision
    if (Test-Path -LiteralPath $history) {
        if ((Get-Item -LiteralPath $history -Force).LinkType) { throw 'Invalid history path.' }
        $last = Get-Content -LiteralPath $history -Tail 1 | ConvertFrom-Json
        $state = $last.state
        $prior = $last.revision
    }
    if ($prior -ceq $Revision -or $prior -cnotmatch '^[a-f0-9]{40}$') { continue }
    & git -C $root merge-base --is-ancestor $prior $Revision
    if ($LASTEXITCODE) { continue }
    $seen = @($scan.findings | Where-Object { $_.fingerprint -ceq $original.fingerprint -and !$_.excepted }).Count
    if ($seen -and $state -eq 'closed') { $next = 'open' }
    elseif ($clean -and $state -eq 'open' -and $scan.checks.($original.check) -ceq 'passed') { $next = 'closed' }
    else { continue }
    if (!$PSCmdlet.ShouldProcess($folder.Name, "Record $next")) { continue }
    $event = @{ state = $next; revision = $Revision; reportSHA256 = (Get-FileHash -LiteralPath $Report).Hash }
    [IO.File]::AppendAllText($history, ($event | ConvertTo-Json -Compress) + "`n")
    Write-Output "$($folder.Name) $next"
}

if ($ArchiveClosed -and $clean) {
    foreach ($folder in Get-ChildItem -LiteralPath $records -Directory -Filter 'WI-*') {
        if ($folder.Name -cnotmatch '^WI-[0-9]+$' -or !(Test-DraftFolder $folder.FullName)) { continue }
        $original = Get-Content (Join-Path $folder.FullName 'finding.json') -Raw | ConvertFrom-Json
        $last = Get-Content (Join-Path $folder.FullName 'scan-history.jsonl') -Tail 1 | ConvertFrom-Json
        if ($last.state -cne 'closed' -or $last.revision -cnotmatch '^[a-f0-9]{40}$' -or
            $last.reportSHA256 -cnotmatch '^[A-F0-9]{64}$' -or $original.fingerprint -cnotmatch '^[a-f0-9]{64}$' -or
            $folder.Name -cne ('WI-' + [Convert]::ToInt64($original.fingerprint.Substring(0, 14), 16).ToString('D3')) -or
            $scan.checks.($original.check) -cne 'passed') { continue }
        $tracked = & git -C $root ls-files -- "records/$($folder.Name)"
        if ($LASTEXITCODE -or $tracked) { continue }
        & git -C $root merge-base --is-ancestor $last.revision $Revision
        if ($LASTEXITCODE -or (& git -C $root rev-parse HEAD) -cne $Revision) { continue }
        if ($PSCmdlet.ShouldProcess($folder.Name, 'Archive untracked closed remediation')) {
            $null = New-Item -ItemType Directory -Path $archive -Force
            [IO.Directory]::Move($folder.FullName, (Join-Path $archive $folder.Name))
        }
    }
}
