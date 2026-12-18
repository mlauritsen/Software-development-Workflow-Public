$ErrorActionPreference = 'Stop'
$tool = Join-Path $PSScriptRoot '../scripts/Set-WorkflowBranchProtection.ps1'
$fixture = @{ posts = 0; saved = $null; deny = $false; repo = 'fixture/repo' }
function gh {
    $global:LASTEXITCODE = 0
    if ($fixture.deny) { $global:LASTEXITCODE = 1; return }
    switch -Wildcard ($args -join ' ') {
        'api --hostname github.com repos/fixture/repo' {
            @{full_name = $fixture.repo; default_branch = 'main' } | ConvertTo-Json
        }
        'api --hostname github.com repos/fixture/repo/rulesets?includes_parents=*' {
            if ($fixture.saved) { '[{"id":42,"name":"Software workflow - main"}]' }
            else { '[]' }
        }
        'api --hostname github.com --method POST repos/fixture/repo/rulesets --input -' {
            $fixture.posts++
            $fixture.saved = ($input -join "`n") | ConvertFrom-Json
            $fixture.saved | Add-Member -NotePropertyName id -NotePropertyValue 42
            '{"id":42}'
        }
        'api --hostname github.com repos/fixture/repo/rulesets/42' {
            $fixture.saved | ConvertTo-Json -Depth 12
        }
        default { throw "Unexpected operation $args" }
    }
}
function Assert-Refused([string]$Pattern) {
    try { & $tool -Repository fixture/repo -Action Apply }
    catch { if ($_.Exception.Message -match $Pattern) { return }; throw }
    throw 'Incomplete protection accepted.'
}
$plan = & $tool -Repository fixture/repo -Action Plan | ConvertFrom-Json
$checks = $plan.rules[-1].parameters.required_status_checks
if ($checks.Count -ne 13 -or $checks.context -cnotcontains 'security') { throw 'Incomplete check list.' }
& $tool -Repository fixture/repo -Action Apply -WhatIf
if ($fixture.posts) { throw 'Preview mutated rules.' }
$fixture.deny = $true
Assert-Refused 'Cannot verify'
$fixture.deny = $false
$fixture.repo = 'other/repo'
Assert-Refused 'specified repository'
$fixture.repo = 'fixture/repo'
& $tool -Repository fixture/repo -Action Apply
& $tool -Repository fixture/repo -Action Apply
& $tool -Repository fixture/repo -Action Verify
$fixture.saved.rules[2].parameters.require_last_push_approval = 'false'
Assert-Refused 'review'
$fixture.saved.rules[2].parameters.require_last_push_approval = $true
$fixture.saved.enforcement = 'evaluate'
Assert-Refused 'inactive'
$fixture.saved.enforcement = 'active'
$fixture.saved.bypass_actors = @(@{actor_id = 5 })
Assert-Refused 'bypass'
$fixture.saved.bypass_actors = @()
$fixture.saved.rules[2].parameters.required_approving_review_count = 0
Assert-Refused 'review'
$fixture.saved.rules[2].parameters.required_approving_review_count = 1
$fixture.saved.rules[3].parameters.required_status_checks[0].integration_id = 99
Assert-Refused 'security'
if ($fixture.posts -ne 1) { throw 'Unexpected ruleset write.' }

# Exercise actual hook input from Git, including multi-ref pushes and deletion.
$temp = Join-Path ([IO.Path]::GetTempPath()) ('workflow-guard-' + [Guid]::NewGuid().ToString('N'))
$local = Join-Path $temp 'local'
$remote = Join-Path $temp 'remote.git'
function Invoke-FixtureGit {
    & git @args
    if ($LASTEXITCODE) { throw 'Fixture Git operation failed.' }
}
Invoke-FixtureGit init -q --bare $remote
Invoke-FixtureGit init -q $local
Invoke-FixtureGit -C $local -c user.name=Fixture -c user.email=fixture@example.invalid commit -q --allow-empty -m baseline
Invoke-FixtureGit -C $local push -q $remote HEAD:refs/heads/main
Invoke-FixtureGit -C $local -c user.name=Fixture -c user.email=fixture@example.invalid commit -q --allow-empty -m candidate
[IO.File]::WriteAllText((Join-Path $local 'check.ps1'), 'exit 0')
$install = Join-Path $PSScriptRoot '../scripts/Install-CommitPolicy.ps1'
& $install -ProjectRoot $local -CheckScript check.ps1 -ProtectMain
& $install -ProjectRoot $local -CheckScript check.ps1 -ProtectMain
$verify = @{ ProjectRoot = $local; CheckScript = 'check.ps1'; ProtectMain = $true; VerifyOnly = $true }
& $install @verify
Invoke-FixtureGit -C $local config core.hooksPath ignored
try { & $install @verify; throw 'Redirect accepted.' }
catch { if ($_ -notlike '*Existing core.hooksPath*') { throw } }
Invoke-FixtureGit -C $local config --unset core.hooksPath
Invoke-FixtureGit -C $local push -q $remote HEAD:refs/heads/review
foreach ($spec in 'HEAD:refs/heads/main', ':refs/heads/main', '+HEAD:refs/heads/main') {
    $message = & git -C $local push $remote $spec HEAD:refs/heads/another 2>&1
    if (!$LASTEXITCODE -or "$message" -notmatch 'Direct updates to main are blocked') { throw 'Guard failed.' }
}
if ((git -C $remote rev-parse main) -ne (git -C $local rev-parse HEAD^) -or (git -C $remote branch --list another)) {
    throw 'Rejected push changed the remote.'
}
[IO.File]::WriteAllText((Join-Path $local '.git/hooks/pre-push'), 'custom')
try { & $install -ProjectRoot $local -CheckScript check.ps1 -ProtectMain; throw 'Custom hook replaced.' }
catch { if ($_ -notlike '*Refusing to replace*') { throw } }
try { & $install @verify; throw 'Changed hook accepted.' }
catch { if ($_ -notlike '*changed hook*pre-push*') { throw } }
Write-Output 'Branch protection tests passed.'
