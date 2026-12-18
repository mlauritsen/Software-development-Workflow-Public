function Assert-WorkItemId([string]$Id) {
    if ($Id -cnotmatch '\AWI-[0-9]{3,}\z') { throw 'Id must match WI- followed by at least three digits.' }
}

function Get-WorkflowFileHash([string]$Path) {
    # Windows PowerShell's Get-FileHash path pipeline is suppressed by inherited WhatIf.
    $stream = [IO.File]::OpenRead($Path)
    try { return (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash }
    finally { $stream.Dispose() }
}

function Resolve-WorkflowRoots([string]$WorkflowRoot, [string]$ProjectRoot, [string]$RepositoryRoot, [string]$DefaultRoot) {
    if ($RepositoryRoot -and ($WorkflowRoot -or $ProjectRoot)) {
        throw 'Use RepositoryRoot for legacy same-root operation, or WorkflowRoot/ProjectRoot; do not mix them.'
    }
    if ($RepositoryRoot) { $WorkflowRoot = $RepositoryRoot; $ProjectRoot = $RepositoryRoot }
    if (-not $WorkflowRoot) { $WorkflowRoot = $DefaultRoot }
    if (-not $ProjectRoot) { $ProjectRoot = $WorkflowRoot }
    [pscustomobject]@{
        WorkflowRoot = (Resolve-Path -LiteralPath $WorkflowRoot -ErrorAction Stop).Path
        ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot -ErrorAction Stop).Path
    }
}

function Get-WorkflowPackageIdentity([string]$WorkflowRoot) {
    # Match expanded FileInfo.FullName paths when Windows supplied an 8.3 alias.
    $WorkflowRoot = [IO.Path]::GetFullPath($WorkflowRoot)
    $manifestPath = Join-Path $WorkflowRoot 'workflow-package.json'
    $manifest = [IO.File]::ReadAllText($manifestPath) | ConvertFrom-Json
    if ($manifest.schemaVersion -ne 1 -or $manifest.name -cne 'software-development-workflow' -or $manifest.version -notmatch '^\d+\.\d+\.\d+$') {
        throw 'Invalid workflow package manifest.'
    }
    $files = @((Get-Item -LiteralPath $manifestPath))
    foreach ($name in @('AGENTS.md', 'requirements-robot.txt', '.gitattributes')) {
        $files += Get-Item -LiteralPath (Join-Path $WorkflowRoot $name) -Force -ErrorAction Stop
    }
    foreach ($directory in @('scripts', 'roles', 'templates', 'docs', 'skills', 'third_party')) {
        $files += @(Get-ChildItem -LiteralPath (Join-Path $WorkflowRoot $directory) -Recurse -File -Force -ErrorAction Stop)
    }
    $entries = @($files | ForEach-Object {
        $relative = $_.FullName.Substring($WorkflowRoot.Length).TrimStart([char[]]@('/', '\')).Replace('\', '/')
        [pscustomobject]@{ path = $relative; hash = (Get-WorkflowFileHash $_.FullName) }
    })
    # Windows PowerShell and PowerShell 7 use different linguistic sorting rules.
    [string[]]$lines = @($entries | ForEach-Object { $_.path + ':' + $_.hash })
    [Array]::Sort($lines, [StringComparer]::Ordinal)
    $text = $lines -join "`n"
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try { $fingerprint = ([BitConverter]::ToString($algorithm.ComputeHash([Text.Encoding]::UTF8.GetBytes($text)))).Replace('-', '') }
    finally { $algorithm.Dispose() }
    [pscustomobject]@{ name = $manifest.name; version = $manifest.version; fingerprint = $fingerprint }
}

function Assert-WorkflowProjectPin([string]$WorkflowRoot, [string]$ProjectRoot, $Identity) {
    $path = Join-Path $ProjectRoot 'software-workflow.json'
    if (-not (Test-Path -LiteralPath $path)) { return }
    $pin = [IO.File]::ReadAllText($path) | ConvertFrom-Json
    if (!$Identity) { $Identity = Get-WorkflowPackageIdentity $WorkflowRoot }
    if ($pin.schemaVersion -ne 1 -or $pin.workflowVersion -cne $identity.version -or $pin.packageFingerprint -cne $identity.fingerprint) {
        throw 'The pinned workflow package does not match this shared workflow. Restore the matching package or review an explicit project migration; no automatic upgrade was applied.'
    }
}

function Write-WorkflowJson([string]$Path, $Value) {
    [IO.File]::WriteAllText($Path, ($Value | ConvertTo-Json -Depth 12), (New-Object Text.UTF8Encoding($false)))
}
