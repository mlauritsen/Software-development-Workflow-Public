[CmdletBinding(DefaultParameterSetName = 'History')]
param(
    [string]$ProjectRoot = (Get-Location).Path,
    [Parameter(Mandatory, ParameterSetName = 'Staged')][string]$MessageFile,
    [Parameter(ParameterSetName = 'History')][string]$Head,
    [Parameter(ParameterSetName = 'History')][string]$Base,
    [Parameter(ParameterSetName = 'History')][string]$LegacyTip
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'modules/Commits.ps1')
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
if ((Invoke-PolicyGit $root @('rev-parse', '--show-prefix'))) { throw 'Run from the project Git root.' }
if ($PSCmdlet.ParameterSetName -eq 'Staged') {
    $message = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $MessageFile).Path)
    $message = ($message -split '\r?\n' | Where-Object { !$_.StartsWith('#') }) -join "`n"
    $tree = Invoke-PolicyGit $root @('write-tree')
    $paths = @(Invoke-PolicyGit $root @('diff', '--cached', '--name-only', '--no-renames', '--', 'records'))
    $info = Test-WorkItemTree $root $tree $message $paths ([DateTime]::UtcNow)
    [pscustomobject]@{ workItemId = $info.Id; tree = $tree }
    return
}

if (!$Head) { $Head = Invoke-PolicyGit $root @('rev-parse', '--verify', 'HEAD') }
foreach ($sha in $Head, $Base, $LegacyTip) {
    if ($sha -and $sha -cnotmatch '\A(?:[0-9a-f]{40}|[0-9a-f]{64})\z') { throw 'Expected full Git commit SHAs.' }
}
if ((Invoke-PolicyGit $root @('rev-parse', '--is-shallow-repository')) -eq 'true') { throw 'Fetch full Git history to validate commits.' }
$range = @('rev-list', '--reverse', '--no-merges', $Head)
if (!$PSBoundParameters.ContainsKey('Base')) { $range += '--max-count=1' }
elseif ($Base -notmatch '^0+$') { $range += "^$Base" }
if ($LegacyTip) { $range += "^$LegacyTip" }
$commits = @(Invoke-PolicyGit $root ($range + '--'))
foreach ($sha in $commits) {
    try {
        $info = Get-CommitOwnership $root $sha
        [pscustomobject]@{ commit = $sha; workItemId = $info.Id; affectedIds = $info.Ids }
    } catch { throw "Invalid commit $sha. $($_.Exception.Message)" }
}
