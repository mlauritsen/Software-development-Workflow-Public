function Read-TraceRequirements([byte[]]$Bytes) {
    if (!$Bytes) { throw 'Traceability requires requirements.md with at least one requirement.' }
    $seen = @{}
    $rows = @()
    $lineNumber = 0
    $inTable = $false
    $text = (New-Object Text.UTF8Encoding($false, $true)).GetString($Bytes).TrimStart([char]0xfeff)
    foreach ($line in ($text -split '\r?\n')) {
        $lineNumber++
        $trimmed = $line.Trim()
        if ($trimmed -match '^\|?\s*ID\s*\|\s*Source') { $inTable = $true; continue }
        if ($trimmed -match '^\|?\s*:?-{3,}:?\s*\|') { continue }
        if (!$trimmed -or $trimmed.StartsWith('#')) { $inTable = $false; continue }
        if (!$inTable -and $trimmed -notmatch '^\|?\s*REQ(?:[-_\d]|\s*(?:\||\d))') { continue }
        $cells = @(($trimmed -replace '^\|', '') -split '(?<!\\)\|' | ForEach-Object { $_.Trim().Replace('\|', '|') })
        $key = $cells[0]
        if ($key -cnotmatch '^REQ-[0-9]{3,}$' -or $seen.ContainsKey($key) -or $cells.Count -lt 3 -or
            !$cells[1] -or !$cells[2] -or $cells[1] -eq 'TODO' -or $cells[2] -eq 'TODO') {
            throw "Duplicate or incomplete trace requirement at line $lineNumber ($key)."
        }
        $inTable = $true
        $seen[$key] = $true
        $parent = $null
        $previous = $null
        foreach ($cell in $cells | Select-Object -Skip 3) {
            if ($cell -cmatch '^derived-from=(REQ-\d{3,})$') {
                if ($parent) { throw "Duplicate derived-from at line $lineNumber ($key)." }
                $parent = $Matches[1]
            }
            elseif ($cell -cmatch '^supersedes=(WI-\d{3,}/REQ-\d{3,})$') {
                if ($previous) { throw "Duplicate supersedes at line $lineNumber ($key)." }
                $previous = $Matches[1]
            }
            elseif ($cell -match '^(derived-from|supersedes)') { throw "Invalid relationship at line $lineNumber ($key)." }
        }
        $rows += [pscustomobject]@{ id = $key; source = $cells[1]; acceptance = $cells[2]; derivedFrom = $parent; supersedes = $previous; line = $lineNumber }
    }
    if (!$rows.Count) { throw 'Traceability requires requirement rows: ID | stakeholder source | requirement and acceptance criteria.' }
    foreach ($row in $rows) {
        $chain = @($row.id)
        $next = $row.derivedFrom
        while ($next) {
            if (!$seen.ContainsKey($next) -or $chain -contains $next) { throw "Invalid derivation at line $($row.line) ($($row.id))." }
            $chain += $next
            $next = ($rows | Where-Object { $_.id -ceq $next }).derivedFrom
        }
    }
    return $rows
}

function Get-WorkflowTrace($State, $Requirements, $RunRoot) {
    if (-not $state.requireTraceability) { throw 'Trace is available only for a trace-enabled run.' }
    $stageTraces = @(foreach ($entry in $state.stages) {
        $handoff = $null
        $saved = $null
        if ($entry.result) {
            $saved = $entry.result.artifacts | Where-Object { $_.source -ceq 'submitted handoff' }
            $handoff = [IO.File]::ReadAllText((Join-Path $runRoot $saved.path)) | ConvertFrom-Json
        }
        [ordered]@{
            stageId = $entry.id; roleId = $entry.role; status = $entry.status
            candidateId = $entry.result.candidateId; toolVersions = $handoff.toolVersions; attemptId = $entry.result.attemptId; actorId = $entry.result.actorId; handoffPath = $saved.path
            inputs = $handoff.tracePredecessors; trace = $handoff.trace; artifacts = $entry.result.artifacts; checks = $handoff.checks
        }
    })
    $revision = $null
    $implementation = Get-StageState $state 'software-implementation'
    if ($implementation.status -ceq 'completed') {
        $manifest = $implementation.result.artifacts | Where-Object { $_.source -ceq 'candidate manifest' }
        $revision = ([IO.File]::ReadAllText((Join-Path $runRoot $manifest.path)) | ConvertFrom-Json).sourceRevision
    }
    $activeIds = @($stageTraces | ForEach-Object { $_.attemptId })
    $matrix = @(foreach ($requirement in $Requirements) {
        $cells = [ordered]@{}
        $checks = @()
        foreach ($entry in $stageTraces) {
            $link = $entry.trace | Where-Object { $_.requirementId -ceq $requirement.id }
            $status = $entry.status
            if ($entry.status -ceq 'completed') { $status = $link.status }
            $cells[$entry.stageId] = $status
            if ($entry.stageId -eq 'test-execution' -and $entry.status -eq 'completed') {
                $checks = @($entry.checks | Where-Object { $link.evidencePaths -ccontains $_.evidence })
            }
        }
        [ordered]@{
            requirementId = $requirement.id; sourceRevision = $revision; coverage = $cells; executedTests = $checks
            implemented = $cells['software-implementation'] -ceq 'addressed'
            verified = $checks.Count -gt 0
        }
    })
    $columns = @($stageTraces | ForEach-Object { $_.stageId })
    $markdown = @(
        '| Requirement | Commit | ' + ($columns -join ' | ') + ' |'
        '| --- | --- |' + (' --- |' * $columns.Count)
        foreach ($row in $matrix) {
            $values = foreach ($column in $columns) { $row.coverage[$column] }
            '| ' + $row.requirementId + ' | ' + $revision + ' | ' + ($values -join ' | ') + ' |'
        }
    )
    [ordered]@{
        sourceRevision = $revision; matrixMarkdown = $markdown -join "`n"
        workItemId = $state.workItemId; runId = $state.runId; runRoot = $runRoot; requirementsSnapshot = 'inputs/requirements.md.txt'
        requirements = $requirements; stages = $stageTraces; matrix = $matrix; humanReleaseDecision = 'pending'
        superseded = @($State.history | Where-Object { $_.attemptId -and $activeIds -cnotcontains $_.attemptId } |
            Select-Object stageId, attemptId, artifacts)
    }
}
