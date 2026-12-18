$ErrorActionPreference = 'Stop'
$kit = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$demo = & "$kit/scripts/Start-WorkflowDemo.ps1" | ConvertFrom-Json
$health = "$kit/scripts/Test-WorkflowHealth.ps1"
function Read-Health {
    $data = & pwsh -NoProfile -File $health -ProjectRoot $demo.projectRoot -Id WI-001 @args | ConvertFrom-Json
    if (!$data.checks) { throw 'Health report missing' }
    $data
}
$ok = Read-Health
if (!$ok.healthy -or $ok.ci -ne 'unknown') { throw 'Unexpected demo status' }
if ((Read-Health -RequireCI).healthy) { throw 'Missing CI accepted' }
[IO.File]::WriteAllText((Join-Path $demo.projectRoot 'software-workflow.json'), '{}')
if ((Read-Health).healthy) { throw 'Invalid package accepted' }
