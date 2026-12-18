#Requires -Version 7
[CmdletBinding()]
param(
    [string]$ProjectRoot = (Get-Location).Path,
    [ValidatePattern('^WI-[0-9]{3,}$')][string]$Id,
    [switch]$RequireCI
)
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot/modules/Workflow.psm1" -Force
$kit = Split-Path -Parent $PSScriptRoot
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
$checks = [ordered]@{}
foreach ($tool in 'git', 'python', 'docker', 'gh') {
    $checks[$tool] = if (Get-Command $tool -CommandType Application -ErrorAction SilentlyContinue) { 'ok' }
    elseif ($tool -in 'docker', 'gh') { 'optional tool unavailable' } else { 'error' }
}
if ($checks.python -eq 'ok') {
    & python -I -B -c 'import sys; sys.exit(sys.version_info < (3,10))'
    if ($LASTEXITCODE) { $checks.python = 'error' }
}
try {
    $package = Get-WorkflowPackageIdentity $kit
    $definition = Get-WorkflowDefinition $kit
    Assert-WorkflowProjectPin $kit $root $package
    $checks.configuration = if ($kit -ne $root -and !(Test-Path "$root/software-workflow.json")) { 'unpinned' } else { 'ok' }
} catch { $checks.configuration = 'error' }
if (!(Test-Path -LiteralPath "$root/records/project-charter.md")) { $checks.charter = 'error' }
if (!$Id) { $checks.evidence = 'select -Id to verify a run' }
else {
    try {
        $work = Join-Path $root "records/$Id"
        $run = Join-Path $work 'ai-workflow'
        $state = Get-Content -LiteralPath "$run/state.json" -Raw | ConvertFrom-Json
        Assert-WorkflowState $state $definition.plan $Id $definition.hash $package
        Assert-RequirementsBaseline $state $work
        Assert-WorkflowEvidence $state $run
        $impl = Get-StageState $state 'software-implementation'
        if ($impl.status -eq 'completed' -and $impl.result.candidateId -cne (Get-WorkflowCandidate $root).id) { throw 'Stale candidate' }
        $checks.evidence = if ($state.stages.status -contains 'blocked') { 'error' }
        elseif ($state.stages.status -ne 'completed') { 'incomplete' } else { 'ok' }
    } catch { $checks.evidence = 'error' }
}
$ci = 'unknown'
$sha = $null
if ($checks.git -eq 'ok' -and (Test-Path "$root/.git")) {
    $sha = git -C $root rev-parse -q --verify HEAD
    if ($sha -cmatch '^[a-f0-9]{40}$' -and (Test-Path "$root/.workflow-evidence/ci/$sha")) {
        try {
            $latest = Get-ChildItem -Directory -LiteralPath "$root/.workflow-evidence/ci/$sha" | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
            if ($latest -and (Test-Path "$($latest.FullName)/result.json")) {
                $data = Get-Content "$($latest.FullName)/result.json" -Raw | ConvertFrom-Json
                if ($data.revision -cne $sha -or !$data.runs.Count) { throw 'Invalid receipt' }
                $ci = 'passed'
                foreach ($name in 'devsecops.yml', 'workflow-checks.yml') {
                    if (!(Test-Path "$root/.github/workflows/$name")) { continue }
                    if ($data.runs.workflow -cnotcontains $name) { throw 'Missing workflow' }
                }
                foreach ($row in $data.runs) {
                    if ($row.revision -cne $sha -or $row.state -ne 'passed' -or $row.conclusion -ne 'success') { $ci = 'blocked' }
                }
                if ($data.state -ne 'passed') { $ci = 'blocked' }
            }
        } catch { $ci = 'invalid' }
    }
}
$checks.ci = if ($ci -eq 'passed') { 'ok' } elseif ($RequireCI -or $ci -ne 'unknown') { 'error' } else { 'unknown' }
$healthy = $checks.Values -notcontains 'error'
[ordered]@{ healthy = $healthy; checks = $checks; revision = $sha; ci = $ci; releaseAuthorized = $false } | ConvertTo-Json
if (!$healthy) { exit 1 }
