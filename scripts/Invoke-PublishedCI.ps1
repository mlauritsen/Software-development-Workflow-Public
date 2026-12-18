[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-f0-9]{40}$')][string]$Revision,
    [Parameter(Mandatory)][string]$Remote,
    [ValidateRange(1, 120)][int]$Attempts = 60
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'modules/HostedCI.ps1')
$root = (Get-Location).Path
$dir = Join-Path $root ".workflow-evidence/ci/$Revision/$([Guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $dir -Force
$record = [ordered]@{ revision = $Revision; state = 'blocked'; runs = @(); startedUtc = [DateTime]::UtcNow.ToString('o') }
try {
    $repository = Get-HostedRepository $Remote
    $branch = & git branch --show-current
    if (!$repository -or !$branch -or (& git rev-parse HEAD) -cne $Revision) { throw 'Unexpected checkout.' }
    $record.branch = $branch
    $record.repository = $repository
    $record.state = 'waiting'
    [IO.File]::WriteAllText((Join-Path $dir 'progress.json'), ($record | ConvertTo-Json))
    $record.state = 'blocked'
    $files = @(& git ls-tree --name-only "$Revision`:.github/workflows")
    $workflows = @('devsecops.yml', 'workflow-checks.yml' | Where-Object { $files -ccontains $_ })
    if ($LASTEXITCODE -or !$workflows.Count) { throw 'No supported GitHub workflows.' }
    $client = New-HostedClient $repository
    try {
        $report = & (Join-Path $PSScriptRoot 'Watch-ProjectCI.ps1') -Revision $Revision -Workflows $workflows -Attempts $Attempts -Client $client -Branch $branch
        $record.runs = @($report | ConvertFrom-Json)
        if ($record.runs.Count -eq $workflows.Count -and !@($record.runs | Where-Object state -NE 'passed').Count) {
            $record.state = 'passed'
        }
        $record.hostedState = $record.state
        $security = @($record.runs | Where-Object { $_.workflow -ceq 'devsecops.yml' -and $_.conclusion -in 'success', 'failure' })
        if ($security.Count -eq 1) {
            . (Join-Path $PSScriptRoot 'modules/ScanArtifact.ps1')
            $scan = Save-HostedScan $client $security[0] $Revision $dir
            if ((& git branch --show-current) -cne $branch -or (& git rev-parse HEAD) -cne $Revision) {
                $record.reconciliation = 'stale-checkout'
            } else {
                $record.reconciliation = 'pending'
                $record.remediation = @(& (Join-Path $PSScriptRoot 'Import-Remediation.ps1') -ProjectRoot $root -Revision $Revision -Report $scan -Reconcile -ArchiveClosed:($record.hostedState -eq 'passed') -SuccessfulRun:($security[0].state -ceq 'passed'))
                $record.reconciliation = 'completed'
            }
        }
    } finally { $client.Dispose() }
} catch {
    $record.errorType = $_.Exception.GetType().Name
    $record.state = 'blocked'
} finally {
    $record.completedUtc = [DateTime]::UtcNow.ToString('o')
    $temp = Join-Path $dir 'result.tmp'
    [IO.File]::WriteAllText($temp, ($record | ConvertTo-Json -Depth 8))
    [IO.File]::Move($temp, (Join-Path $dir 'result.json'))
}
if ($record.state -ne 'passed') { exit 1 }
