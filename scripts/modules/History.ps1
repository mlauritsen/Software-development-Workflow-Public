function Invoke-HistoryWrite([scriptblock]$Operation) {
    for ($retry = 0; ; $retry++) {
        try { & $Operation; return }
        catch [IO.IOException] {
            if ($retry -ge 4) { throw }
            Start-Sleep -Milliseconds (100 * (1 -shl $retry))
        }
    }
}

function Save-WorkflowHistory($Directory, $Repository, $Workflow, $Run, $Artifacts, $Revision) {
    if ($Run.head_sha -cnotmatch '^[a-f0-9]{40}$' -or ($Revision -and $Run.head_sha -cne $Revision) -or
        $Run.status -cne 'completed' -or !$Run.conclusion -or $Run.id -notmatch '^[1-9][0-9]*$' -or
        $Run.run_attempt -notmatch '^[1-9][0-9]*$' -or $Run.path -cne ".github/workflows/$Workflow") {
        throw 'Unexpected hosted run.'
    }
    $started = ([datetime]$Run.created_at).ToUniversalTime()
    $ended = ([datetime]$Run.updated_at).ToUniversalTime()
    if ($ended -lt $started) { throw 'Invalid run timing.' }
    $links = @(foreach ($file in $Artifacts) {
        if ($file.id -notmatch '^[1-9][0-9]*$' -or $file.expired -isnot [bool]) { throw 'Invalid artifact metadata.' }
        if ($Workflow -ceq 'devsecops.yml' -and $file.name -cnotmatch "^security-[a-f0-9]{40}-$($Run.run_attempt)$") { continue }
        [ordered]@{
            id = $file.id
            state = if ($file.expired) { 'expired' } else { 'available' }
            url = "https://github.com/$Repository/actions/runs/$($Run.id)/artifacts/$($file.id)"
        }
    })
    $record = [ordered]@{
        repository = $Repository; workflow = $Workflow; revision = $Run.head_sha; event = $Run.event
        runId = $Run.id; attempt = $Run.run_attempt; conclusion = $Run.conclusion
        startedUtc = $started.ToString('o'); completedUtc = $ended.ToString('o')
        seconds = [int]($ended - $started).TotalSeconds
        url = "https://github.com/$Repository/actions/runs/$($Run.id)/attempts/$($Run.run_attempt)"
        artifacts = $links
    }
    $dir = Join-Path $Directory $Run.head_sha
    $null = New-Item -ItemType Directory -Path $dir -Force
    $target = Join-Path $dir "$($Run.id)-$($Run.run_attempt).json"
    $temp = Join-Path $dir ([Guid]::NewGuid().ToString('N'))
    [IO.File]::WriteAllText($temp, ($record | ConvertTo-Json -Depth 6))
    Invoke-HistoryWrite { [IO.File]::Move($temp, $target, $true) }
    return $record
}
