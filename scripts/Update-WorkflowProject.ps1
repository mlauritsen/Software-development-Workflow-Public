#Requires -Version 7
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$ProjectRoot,
    [ValidateSet('Plan', 'Apply', 'Rollback')][string]$Action = 'Plan',
    [ValidatePattern('^[A-Fa-f0-9]{64}$')][string]$ExpectedPinHash,
    [ValidatePattern('^[A-Fa-f0-9]{64}$')][string]$TargetFingerprint,
    [ValidatePattern('^[a-f0-9]{32}$')][string]$BackupId
)
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot/modules/Workflow.psm1" -Force
$kit = Split-Path -Parent $PSScriptRoot
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
$pin = Join-Path $root 'software-workflow.json'
if ((Get-Item -LiteralPath $pin -Force).LinkType) { throw 'Expected local pin file.' }
$before = (Get-FileHash -LiteralPath $pin).Hash
$current = Get-Content -LiteralPath $pin -Raw | ConvertFrom-Json
if ($current.schemaVersion -ne 1 -or $current.packageFingerprint -notmatch '^[0-9a-f]{64}$') { throw 'Invalid pin.' }
$target = Get-WorkflowPackageIdentity $kit
$null = Get-WorkflowDefinition $kit
$active = @()
if (Test-Path "$root/records") {
    foreach ($item in Get-ChildItem -Directory -LiteralPath "$root/records" -Filter 'WI-*') {
        $stateFile = Join-Path $item.FullName 'ai-workflow/state.json'
        if (Test-Path -LiteralPath $stateFile) {
            $run = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
            if (!$run.stages.Count -or @($run.stages | Where-Object status -NE completed).Count) { $active += $item.Name }
        }
    }
}
if ($Action -eq 'Plan') {
    [ordered]@{ current = $current; pinHash = $before; target = $target; unfinished = $active } | ConvertTo-Json -Depth 8
    return
}
if ($before -ne $ExpectedPinHash) { throw 'Pin changed since review.' }
if ($active.Count) { throw "Finish existing runs before migration: $($active -join ', ')" }
$store = Join-Path $root '.workflow-evidence/upgrades'
foreach ($dir in (Split-Path $store -Parent), $store) {
    if ((Test-Path $dir) -and (Get-Item $dir -Force).LinkType) { throw 'Linked upgrade directory.' }
}
if ($Action -eq 'Apply') {
    if ($TargetFingerprint -ne $target.fingerprint) { throw 'Review target fingerprint.' }
    if ($current.packageFingerprint -eq $target.fingerprint -and $current.workflowRoot -eq $kit) { throw 'Already current.' }
    $current.workflowRoot = $kit
    $current.workflowVersion = $target.version
    $current.packageFingerprint = $target.fingerprint
    $bytes = [Text.Encoding]::UTF8.GetBytes(($current | ConvertTo-Json -Depth 12))
} else {
    if (!$BackupId) { throw 'Specify a backup ID.' }
    $metadata = Get-Content -LiteralPath "$store/$BackupId.json" -Raw | ConvertFrom-Json
    $original = "$store/$BackupId.pin"
    if ($metadata.after -ne $before -or (Get-FileHash $original).Hash -cne $metadata.before) { throw 'Backup or applied pin changed.' }
    $bytes = [IO.File]::ReadAllBytes($original)
}
if (!$PSCmdlet.ShouldProcess($pin, $Action)) { return }
$null = New-Item -ItemType Directory -Force -Path $store
$id = [guid]::NewGuid().ToString('N')
$temp = "$store/$id.tmp"
[IO.File]::WriteAllBytes($temp, $bytes)
$after = (Get-FileHash $temp).Hash
[IO.File]::WriteAllText("$store/$id.json", (@{ before = $before; after = $after } | ConvertTo-Json))
if ((Get-FileHash $pin).Hash -ne $before) { throw 'Pin changed during update.' }
[IO.File]::Replace($temp, $pin, "$store/$id.pin")
[ordered]@{ action = $Action; backupId = $id; pinHash = $after } | ConvertTo-Json
