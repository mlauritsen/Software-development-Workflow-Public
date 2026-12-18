[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ProjectRoot = (Get-Location).Path,
    [string]$CheckScript,
    [switch]$ProtectMain,
    [switch]$WithPublishHook,
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'modules/Commits.ps1')
. (Join-Path $PSScriptRoot 'Workflow.Common.ps1')
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
$kit = Split-Path -Parent $PSScriptRoot
if ((Invoke-PolicyGit $root @('rev-parse', '--is-inside-work-tree')) -ne 'true' -or
    (Invoke-PolicyGit $root @('rev-parse', '--show-prefix'))) { throw 'Specify the project Git root.' }
Assert-WorkflowProjectPin $kit $root
if (!$CheckScript -and $root -eq $kit) { $CheckScript = 'scripts/Invoke-CommitChecks.ps1' }
if ($CheckScript -cnotmatch '^[a-zA-Z0-9_-]+(/[a-zA-Z0-9_-]+)*\.ps1$' -or
    !(Test-Path -LiteralPath (Join-Path $root $CheckScript) -PathType Leaf)) {
    throw 'Supply -CheckScript with a project-relative PowerShell gate such as scripts/Verify.ps1.'
}
$custom = & git -C $root config --get core.hooksPath
if ($LASTEXITCODE -ne 1 -or $custom) { throw 'Existing core.hooksPath configuration. Integrate the policy in that hook without replacing it.' }
$hooks = Invoke-PolicyGit $root @('rev-parse', '--path-format=absolute', '--git-path', 'hooks')
$runner = (Join-Path $PSScriptRoot 'Invoke-CommitGate.ps1').Replace('\', '/')
$runner = $runner.Replace("'", "'\''")
$hook = @'
#!/bin/sh
# software-development-workflow commit policy
set -eu
if command -v pwsh >/dev/null 2>&1; then shell=pwsh; else shell=powershell; fi
exec "$shell" -NoProfile -ExecutionPolicy Bypass -File '__RUNNER__' -CheckScript '__CHECK__' -MessageFile "$1"
'@
$template = $hook.Replace("`r`n", "`n") + "`n"
$entries = [ordered]@{}
if ($ProtectMain -or $root -eq $kit) {
    $guard = @'
#!/bin/sh
# software-development-workflow main branch guard
set -eu
while read -r local_ref local_oid remote_ref remote_oid; do
    if [ "$remote_ref" = refs/heads/main ]; then
        echo "Direct updates to main are blocked. Push a review branch and open a pull request." >&2
        exit 1
    fi
done
'@
    $entries['pre-push'] = $guard.Replace("`r`n", "`n") + "`n"
}
if ($WithPublishHook) {
    $publisher = (Join-Path $PSScriptRoot 'Publish-WorkItem.ps1').Replace('\', '/').Replace("'", "'\''")
    $entries['post-commit'] = $template.Replace('-CheckScript ''__CHECK__'' -MessageFile "$1"', '-Action Auto').Replace('__RUNNER__', $publisher)
}
$entries['commit-msg'] = $template.Replace('__RUNNER__', $runner).Replace('__CHECK__', $CheckScript)
foreach ($name in $entries.Keys) {
    $target = Join-Path $hooks $name
    if ($VerifyOnly) {
        $file = Get-Item -Force -LiteralPath $target -ErrorAction SilentlyContinue
        if (!$file -or $file.PSIsContainer -or $file.LinkType -or
            [Convert]::ToBase64String([IO.File]::ReadAllBytes($target)) -cne [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($entries[$name]))) {
            throw "Missing, linked or changed hook: $name"
        }
        if ([IO.Path]::DirectorySeparatorChar -eq '/') {
            & /usr/bin/test -x $target
            if ($LASTEXITCODE) { throw "Inactive hook: $name" }
        }
        Write-Output "Verified managed hook $name"
        continue
    }
    if ((Test-Path -LiteralPath $target) -and [IO.File]::ReadAllText($target) -cne $entries[$name]) {
        throw "Refusing to replace an existing $name hook."
    }
}
if ($VerifyOnly) { return }
foreach ($name in $entries.Keys) {
    $target = Join-Path $hooks $name
    if (!(Test-Path -LiteralPath $target)) {
        if (!$PSCmdlet.ShouldProcess($target, 'Install a project-local work-item hook')) { continue }
        $null = [IO.Directory]::CreateDirectory($hooks)
        $stream = [IO.File]::Open($target, [IO.FileMode]::CreateNew)
        try {
            $bytes = [Text.Encoding]::UTF8.GetBytes($entries[$name])
            $stream.Write($bytes, 0, $bytes.Length)
        } finally { $stream.Dispose() }
    }
    if ([IO.Path]::DirectorySeparatorChar -eq '/' -and !$WhatIfPreference) {
        & chmod +x $target
        if ($LASTEXITCODE) { throw 'Could not mark commit hook executable.' }
    }
    Write-Output "Commit policy installed at $target"
}
