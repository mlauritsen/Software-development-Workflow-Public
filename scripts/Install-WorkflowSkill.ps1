[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$WorkflowRoot,
    [string]$UserHome,
    [string]$CodexHome
)

$ErrorActionPreference = 'Stop'
if (-not $WorkflowRoot) { $WorkflowRoot = Split-Path -Parent $PSScriptRoot }
if (-not $UserHome) {
    $UserHome = $env:USERPROFILE
    if (-not $UserHome) { $UserHome = [Environment]::GetFolderPath('UserProfile') }
    if (-not $UserHome) { throw 'User profile is unavailable; supply UserHome explicitly.' }
}
. (Join-Path $PSScriptRoot 'Workflow.Common.ps1')
$workflow = (Resolve-Path -LiteralPath $WorkflowRoot).Path
$userProfileRoot = (Resolve-Path -LiteralPath $UserHome).Path
if (-not $CodexHome) {
    if (-not $PSBoundParameters.ContainsKey('UserHome') -and $env:CODEX_HOME) { $CodexHome = $env:CODEX_HOME }
    else { $CodexHome = Join-Path $userProfileRoot '.codex' }
}
$codexRoot = [IO.Path]::GetFullPath($CodexHome)
$skillDirectory = Join-Path $userProfileRoot '.agents/skills/software-development-workflow'
$source = Join-Path $workflow 'skills/software-development-workflow'
$identity = Get-WorkflowPackageIdentity $workflow
$null = & (Join-Path $workflow 'scripts/Invoke-AIWorkflow.ps1') -Action Validate -WorkflowRoot $workflow
$locationPath = Join-Path $skillDirectory 'workflow-location.json'
if (Test-Path -LiteralPath $skillDirectory) {
    if (Test-Path -LiteralPath $locationPath -PathType Leaf) {
        $existing = [IO.File]::ReadAllText($locationPath) | ConvertFrom-Json
        if ($existing.schemaVersion -ne 1 -or $existing.managedBy -cne 'software-development-workflow') { throw 'Existing skill is not managed by this installer; refusing replacement.' }
    } elseif (@(Get-ChildItem -LiteralPath $skillDirectory -Force).Count -gt 0) {
        throw 'An unrelated skill already occupies the install directory; refusing replacement.'
    }
}
$instructionsPath = Join-Path $codexRoot 'AGENTS.md'
$override = Join-Path $codexRoot 'AGENTS.override.md'
if ((Test-Path -LiteralPath $override -PathType Leaf) -and -not [string]::IsNullOrWhiteSpace([IO.File]::ReadAllText($override))) { $instructionsPath = $override }
$before = ''
if (Test-Path -LiteralPath $instructionsPath) { $before = [IO.File]::ReadAllText($instructionsPath) }
$block = [IO.File]::ReadAllText((Join-Path $source 'assets/global-instructions.md')).TrimEnd()
$startMarker = '<!-- software-development-workflow:start -->'
$endMarker = '<!-- software-development-workflow:end -->'
$start = $before.IndexOf($startMarker, [StringComparison]::Ordinal)
$end = $before.IndexOf($endMarker, [StringComparison]::Ordinal)
if (($start -lt 0) -ne ($end -lt 0) -or ($start -ge 0 -and $end -lt $start)) { throw 'Malformed managed instruction markers; refusing to edit user instructions.' }
if ($start -ge 0) {
    if ($before.IndexOf($startMarker, $start + $startMarker.Length, [StringComparison]::Ordinal) -ge 0 -or $before.IndexOf($endMarker, $end + $endMarker.Length, [StringComparison]::Ordinal) -ge 0) { throw 'Duplicate managed markers; review user instructions before updating.' }
    $after = $before.Substring(0, $start) + $block + $before.Substring($end + $endMarker.Length)
} elseif ($before.Length -gt 0) {
    $after = $before + "`n`n" + $block + "`n"
} else { $after = $block + "`n" }
$location = [ordered]@{ schemaVersion = 1; managedBy = 'software-development-workflow'; workflowRoot = $workflow; workflowVersion = $identity.version }
$managed = [ordered]@{
    'SKILL.md' = [IO.File]::ReadAllText((Join-Path $source 'SKILL.md'))
    'agents/openai.yaml' = [IO.File]::ReadAllText((Join-Path $source 'agents/openai.yaml'))
    'workflow-location.json' = ($location | ConvertTo-Json)
}
$changes = @()
foreach ($relative in $managed.Keys) {
    $target = Join-Path $skillDirectory $relative
    if (-not (Test-Path -LiteralPath $target) -or [IO.File]::ReadAllText($target) -cne $managed[$relative]) { $changes += $target }
}
if ($before -cne $after) { $changes += $instructionsPath }
if ($changes.Count -eq 0) {
    [ordered]@{ installed = $true; changedFiles = @(); skillPath = $skillDirectory; globalInstructionsPath = $instructionsPath; workflowRoot = $workflow } | ConvertTo-Json
    return
}
if (-not $PSCmdlet.ShouldProcess(($changes -join ', '), 'Register the shared software workflow for this user; preserve unrelated instructions and back up changed existing files')) { return }
$backupId = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ') + '-' + [Guid]::NewGuid().ToString('N')
foreach ($target in $changes) {
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force
    if (Test-Path -LiteralPath $target) { Copy-Item -LiteralPath $target -Destination ($target + '.software-workflow-' + $backupId + '.bak') }
}
foreach ($relative in $managed.Keys) {
    $target = Join-Path $skillDirectory $relative
    if ($changes -contains $target) { [IO.File]::WriteAllText($target, $managed[$relative], (New-Object Text.UTF8Encoding($false))) }
}
if ($changes -contains $instructionsPath) { [IO.File]::WriteAllText($instructionsPath, $after, (New-Object Text.UTF8Encoding($false))) }
[ordered]@{ installed = $true; changedFiles = $changes; skillPath = $skillDirectory; globalInstructionsPath = $instructionsPath; workflowRoot = $workflow; restartHint = 'Reload VS Code or start a new Codex session if the skill is not listed yet.' } | ConvertTo-Json
