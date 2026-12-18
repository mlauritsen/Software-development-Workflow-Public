$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
& (Join-Path $root 'scripts/Sync-WorkflowPins.ps1')
$dest = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $dest
$null = & (Join-Path $root 'scripts/New-DevSecOpsPipeline.ps1') -ProjectRoot $dest -Provider GitHub
$files = @((Join-Path $root '.github/workflows/workflow-checks.yml'), (Join-Path $root '.github/workflows/devsecops.yml'), (Join-Path $dest '.github/workflows/devsecops.yml'))
$seen = @{}
foreach ($file in $files) {
    $text = [IO.File]::ReadAllText($file)
    if ($text -match 'FORCE_JAVASCRIPT_ACTIONS_TO_NODE24|ACTIONS_ALLOW_USE_UNSECURE_NODE_VERSION') { throw 'Unexpected runtime override.' }
    $entries = [regex]::Matches($text, 'uses:\s+actions/(checkout|setup-python|upload-artifact)@(\S+)')
    if ($entries.Count -lt 2) { throw 'Missing required actions.' }
    foreach ($entry in $entries) {
        $name = $entry.Groups[1].Value
        $pin = $entry.Groups[2].Value
        if ($pin -cnotmatch '^[a-f0-9]{40}$' -or ($seen[$name] -and $seen[$name] -cne $pin)) { throw "Inconsistent $name pin" }
        $seen[$name] = $pin
    }
}
if ($seen.Count -ne 3) { throw 'Expected three pinned actions.' }

# Exercise a dependency update in an isolated checkout.
$copy = Join-Path $dest 'update'
foreach ($dir in 'scripts', '.github/workflows', 'templates/devsecops') {
    $null = New-Item -ItemType Directory -Path (Join-Path $copy $dir) -Force
}
foreach ($file in 'scripts/Sync-WorkflowPins.ps1', '.github/workflows/workflow-checks.yml', 'templates/devsecops/github.yml', 'templates/devsecops/verify.ps1') {
    Copy-Item -LiteralPath (Join-Path $root $file) -Destination (Join-Path $copy $file)
}
$workflow = Join-Path $copy '.github/workflows/workflow-checks.yml'
$pin = 'd' * 40
[IO.File]::WriteAllText($workflow, ([IO.File]::ReadAllText($workflow) -replace 'actions/checkout@[a-f0-9]{40}[^\r\n]*', "actions/checkout@$pin # v99.0.0"))
[IO.File]::WriteAllText((Join-Path $copy 'requirements-robot.txt'), 'robotframework==99.0.0')
$sync = Join-Path $copy 'scripts/Sync-WorkflowPins.ps1'
$out = Join-Path $copy 'proposal'
try { & $sync -ProposalDirectory $out; throw 'Drift accepted.' }
catch { if ($_ -notlike '*Pin drift*') { throw } }
if ([IO.File]::ReadAllText((Join-Path $out 'github.yml')) -notlike "*$pin # v99.0.0*") { throw 'Action update missing.' }
if ([IO.File]::ReadAllText((Join-Path $out 'verify.ps1')) -notlike '*robotframework==99.0.0*') { throw 'Robot update missing.' }
if ([IO.File]::ReadAllText((Join-Path $copy 'templates/devsecops/github.yml')) -like "*$pin*") { throw 'Source changed.' }
& $sync -Apply
& $sync
