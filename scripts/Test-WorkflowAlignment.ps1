[CmdletBinding()]
param([string]$UserHome = $env:USERPROFILE, [string]$DefaultRef = 'origin/main')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $UserHome '.agents/skills/software-development-workflow'
$installed = Get-Content -LiteralPath (Join-Path $dir 'workflow-location.json') -Raw | ConvertFrom-Json
$version = (Get-Content (Join-Path $root 'workflow-package.json') -Raw | ConvertFrom-Json).version
if ($DefaultRef -notmatch '^[a-zA-Z0-9_][a-zA-Z0-9_./-]*$') { throw 'Invalid default ref.' }
$manifest = & git -C $root show "${DefaultRef}:workflow-package.json"
if ($LASTEXITCODE) { throw 'Fetch the default branch first.' }
$remote = ($manifest -join "`n" | ConvertFrom-Json).version
$matched = $installed.workflowVersion -ceq $version -and $installed.workflowRoot -eq $root
foreach ($name in 'SKILL.md', 'agents/openai.yaml') {
    $matched = $matched -and [IO.File]::ReadAllText((Join-Path $dir $name)) -ceq [IO.File]::ReadAllText((Join-Path $root "skills/software-development-workflow/$name"))
}
& git -C $root diff --quiet $DefaultRef HEAD -- scripts roles skills templates .github/workflows workflow-package.json
$aligned = $LASTEXITCODE -eq 0 -and $remote -ceq $version
[ordered]@{ version = $version; installed = $matched; defaultVersion = $remote; aligned = $aligned } | ConvertTo-Json
if (!$matched -or !$aligned) { exit 1 }
