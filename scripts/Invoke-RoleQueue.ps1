[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ProjectRoot,
    [Parameter(Mandatory)][ValidatePattern('^WI-[0-9]{3,}$')][string]$Id,
    [Parameter(Mandatory)][string]$AdapterDirectory,
    [ValidateRange(1, 100)][int]$MaxStages = 15,
    [ValidateSet('Auto', 'Lightweight', 'Standard', 'Full')][string]$Profile = 'Auto',
    [switch]$PauseBeforeSubmit,
    [switch]$FreshAttempt,
    [switch]$EstimateOnly
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
$adapters = (Resolve-Path -LiteralPath $AdapterDirectory).Path
if ($adapters -eq $root -or $adapters.StartsWith($root.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Use a trusted adapter directory outside the project.'
}
. (Join-Path $PSScriptRoot 'modules/DispatchBudget.ps1')
$config = Get-DispatchBudget $root
$cli = Join-Path $PSScriptRoot 'Invoke-AIWorkflow.ps1'
$common = @{ ProjectRoot = $root; Id = $Id }
$queue = Join-Path $root ".workflow-evidence/dispatch/$Id"
$null = New-Item -ItemType Directory -Path $queue -Force
$lease = [IO.File]::Open((Join-Path $queue 'queue.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
try {
    for ($step = 0; $step -lt $MaxStages; $step++) {
        $state = & $cli @common -Action Status | ConvertFrom-Json
        if ($state.outcome -ne 'InProgress' -or !$state.readyStages.Count) {
            if ($EstimateOnly) {
                Get-DispatchEstimate $config (Split-Path -Parent $queue) 0 $false | ConvertTo-Json
                return
            }
            break
        }
        $brief = & $cli @common -Action Resume | ConvertFrom-Json
        if ($brief.roleId -cnotmatch '^[a-z-]+$' -or !$brief.stageId) { throw 'No dispatchable role.' }
        $mode = Get-DispatchProfile $brief.riskTier $Profile
        if (!$PSBoundParameters.ContainsKey('MaxStages')) { $MaxStages = $mode.stages }
        $config | Add-Member -Force -NotePropertyName profile -NotePropertyValue $mode.name
        $config.retryLimit = [Math]::Min([int]$config.retryLimit, $mode.retryCap)
        $pending = @(if (!$FreshAttempt) { Find-PendingHandoff $queue $brief })
        if ($pending.Count -gt 1) { throw 'Conflicting checkpoints.' }
        if (!$step) {
            $remaining = @($state.stages | Where-Object status -NE completed).Count
            $batch = [Math]::Min($MaxStages, $remaining)
            if ($PauseBeforeSubmit) { $batch = 1 }
            $estimate = Get-DispatchEstimate $config (Split-Path -Parent $queue) $batch ([bool]$pending.Count)
            if ($EstimateOnly) { $estimate | ConvertTo-Json; return }
            if ($estimate.budgetWarning) {
                Write-Warning "Dispatch may reserve $($estimate.includingRetries) units including retries. Only $($estimate.availableUnits) remain."
            }
        }
        $adapter = Join-Path $adapters "$($brief.roleId).ps1"
        if (!(Test-Path -LiteralPath $adapter -PathType Leaf) -or (Get-Item -LiteralPath $adapter).LinkType) { throw "Missing trusted adapter for $($brief.roleId)." }
        if ($pending.Count) {
            $attempt = $pending[0]
            $outputFile = Join-Path $attempt 'submission.json'
        }
        for ($retry = 0; !$pending.Count -and $retry -le $config.retryLimit; $retry++) {
            $attemptId = [Guid]::NewGuid().ToString('N')
            Reserve-DispatchCredit $config (Split-Path -Parent $queue) $brief $attemptId
            $attempt = Join-Path $queue $attemptId
            $null = New-Item -ItemType Directory -Path $attempt
            $inputFile = Join-Path $attempt 'brief.json'
            $outputFile = Join-Path $attempt 'submission.json'
            [IO.File]::WriteAllText($inputFile, ($brief | ConvertTo-Json -Depth 30 -Compress:($mode.name -eq 'Lightweight')))
            $submitted = Invoke-BoundedAdapter $config $adapter $inputFile $outputFile
            $reported = Get-AdapterUsage (Join-Path $attempt 'usage.txt')
            if ($reported -gt $config.creditsPerAttempt) { throw "Adapter exceeded reservation. Review $attempt." }
            if ($submitted) {
                $checkpoint = @{ run = $brief.runId; stage = $brief.stageId; revision = $brief.revision
                    input = $brief.inputFingerprint; candidate = $brief.candidateId
                    digest = Get-HandoffDigest $brief $outputFile }
                $temp = Join-Path $attempt 'checkpoint.tmp'
                [IO.File]::WriteAllText($temp, ($checkpoint | ConvertTo-Json))
                [IO.File]::Move($temp, (Join-Path $attempt 'checkpoint.json'))
                break
            }
            if ($retry -eq $config.retryLimit) { throw "Adapter failed for $($brief.roleId). Preserved $attempt." }
        }
        if ($PauseBeforeSubmit) { break }
        $result = & $cli @common -Action Submit -Stage $brief.stageId -SubmissionPath $outputFile | ConvertFrom-Json
        [IO.File]::WriteAllText((Join-Path $attempt 'receipt.json'), ($result | ConvertTo-Json))
        if (!$result.recorded -or $result.status -ne 'completed') { break }
    }
    & $cli @common -Action Status
} finally { $lease.Dispose() }
