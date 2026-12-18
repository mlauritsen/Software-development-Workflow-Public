#Requires -Version 7
[CmdletBinding()]
param(
    [ValidatePattern('^[a-f0-9]{40}$')][string]$Revision,
    [ValidateRange(1, 100)][int]$Limit = 5,
    [string]$Remote = 'origin'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'modules/HostedCI.ps1')
. (Join-Path $PSScriptRoot 'modules/History.ps1')
. (Join-Path $PSScriptRoot 'modules/ScanArtifact.ps1')
$root = git rev-parse --show-toplevel
if ($LASTEXITCODE) { throw 'Use a repository checkout.' }
$repo = Get-HostedRepository $Remote
if (!$repo) { throw 'Expected an HTTPS GitHub remote.' }
$dir = Join-Path $root ".workflow-evidence/history/$repo"
$client = New-HostedClient $repo
try {
    foreach ($workflow in 'workflow-checks.yml', 'devsecops.yml') {
        $path = "actions/workflows/$workflow/runs?status=completed&per_page=$Limit"
        if ($Revision) { $path += "&head_sha=$Revision" }
        $runs = $client.GetStringAsync($path).GetAwaiter().GetResult() | ConvertFrom-Json
        foreach ($run in $runs.workflow_runs) {
            if ($run.repository.full_name -ine $repo -or $run.id -notmatch '^[1-9][0-9]*$') { throw 'Unexpected run source.' }
            $files = $client.GetStringAsync("actions/runs/$($run.id)/artifacts?per_page=100").GetAwaiter().GetResult() | ConvertFrom-Json
            if ($files.total_count -gt 100) { throw 'Artifact list truncated.' }
            $record = Save-WorkflowHistory $dir $repo $workflow $run $files.artifacts $Revision
            if ($workflow -ceq 'devsecops.yml' -and $record.event -ne 'pull_request' -and $record.artifacts.state -contains 'available') {
                $archive = Join-Path $dir "$($record.revision)/$($record.runId)-$($record.attempt)"
                if (!(Test-Path -LiteralPath $archive)) {
                    $staging = New-Item -ItemType Directory -Path "$archive-$([Guid]::NewGuid().ToString('N'))"
                    $report = Save-HostedScan $client $record $record.revision $staging.FullName -IncludeReview
                    $scan = Get-Content -LiteralPath $report -Raw | ConvertFrom-Json
                    if ($scan.scannedRevision -cne $record.revision -or $scan.findings -isnot [array]) { throw 'Unexpected report revision.' }
                    Invoke-HistoryWrite { [IO.Directory]::Move($staging.FullName, $archive) }
                }
            }
            [pscustomobject]$record | Select-Object workflow, event, runId, attempt, conclusion, seconds
        }
    }
} finally { $client.Dispose() }
