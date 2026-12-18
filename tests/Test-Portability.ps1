[CmdletBinding()]
param([string]$CompareShell)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'scripts/Workflow.Common.ps1')
$parent = [IO.Path]::GetTempPath()
$work = Join-Path $parent ('workflow-eol-' + [Guid]::NewGuid().ToString('N'))
$source = Join-Path $work 'source'
$null = New-Item -Path $source -ItemType Directory
try {
    foreach ($item in 'AGENTS.md', '.gitattributes', 'requirements-robot.txt', 'workflow-package.json', 'scripts', 'templates', 'roles', 'skills', 'docs', 'third_party') {
        Copy-Item -LiteralPath (Join-Path $root $item) -Destination $source -Recurse
    }
    & git init --quiet $source
    if ($LASTEXITCODE) { throw 'Cannot create temporary Git repository.' }
    & git -C $source -c core.autocrlf=false add --force .
    if ($LASTEXITCODE) { throw 'Cannot index test package.' }
    $expected = Get-WorkflowPackageIdentity $root
    if ($CompareShell) {
        $cli = Join-Path $root 'scripts/Invoke-AIWorkflow.ps1'
        $other = & $CompareShell -NoProfile -ExecutionPolicy Bypass -File $cli -Action Diagnose -Id WI-001 | ConvertFrom-Json
        if ($LASTEXITCODE -or $other.currentPackage.fingerprint -cne $expected.fingerprint) { throw 'Cross-shell identity mismatch.' }
        $demo = & (Join-Path $root 'scripts/Start-WorkflowDemo.ps1') -ProjectRoot (New-Item -ItemType Directory -Path (Join-Path $work 'demo')).FullName | ConvertFrom-Json
        $otherStatus = & $CompareShell -NoProfile -ExecutionPolicy Bypass -File $cli -ProjectRoot $demo.projectRoot -Id WI-001 -Action Status | ConvertFrom-Json
        if ($LASTEXITCODE -or $otherStatus.runId -cne $demo.runId) { throw 'Cannot resume run across shells.' }
        Write-Output "PASS $CompareShell $($expected.fingerprint)"
    }
    foreach ($mode in 'true', 'false') {
        $target = Join-Path $work $mode
        $prefix = $target.Replace('\', '/') + '/'
        & git -C $source -c "core.autocrlf=$mode" checkout-index --all "--prefix=$prefix"
        if ($LASTEXITCODE) { throw 'Cannot check out test package.' }
        $actual = Get-WorkflowPackageIdentity $target
        if ($actual.fingerprint -cne $expected.fingerprint) { throw "Identity changed under core.autocrlf=$mode." }
        $null = & (Join-Path $target 'scripts/Invoke-AIWorkflow.ps1') -Action Validate
        Write-Output "PASS core.autocrlf=$mode $($actual.fingerprint)"
    }
} finally {
    $resolved = (Resolve-Path -LiteralPath $work).Path
    if ((Split-Path -Parent $resolved) -eq $parent.TrimEnd('\', '/') -and (Split-Path -Leaf $resolved) -cmatch '^workflow-eol-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
