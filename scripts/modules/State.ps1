function Save-WorkflowState($Value, $RunRoot, $StatePath) {
    $temporary = Join-Path $runRoot ([Guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::WriteAllText($temporary, ($Value | ConvertTo-Json -Depth 30), (New-Object Text.UTF8Encoding($false)))
        if (Test-Path -LiteralPath $statePath) { [IO.File]::Replace($temporary, $statePath, [System.Management.Automation.Language.NullString]::Value) }
        else { [IO.File]::Move($temporary, $statePath) }
    } finally { if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary } }
}

function New-WorkflowState($Project, $WorkRoot, $RunRoot, $Id, $RiskTier, $DefinitionHash, $Plan, $RequireTraceability, $Package) {
    if (-not (Test-Path -LiteralPath (Join-Path $workRoot 'work-item.md') -PathType Leaf)) { throw 'Create or identify a work item before initializing its role workflow.' }
    if (Test-Path -LiteralPath $runRoot) { throw 'Refusing to overwrite an existing role workflow.' }
    $inputs = @()
    foreach ($name in @('work-item.md', 'requirements.md', 'risk-register.md', 'verification.md', 'release.md')) {
        $path = Join-Path $workRoot $name
        if (Test-Path -LiteralPath $path -PathType Leaf) { $inputs += [pscustomobject]@{ source = "records/$Id/$name"; name = $name; bytes = [IO.File]::ReadAllBytes($path) } }
    }
    $charter = Join-Path $project 'records/project-charter.md'
    if (Test-Path -LiteralPath $charter -PathType Leaf) { $inputs += [pscustomobject]@{ source = 'records/project-charter.md'; name = 'project-charter.md'; bytes = [IO.File]::ReadAllBytes($charter) } }
    if ($RequireTraceability) {
        $requirementInput = $inputs | Where-Object { $_.name -ceq 'requirements.md' }
        $null = Read-TraceRequirements $requirementInput.bytes
    }
    $null = New-Item -ItemType Directory -Path $runRoot
    $null = New-Item -ItemType Directory -Path (Join-Path $runRoot 'inputs')
    $null = New-Item -ItemType Directory -Path (Join-Path $runRoot 'history')
    $context = @()
    foreach ($inputDocument in $inputs) {
        $relative = "inputs/$($inputDocument.name).txt"
        $path = Join-Path $runRoot $relative
        [IO.File]::WriteAllBytes($path, $inputDocument.bytes)
        $context += [ordered]@{ source = $inputDocument.source; path = $relative; sha256 = (Get-WorkflowFileHash $path) }
    }
    $stages = @($plan.stages | ForEach-Object {
        $null = New-Item -ItemType Directory -Path (Join-Path $runRoot "stages/$($_.id)") -Force
        [ordered]@{ revision = 1; reworkReason = $null; id = $_.id; role = $_.role; status = 'pending'; result = $null }
    })
    $state = [ordered]@{ schemaVersion = 2; runId = [Guid]::NewGuid().ToString('N'); workflowPackage = $Package; workItemId = $Id; riskTier = $RiskTier; definitionHash = $definitionHash; createdAtUtc = [DateTime]::UtcNow.ToString('o'); context = $context; stages = $stages; history = @(); humanReleaseDecision = 'pending' }
    if ($RequireTraceability) { $state['requireTraceability'] = $true }
    return $state
}

function Assert-WorkflowState($State, $Plan, $Id, $DefinitionHash, $Package) {
    if ($state.schemaVersion -ne 2 -or $state.runId -cnotmatch '^[0-9a-f]{32}$' -or $state.riskTier -cnotin 'A', 'B', 'C' -or
        $state.workItemId -cne $Id -or $state.definitionHash -cne $DefinitionHash) {
        throw 'Workflow definition changed or state is incompatible. Use MigrationPlan and preserve the original run.'
    }
    if ($state.workflowPackage.fingerprint -cne $package.fingerprint) { throw 'Workflow package changed. Restore the original package or review migration.' }
    if (@($state.stages).Count -ne $Plan.stages.Count -or $state.humanReleaseDecision -cne 'pending') { throw 'Invalid stage state.' }
    foreach ($task in $Plan.stages) {
        $item = Get-StageState $state $task.id
        if (!$item -or $item -is [array] -or $item.revision -lt 1 -or $item.role -cne $task.role -or $item.status -cnotin @('pending', 'completed', 'blocked')) {
            throw 'Invalid stage state or role.'
        }
        if ($item.status -eq 'pending') {
            if ($item.result) { throw 'Pending stage has an active result.' }
            continue
        }
        $result = $item.result
        $records = @($state.history | Where-Object { $_.attemptId -and $_.attemptId -ceq $result.attemptId })
        if ($records.Count -ne 1 -or $result.stageId -cne $task.id -or $result.roleId -cne $task.role -or
            ($records[0] | ConvertTo-Json -Depth 15 -Compress) -cne ($result | ConvertTo-Json -Depth 15 -Compress) -or
            ($item.status -eq 'completed') -ne ($result.disposition -eq 'ready') -or
            $result.inputFingerprint -cne (Get-InputFingerprint $state $task)) {
            throw "Inconsistent active evidence for $($task.id). Restore saved state."
        }
        foreach ($dependency in $task.dependsOn) {
            if ((Get-StageState $state $dependency).status -ne 'completed') { throw 'Active stage has an incomplete predecessor.' }
        }
    }
}

function Assert-RequirementsBaseline($State, $WorkRoot) {
    if ($state.requireTraceability) {
        $live = Join-Path $workRoot 'requirements.md'
        $saved = $state.context | Where-Object { $_.source -ceq "records/$($state.workItemId)/requirements.md" }
        if (!(Test-Path -LiteralPath $live -PathType Leaf) -or (Get-WorkflowFileHash $live) -cne $saved.sha256) {
            throw 'Requirements changed. Restore the captured baseline or create a reviewed new work item with supersedes links.'
        }
    }
}
