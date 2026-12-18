function Get-StageState($State, [string]$Name) { return $state.stages | Where-Object { $_.id -ceq $Name } }
function Get-InputFingerprint($State, $StagePlan) {
    $parts = @($State.definitionHash, $State.workflowPackage.fingerprint, $State.runId, $State.workItemId,
        $State.riskTier, $StagePlan.id, (Get-StageState $State $StagePlan.id).revision)
    if ($state.requireTraceability) { $parts += 'traceability-v1' }
    foreach ($document in $state.context) { $parts += $document.sha256 }
    foreach ($dependency in $StagePlan.dependsOn) {
        $result = (Get-StageState $State $dependency).result
        $parts += $result.attemptId
        $parts += $result.inputFingerprint
        foreach ($artifact in $result.artifacts) { $parts += $artifact.sha256 }
    }
    return Get-TextHash ($parts -join '|')
}

function Get-ReadyStages($State, $Plan) {
    $ready = @($plan.stages | Where-Object {
        $candidate = $_
        (Get-StageState $State $candidate.id).status -eq 'pending' -and @($candidate.dependsOn | Where-Object { (Get-StageState $State $_).status -ne 'completed' }).Count -eq 0
    })
    $readyIds = @($ready | ForEach-Object { $_.id })
    return $readyIds
}

function Reset-WorkflowStage($State, $Plan, $Stage, $Reason) {
    Assert-Text $Reason 'Reopen reason'
    $affected = @($Stage)
    foreach ($item in $plan.stages) {
        if (@($item.dependsOn | Where-Object { $affected -contains $_ }).Count -gt 0) { $affected += $item.id }
    }
    foreach ($name in ($affected | Select-Object -Unique)) {
        $entry = Get-StageState $State $name
        $entry.status = 'pending'
        $entry.result = $null
        $entry.revision++
        $entry.reworkReason = $Reason
    }
    $state.history = @($state.history) + @([pscustomobject]@{ event = 'reopen'; stageId = $Stage; reason = $Reason; affectedStages = @($affected | Select-Object -Unique); atUtc = [DateTime]::UtcNow.ToString('o'); artifacts = @() })
    return $affected
}
