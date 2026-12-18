function Get-DispatchBudget([string]$Project) {
    $path = Join-Path $Project 'workflow-budget.json'
    $config = [pscustomobject]@{ creditLimit = 100; creditsPerAttempt = 1; timeoutSeconds = 900; retryLimit = 0 }
    if (Test-Path -LiteralPath $path) { $config = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json }
    foreach ($field in 'creditLimit', 'creditsPerAttempt', 'timeoutSeconds', 'retryLimit') {
        if ($config.$field -isnot [int] -and $config.$field -isnot [long]) { throw "Missing integer $field." }
        if ($config.$field -lt 0 -or $config.$field -gt 1000000) { throw 'Invalid budget amount.' }
    }
    if (!$config.creditsPerAttempt -or !$config.timeoutSeconds -or $config.timeoutSeconds -gt 86400 -or $config.retryLimit -gt 3) { throw 'Invalid dispatch limits.' }
    return $config
}

function Get-AdapterUsage([string]$Path) {
    if (!(Test-Path -LiteralPath $Path)) { return }
    $file = Get-Item -LiteralPath $Path -Force
    if ($file.LinkType -or $file.PSIsContainer -or $file.Length -gt 32) { throw 'Invalid adapter usage.' }
    $amount = [IO.File]::ReadAllText($Path).Trim()
    if ($amount -cnotmatch '^[0-9]{1,12}$') { throw 'Invalid adapter usage.' }
    return [long]$amount
}

function Get-DispatchCharge([string]$Directory) {
    $ledger = Join-Path $Directory 'credits.jsonl'
    $used = 0L
    if (Test-Path -LiteralPath $ledger) {
        foreach ($line in [IO.File]::ReadLines($ledger)) {
            $row = $line | ConvertFrom-Json
            if (($row.units -isnot [int] -and $row.units -isnot [long]) -or $row.units -le 0) { throw 'Invalid reservation.' }
            $charge = [long]$row.units
            if ($row.attempt) {
                if ($row.item -cnotmatch '^WI-[0-9]{3,}$' -or $row.attempt -cnotmatch '^[a-f0-9]{32}$') { throw 'Invalid attempt reference.' }
                $reported = Get-AdapterUsage (Join-Path $Directory "$($row.item)/$($row.attempt)/usage.txt")
                if ($reported -gt $charge) { $charge = $reported }
            }
            $used += $charge
        }
    }
    return $used
}

function Get-DispatchEstimate($Config, [string]$Directory, [int]$Stages, [bool]$Checkpoint) {
    $lock = [IO.File]::Open((Join-Path $Directory 'credits.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    try { $used = Get-DispatchCharge $Directory } finally { $lock.Dispose() }
    $available = [Math]::Max(0L, [long]($Config.creditLimit - $used))
    $first = [long]$Config.creditsPerAttempt * [Math]::Max(0, $Stages - [int]$Checkpoint)
    $maximum = $first * (1 + $Config.retryLimit)
    [ordered]@{
        profile = $Config.profile; stages = $Stages; checkpoint = $Checkpoint
        limit = $Config.creditLimit; chargedUnits = $used; availableUnits = $available
        firstAttemptUnits = $first; includingRetries = $maximum
        budgetWarning = $maximum -gt $available
    }
}

function Reserve-DispatchCredit($Config, [string]$Directory, $Brief, [string]$AttemptId) {
    $ledger = Join-Path $Directory 'credits.jsonl'
    $lock = [IO.File]::Open((Join-Path $Directory 'credits.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    try {
        $used = Get-DispatchCharge $Directory
        if ($used + $Config.creditsPerAttempt -gt $Config.creditLimit) { throw 'Project credit budget exhausted.' }
        $entry = @{ run = $Brief.runId; item = $Brief.workItemId; stage = $Brief.stageId; units = $Config.creditsPerAttempt; at = [DateTime]::UtcNow.ToString('o') }
        if ($AttemptId) { $entry.attempt = $AttemptId }
        [IO.File]::AppendAllText($ledger, ($entry | ConvertTo-Json -Compress) + "`n")
    } finally { $lock.Dispose() }
}

function Invoke-BoundedAdapter($Config, $Adapter, $InputFile, $OutputFile) {
    if ($PSVersionTable.PSVersion.Major -lt 7) { throw 'PowerShell 7 required for bounded dispatch.' }
    $start = [Diagnostics.ProcessStartInfo]::new((Get-Process -Id $PID).Path)
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.Environment['WORKFLOW_CREDIT_LIMIT'] = [string]$Config.creditsPerAttempt
    foreach ($arg in '-NoProfile', '-NonInteractive', '-File', $Adapter, '-BriefPath', $InputFile, '-SubmissionPath', $OutputFile) {
        $start.ArgumentList.Add($arg)
    }
    $start.Environment['WORKFLOW_USAGE_PATH'] = Join-Path (Split-Path -Parent $OutputFile) 'usage.txt'
    if ($Config.profile) { $start.Environment['WORKFLOW_PROFILE'] = $Config.profile }
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $log = Join-Path (Split-Path -Parent $OutputFile) 'execution.json'
    $record = [ordered]@{
        startedUtc = [DateTime]::UtcNow.ToString('o')
        timeoutSeconds = $Config.timeoutSeconds
        outcome = 'launch-failed'
        exitCode = $null
    }
    $process = $null
    try {
        $process = [Diagnostics.Process]::Start($start)
        $record.outcome = 'process-error'
        $process.BeginOutputReadLine()
        $process.BeginErrorReadLine()
        if (!$process.WaitForExit(1000 * $Config.timeoutSeconds)) {
            $record.outcome = 'timeout'
            $process.Kill($true)
            $process.WaitForExit()
            return $false
        }
        if ($process.ExitCode -ne 0) { $record.outcome = 'nonzero-exit' }
        elseif (!(Test-Path -LiteralPath $OutputFile -PathType Leaf)) { $record.outcome = 'missing-submission' }
        else { $record.outcome = 'submission-produced' }
        return ($record.outcome -eq 'submission-produced')
    } finally {
        if ($process) {
            if ($process.HasExited) { $record.exitCode = $process.ExitCode }
            $process.Dispose()
        }
        $record.finishedUtc = [DateTime]::UtcNow.ToString('o')
        # Allow only fixed outcome codes and timing data. Adapter streams may contain secrets.
        $stream = [IO.File]::Open($log, 'CreateNew', 'Write', 'None')
        try {
            $bytes = [Text.Encoding]::UTF8.GetBytes(($record | ConvertTo-Json))
            $stream.Write($bytes, 0, $bytes.Length)
        } finally { $stream.Dispose() }
    }
}

function Get-HandoffDigest($Brief, $File) {
    $submission = Get-Content -Raw -LiteralPath $File | ConvertFrom-Json
    $hashes = @((Get-FileHash -LiteralPath $File).Hash)
    foreach ($path in $submission.artifactPaths) {
        if (!$path.StartsWith("stages/$($Brief.stageId)/") -or $path -match '\.\.|[:\\]') { throw 'Unsafe checkpoint artifact.' }
        $hashes += (Get-FileHash -LiteralPath (Join-Path $Brief.runRoot $path)).Hash
    }
    return ($hashes -join ':')
}

function Find-PendingHandoff($Queue, $Brief) {
    foreach ($dir in Get-ChildItem -LiteralPath $Queue -Directory) {
        if ($dir.LinkType -or $dir.Name -cnotmatch '^[a-f0-9]{32}$') { continue }
        $path = Join-Path $dir.FullName 'checkpoint.json'
        if (!(Test-Path $path) -or (Test-Path (Join-Path $dir.FullName 'receipt.json'))) { continue }
        $saved = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
        if ($saved.run -cne $Brief.runId -or $saved.stage -cne $Brief.stageId -or $saved.revision -ne $Brief.revision) { continue }
        $file = Join-Path $dir.FullName 'submission.json'
        if ($saved.input -cne $Brief.inputFingerprint -or $saved.candidate -cne $Brief.candidateId -or
            $saved.digest -cne (Get-HandoffDigest $Brief $file)) { throw 'Checkpoint changed. Inspect before dispatching a fresh attempt.' }
        $dir.FullName
    }
}

function Get-DispatchProfile($Tier, $Requested) {
    $minimum = @{ A = 0; B = 1; C = 2 }
    $names = @('Lightweight', 'Standard', 'Full')
    if (!$Tier -or !$minimum.ContainsKey($Tier)) { throw 'Unknown risk tier.' }
    $rank = $minimum[$Tier]
    if ($Requested -ne 'Auto') {
        $index = [Array]::IndexOf($names, $Requested)
        if ($index -lt $rank) { throw 'Profile is below the assessed risk tier.' }
        $rank = $index
    }
    [pscustomobject]@{
        name = $names[$rank]
        retryCap = @(0, 1, 3)[$rank]
        stages = @(3, 6, 15)[$rank]
    }
}
