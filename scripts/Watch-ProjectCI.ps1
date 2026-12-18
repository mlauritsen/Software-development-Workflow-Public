[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-f0-9]{40}$')][string]$Revision,
    [string[]]$Workflows = @('devsecops.yml', 'workflow-checks.yml'),
    [ValidateRange(1, 120)][int]$Attempts = 30,
    [ValidateRange(1, 300)][int]$IntervalSeconds = 20,
    [ValidateRange(0, 3)][int]$RetryLimit = 0,
    $Client,
    [string]$Branch
)
$ErrorActionPreference = 'Stop'
function Invoke-WorkflowGh([string[]]$Arguments) {
    $output = & gh @Arguments
    if ($LASTEXITCODE) { throw 'GitHub CLI failed. Verify authentication and repository access.' }
    return ($output -join "`n")
}
if ($Client) {
    if (!$Branch -or $RetryLimit) { throw 'Automatic monitoring requires a branch and read-only access.' }
    . (Join-Path $PSScriptRoot 'modules/HostedCI.ps1')
}
$budget = $RetryLimit
for ($poll = 1; $poll -le $Attempts; $poll++) {
    $summary = @(foreach ($workflow in $Workflows) {
        if ($workflow -cnotmatch '^[a-zA-Z0-9_-][a-zA-Z0-9_.-]*\.ya?ml$') { throw 'Invalid workflow filename.' }
        if ($Client) { $rows = Get-HostedRuns $Client $workflow $Revision $Branch }
        else { $rows = Invoke-WorkflowGh @('run', 'list', '--workflow', $workflow, '--commit', $Revision, '--event', 'push', '--limit', '1', '--json', 'databaseId,headSha,status,conclusion,url,attempt') | ConvertFrom-Json }
        $run = @($rows | Where-Object { $_.headSha -ceq $Revision }) | Select-Object -First 1
        $state = 'waiting'
        $owner = 'devsecops-engineer'
        if ($run.status -eq 'completed') {
            $state = 'blocked'
            if ($run.conclusion -eq 'success') { $state = 'passed'; $owner = $null }
            elseif ($run.conclusion -eq 'failure' -and $budget -gt 0 -and $poll -lt $Attempts) {
                $null = Invoke-WorkflowGh @('run', 'rerun', [string]$run.databaseId, '--failed')
                $budget--
                $state = 'retrying'
            } elseif ($workflow -eq 'workflow-checks.yml') { $owner = 'software-engineer' }
        }
        [ordered]@{ workflow = $workflow; runId = $run.databaseId; attempt = $run.attempt; revision = $Revision; state = $state; owner = $owner; url = $run.url; conclusion = $run.conclusion }
    })
    if (!$summary.Count) { throw 'Specify required workflows.' }
    if (!@($summary | Where-Object { $_.state -in 'waiting', 'retrying' }).Count -or $poll -eq $Attempts) { break }
    Start-Sleep -Seconds $IntervalSeconds
}
ConvertTo-Json -InputObject $summary
if (@($summary | Where-Object { $_.state -ne 'passed' }).Count) { exit 1 }
