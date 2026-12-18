function Resolve-ContainedPath([string]$Base, [string]$Relative) {
    if ([string]::IsNullOrWhiteSpace($Relative) -or [IO.Path]::IsPathRooted($Relative) -or $Relative.Contains('\')) {
        throw 'Use a nonempty relative path with forward slashes.'
    }
    $full = [IO.Path]::GetFullPath((Join-Path $Base $Relative))
    $prefix = [IO.Path]::GetFullPath($Base).TrimEnd([char[]]@('/', '\')) + [IO.Path]::DirectorySeparatorChar
    $comparison = [StringComparison]::Ordinal
    if ([IO.Path]::DirectorySeparatorChar -eq '\') { $comparison = [StringComparison]::OrdinalIgnoreCase }
    if (-not $full.StartsWith($prefix, $comparison)) { throw "Path escapes its assigned directory: $Relative" }
    return $full
}

function Get-TextHash([string]$Text) {
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($algorithm.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text)))).Replace('-', '') }
    finally { $algorithm.Dispose() }
}

function Assert-Text($Value, [string]$Name) {
    if ($Value -isnot [string] -or [string]::IsNullOrWhiteSpace($Value)) { throw "$Name must be a nonempty string." }
}

function Assert-WorkflowEvidence($State, $RunRoot) {
    foreach ($document in @($state.context) + @($state.history | ForEach-Object { $_.artifacts })) {
        $path = Resolve-ContainedPath $runRoot $document.path
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-WorkflowFileHash $path) -cne $document.sha256) { throw "Captured evidence changed or is missing: $($document.path). Restore it; do not edit historical evidence." }
    }
}

function Save-WorkflowAttempt($Submission, $ArtifactSources, $Stage, $Role, $Fingerprint, $RunRoot, $Candidate) {
    $attemptId = [Guid]::NewGuid().ToString('N')
    $archive = Join-Path $runRoot "history/$attemptId"
    $null = New-Item -ItemType Directory -Path $archive
    $artifacts = @()
    $index = 0
    foreach ($artifact in $artifactSources) {
        $relative = "history/$attemptId/$index-$([IO.Path]::GetFileName($artifact.path)).txt"
        Copy-Item -LiteralPath $artifact.path -Destination (Join-Path $runRoot $relative)
        $artifacts += [pscustomobject]@{ source = $artifact.source; path = $relative; sha256 = (Get-WorkflowFileHash (Join-Path $runRoot $relative)) }
        $index++
    }
    if ($Candidate) {
        $manifest = "history/$attemptId/candidate.json"
        Write-WorkflowJson (Join-Path $RunRoot $manifest) $Candidate
        $artifacts += [pscustomobject]@{ source = 'candidate manifest'; path = $manifest; sha256 = (Get-WorkflowFileHash (Join-Path $RunRoot $manifest)) }
    }
    $handoffRelative = "history/$attemptId/handoff.json"
    [IO.File]::WriteAllText((Join-Path $runRoot $handoffRelative), ($submission | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding($false)))
    $artifacts += [pscustomobject]@{ source = 'submitted handoff'; path = $handoffRelative; sha256 = (Get-WorkflowFileHash (Join-Path $runRoot $handoffRelative)) }
    $record = [pscustomobject]@{ candidateId = $submission.candidateId; attemptId = $attemptId; stageId = $Stage; roleId = $role.id; actorId = $submission.actorId; disposition = $submission.disposition; summary = $submission.summary; inputFingerprint = $fingerprint; atUtc = [DateTime]::UtcNow.ToString('o'); artifacts = $artifacts }
    return $record
}
