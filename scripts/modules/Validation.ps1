function Test-WorkflowSubmission($Submission, $Stage, $Role, $State, $Fingerprint, $StagePlan, $RunRoot, $Requirements, $Candidate, $Assurance) {
    if ($submission.schemaVersion -ne 1 -or $submission.stageId -cne $Stage -or $submission.roleId -cne $role.id) { throw 'Handoff stage/role/schema mismatch.' }
    Assert-Text $submission.actorId 'actorId'
    if ($submission.actorId -match 'ACTUAL_|REPLACE_|TODO' -or $submission.actorId -ne $submission.actorId.Trim()) { throw 'Supply the actual agent/session identity without surrounding whitespace.' }
    if (@($state.history | Where-Object { $_.actorId -eq $submission.actorId -and $_.roleId -ne $role.id }).Count -gt 0) { throw 'Role separation violation: one actor cannot submit for different roles in this run.' }
    if ($submission.inputFingerprint -cne $fingerprint) { throw 'Stale input fingerprint; obtain a fresh Brief after reviewing current inputs.' }
    if ($submission.disposition -cnotin @('ready', 'blocked')) { throw 'Disposition must be ready or blocked; an agent cannot grant approval.' }
    Assert-Text $submission.summary 'summary'
    foreach ($field in @('assumptions', 'findings', 'artifactPaths', 'checks')) {
        if ($null -eq $submission.$field -or $submission.$field -isnot [array]) { throw "$field must be a JSON array." }
    }
    foreach ($finding in $submission.findings) {
        Assert-Text $finding.id 'Finding ID'; Assert-Text $finding.description 'Finding description'
        if ($finding.blocking -isnot [bool] -or $finding.status -cnotin @('open', 'resolved')) { throw 'Findings require Boolean blocking and open/resolved status.' }
        if ($submission.disposition -eq 'ready' -and $finding.blocking -and $finding.status -eq 'open') { throw 'Open blocking findings cannot be ready.' }
    }
    $requiredOutput = "stages/$Stage/$($stagePlan.output)"
    if ($submission.artifactPaths -cnotcontains $requiredOutput) { throw "Missing required output: $requiredOutput" }
    if (@($submission.artifactPaths | Select-Object -Unique).Count -ne $submission.artifactPaths.Count) { throw 'Duplicate artifact paths.' }
    $artifactSources = @()
    foreach ($relative in $submission.artifactPaths) {
        Assert-Text $relative 'Artifact path'
        if (-not $relative.StartsWith("stages/$Stage/", [StringComparison]::Ordinal)) { throw 'Artifacts must belong to the assigned stage directory.' }
        $path = Resolve-ContainedPath (Join-Path $runRoot "stages/$Stage") $relative.Substring("stages/$Stage/".Length)
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).Length -eq 0) { throw "Missing or empty artifact: $relative" }
        $artifactSources += [pscustomobject]@{ source = $relative; path = $path }
    }
    if ($submission.disposition -eq 'ready' -and $stagePlan.requiresExecutedChecks -and $submission.checks.Count -eq 0) { throw 'This stage requires actually executed checks and evidence.' }
    foreach ($check in $submission.checks) {
        Assert-Text $check.command 'Check command'; Assert-Text $check.evidence 'Check evidence'
        if ($check.exitCode -isnot [int] -and $check.exitCode -isnot [long]) { throw 'Check exitCode must be an integer from actual execution.' }
        if ($submission.artifactPaths -cnotcontains $check.evidence) { throw 'Check evidence must be included in artifactPaths.' }
        if ($submission.disposition -eq 'ready' -and $check.exitCode -ne 0) { throw 'A failed check cannot be ready.' }
    }
    if ($state.requireTraceability) {
        if ($submission.trace -isnot [array] -or $submission.trace.Count -ne $requirements.Count) { throw 'Trace must include one entry per captured requirement.' }
        foreach ($requirement in $requirements) {
            $matchesForRequirement = @($submission.trace | Where-Object { $_.requirementId -ceq $requirement.id })
            if ($matchesForRequirement.Count -ne 1) { throw "Trace is missing or duplicates $($requirement.id)." }
            $link = $matchesForRequirement[0]
            Assert-Text $link.rationale "Trace rationale for $($requirement.id)"
            if ($link.status -cnotin @('addressed', 'not-applicable', 'blocked') -or ($submission.disposition -ceq 'ready' -and $link.status -ceq 'blocked')) { throw "Invalid trace status for $($requirement.id)." }
            if ($link.evidencePaths -isnot [array] -or $link.evidencePaths.Count -eq 0) { throw "Trace evidence is required for $($requirement.id)." }
            foreach ($evidencePath in $link.evidencePaths) {
                if ($submission.artifactPaths -cnotcontains $evidencePath) { throw "Trace evidence must reference an included stage artifact: $evidencePath" }
            }
            if ($submission.disposition -ceq 'ready' -and $Stage -ceq 'software-implementation' -and $link.status -cne 'addressed') {
                throw "Implementation coverage missing for $($requirement.id)."
            }
            if ($submission.disposition -ceq 'ready' -and $Stage -ceq 'test-execution') {
                if ($link.status -cne 'addressed' -or @($submission.checks | Where-Object { $link.evidencePaths -ccontains $_.evidence }).Count -eq 0) {
                    throw "Test-execution trace must link an executed check for $($requirement.id)."
                }
            }
        }
        $submission | Add-Member -Force -NotePropertyName tracePredecessors -NotePropertyValue @($stagePlan.dependsOn | ForEach-Object {
            [ordered]@{ stageId = $_; attemptId = (Get-StageState $State $_).result.attemptId }
        })
    }
    if ($submission.disposition -ceq 'ready') {
        if ($Candidate -and $submission.candidateId -cne $Candidate.id) { throw 'Stale candidate identity. Obtain a current candidate and rerun checks.' }
        if ($State.requireTraceability -and $Stage -ceq 'software-implementation') {
            $project = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $RunRoot))
            if (Test-Path -LiteralPath (Join-Path $project '.git')) {
                if (!$Candidate.sourceRevision) { throw 'Commit the candidate source before a ready implementation handoff.' }
                $ownership = Get-CommitOwnership $project $Candidate.sourceRevision
                if ($ownership.Ids -cnotcontains $State.workItemId) { throw 'Candidate commit belongs to another work item.' }
                $dirty = Invoke-PolicyGit $project @('status', '--porcelain', '--untracked-files=normal', '--', '.', ':(exclude)records', ':(exclude).workflow-evidence', ':(exclude)software-workflow.json')
                if ($dirty) { throw 'Commit all candidate changes before a ready implementation handoff.' }
            }
        }
        if ($stagePlan.requiresExecutedChecks) {
            if ($submission.toolVersions -isnot [array] -or !$submission.toolVersions.Count) { throw 'Report check tool names and versions.' }
            foreach ($version in $submission.toolVersions) { Assert-Text $version 'Tool version' }
        }
        if ($Stage -ceq 'devsecops-verification') {
            $evidence = $artifactSources | Where-Object { $_.source -ceq $Assurance.requiredArtifact }
            if (!$evidence -or $submission.checks.evidence -cnotcontains $Assurance.requiredArtifact) {
                throw 'DevSecOps verification requires executed security-report.json evidence.'
            }
            $report = [IO.File]::ReadAllText($evidence.path) | ConvertFrom-Json
            $revision = $Candidate.sourceRevision
            if (!$revision) { $revision = $Candidate.treeHash }
            if (!$revision -or $report.schemaVersion -ne 1 -or $report.sourceRevision -isnot [string] -or $report.sourceRevision -cne $revision -or
                $report.passed -isnot [bool] -or !$report.passed -or $report.checks -isnot [pscustomobject]) {
                throw 'Failed or stale security report. Verify the exact candidate.'
            }
            if ($report.findings -isnot [array] -or $report.exceptions -isnot [array] -or $report.errors.PSObject.Properties.Name) {
                throw 'Incomplete security report or scanner errors.'
            }
            foreach ($finding in $report.findings) {
                if ($finding.blocking -isnot [bool]) { throw 'Invalid security finding.' }
                if (!$finding.blocking) { continue }
                $waivers = @($report.exceptions | Where-Object { $_.fingerprint -ceq $finding.fingerprint })
                if ($finding.excepted -isnot [bool] -or !$finding.excepted -or $finding.fingerprint -cnotmatch '^[0-9a-f]{64}$' -or $waivers.Count -ne 1) {
                    throw 'Blocking finding lacks a scoped exception.'
                }
                foreach ($field in 'owner', 'reason', 'approval') { Assert-Text $waivers[0].$field "Exception $field" }
                $expiry = [DateTime]::ParseExact($waivers[0].expires, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
                if ($expiry.Date -lt [DateTime]::UtcNow.Date) { throw 'Expired exception. Repeat security verification.' }
            }
            $required = @('sast', 'secrets', 'dependencies', 'licenses', 'iac', 'sbom')
            if ($Candidate.files.path -cmatch '(^|/)(Dockerfile|Containerfile)$') { $required += 'image' }
            foreach ($name in $required) {
                if ($report.checks.$name -isnot [string] -or $report.checks.$name -cne 'passed') { throw "Missing or failed mandatory security check: $name" }
            }
            foreach ($result in $report.checks.PSObject.Properties) {
                if ($result.Value -isnot [string] -or $result.Value -cne 'passed') { throw "Unresolved security check: $($result.Name)" }
            }
        }
        if ($Assurance.requiredArtifact -and $submission.artifactPaths -cnotcontains $Assurance.requiredArtifact) {
            throw "Tier $($state.riskTier) requires $($Assurance.requiredArtifact)."
        }
    }
    return $artifactSources
}
