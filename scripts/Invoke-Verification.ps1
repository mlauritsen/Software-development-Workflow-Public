[CmdletBinding()]
param(
    [string]$RepositoryRoot,
    [string]$ReportPath,
    [string]$SourceRevision = $env:GITHUB_SHA
)

$ErrorActionPreference = 'Stop'
if (-not $RepositoryRoot) { $RepositoryRoot = Split-Path -Parent $PSScriptRoot }
$root = (Resolve-Path -LiteralPath $RepositoryRoot).Path
if (-not $ReportPath) {
    $name = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ') + '-' + [Guid]::NewGuid().ToString('N') + '.json'
    $ReportPath = Join-Path $root ".workflow-evidence/$name"
}
$reportFile = [System.IO.Path]::GetFullPath($ReportPath)
if (Test-Path -LiteralPath $reportFile) { throw "Refusing to overwrite verification evidence: $reportFile" }
$null = New-Item -ItemType Directory -Path (Split-Path -Parent $reportFile) -Force
$shell = (Get-Process -Id $PID).Path
$startedAt = [DateTime]::UtcNow
$sourceFiles = @(Get-ChildItem -LiteralPath $root -File -Force | Where-Object { $_.Extension -eq '.md' -or $_.Name -in @('.gitignore', '.gitattributes', 'requirements-robot.txt', 'workflow-package.json') })
foreach ($directory in @('scripts', 'tests', 'docs', 'templates', 'examples', 'records', '.github', 'roles', 'skills', 'third_party')) {
    $path = Join-Path $root $directory
    if (Test-Path -LiteralPath $path -PathType Container) {
        $sourceFiles += @(Get-ChildItem -LiteralPath $path -File -Recurse -Force | Where-Object { $_.Name -ne 'workflow.lock' -and $_.Extension -ne '.tmp' })
    }
}
$hashes = @($sourceFiles | Sort-Object FullName | ForEach-Object {
    [ordered]@{
        path = $_.FullName.Substring($root.Length).TrimStart([char[]]@('/', '\')).Replace('\', '/')
        sha256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
    }
})
$results = @()
foreach ($relative in @('scripts/Test-Workflow.ps1', 'tests/Test-Automation.ps1')) {
    $checkStartedAt = [DateTime]::UtcNow
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $root $relative), '-RepositoryRoot', $root)
    try {
        $ErrorActionPreference = 'Continue'
        $output = @(& $shell @arguments 2>&1 | ForEach-Object { "$_" })
        $code = $LASTEXITCODE
        if ($null -eq $code) { $code = 1 }
    } catch {
        $output = @($_.Exception.Message)
        $code = 1
    } finally {
        $ErrorActionPreference = 'Stop'
    }
    $results += [ordered]@{
        check = $relative
        executable = $shell
        arguments = $arguments
        startedAtUtc = $checkStartedAt.ToString('o')
        durationMs = [math]::Round(([DateTime]::UtcNow - $checkStartedAt).TotalMilliseconds)
        exitCode = $code
        output = $output
    }
    Write-Output "$relative : exit $code"
    $output | Write-Output
}
$passed = @($results | Where-Object { $_.exitCode -ne 0 }).Count -eq 0
$report = [ordered]@{
    schemaVersion = 1
    startedAtUtc = $startedAt.ToString('o')
    completedAtUtc = [DateTime]::UtcNow.ToString('o')
    sourceRevision = $SourceRevision
    sourceFiles = $hashes
    powershellVersion = $PSVersionTable.PSVersion.ToString()
    platform = [Environment]::OSVersion.ToString()
    passed = $passed
    checks = $results
    scope = 'Workflow kit structure and automation behavior; no application tests or approvals.'
}
$json = $report | ConvertTo-Json -Depth 8
$stream = [System.IO.File]::Open($reportFile, [System.IO.FileMode]::CreateNew)
try {
    $bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($json)
    $stream.Write($bytes, 0, $bytes.Length)
} finally { $stream.Dispose() }
Write-Output "Evidence: $reportFile"
if (-not $passed) { exit 1 }
exit 0
