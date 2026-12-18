[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'preview')]
param(
    [Parameter(ParameterSetName = 'apply')][switch]$Apply,
    [Parameter(ParameterSetName = 'preview')][string]$ProposalDirectory
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$actions = @{}
$labels = @{}
$drift = @()
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $root '.github/workflows') -File -Filter '*.yml') {
    $contents = [IO.File]::ReadAllText($file.FullName)
    foreach ($found in [regex]::Matches($contents, '(?m)uses:\s+(actions/[a-z0-9-]+)@(\S+)(?:[ \t]+# (v[0-9.]+))?')) {
        $name = $found.Groups[1].Value
        $sha = $found.Groups[2].Value
        if ($sha -cnotmatch '^[a-f0-9]{40}$' -or ($actions.ContainsKey($name) -and $actions[$name] -cne $sha)) { throw "Unpinned or conflicting action $name" }
        $actions[$name] = $sha
        $labels[$name] = $found.Groups[3].Value
    }
}
$robot = [IO.File]::ReadAllText((Join-Path $root 'requirements-robot.txt')).Trim()
if ($robot -cnotmatch '^robotframework==[0-9]+\.[0-9]+\.[0-9]+$') { throw 'Unrecognized Robot pin.' }
foreach ($file in 'github.yml', 'verify.ps1') {
    $target = Join-Path $root "templates/devsecops/$file"
    $source = [IO.File]::ReadAllText($target)
    $next = [regex]::Replace($source, 'robotframework==[0-9.]+', $robot)
    foreach ($entry in [regex]::Matches($source, '(actions/[a-z0-9-]+)@(\S+)(?:[ \t]+# v[0-9.]+)?')) {
        $name = $entry.Groups[1].Value
        if (!$actions.ContainsKey($name)) { throw "Unknown action $name" }
        $replacement = "$name@$($actions[$name])"
        if ($labels[$name]) { $replacement += " # $($labels[$name])" }
        $next = $next.Replace($entry.Value, $replacement)
    }
    if ($next -ceq $source) { continue }
    if (!$Apply) {
        $drift += $file
        if ($ProposalDirectory -and $PSCmdlet.ShouldProcess($ProposalDirectory, "Propose $file")) {
            $null = New-Item -ItemType Directory -Path $ProposalDirectory -Force
            $proposal = Join-Path $ProposalDirectory $file
            if (Test-Path -LiteralPath $proposal) { throw 'Choose a fresh proposal directory.' }
            [IO.File]::WriteAllText($proposal, $next)
        }
        continue
    }
    if ($PSCmdlet.ShouldProcess($target, 'Synchronize reviewed pins')) {
        [IO.File]::WriteAllText($target, $next)
    }
}
if ($drift.Count) { throw "Pin drift in $($drift -join ', ')" }
