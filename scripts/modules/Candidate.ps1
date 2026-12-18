function Get-CandidateFiles($Directory, $Prefix) {
    foreach ($file in Get-ChildItem -LiteralPath $Directory -Force -ErrorAction Stop) {
        if ($file.Name -in '.git', '.venv', '.venv-robot', '__pycache__', '.workflow-evidence', '.workflow-check-temp') { continue }
        if (!$Prefix -and $file.Name -in 'records', 'software-workflow.json') { continue }
        if ($file.Name -eq '.env' -or $file.Name -like '.env.*') { continue }
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unsupported linked candidate path: $Prefix$($file.Name)" }
        $relative = $Prefix + $file.Name
        if ($file.PSIsContainer) {
            Get-CandidateFiles $file.FullName "$relative/"
            continue
        }
        $kind = 'source'
        if ($relative -match '(^|/)(build|dist|out|bin)/') { $kind = 'build' }
        elseif ($file.Name -match '(\.lock|lock\.json|requirements.*\.txt|\.lockb)$') { $kind = 'dependency' }
        elseif ($file.Extension -in '.json', '.toml', '.ini', '.yml', '.yaml', '.psd1', '.config') { $kind = 'configuration' }
        [pscustomobject]@{ path = $relative; sha256 = Get-WorkflowFileHash $file.FullName; kind = $kind }
    }
}

function Get-WorkflowCandidate([string]$Project) {
    $commit = $null
    if (Test-Path -LiteralPath (Join-Path $Project '.git')) {
        $commit = & git -C $Project log -1 --format=%H -- . ':(exclude)records' ':(exclude)software-workflow.json' ':(exclude).workflow-evidence'
        if ($LASTEXITCODE -ne 0) { throw 'Unable to identify the candidate revision. Check Git and create the initial commit.' }
    }
    $byPath = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
    foreach ($entry in Get-CandidateFiles $Project '') { $byPath.Add($entry.path, $entry) }
    [string[]]$names = @($byPath.Keys)
    [Array]::Sort($names, [StringComparer]::Ordinal)
    $files = @(foreach ($name in $names) { $byPath[$name] })
    $tree = Get-TextHash (@($files | ForEach-Object { $_.sha256 + ' ' + $_.path }) -join "`n")
    [pscustomobject]@{
        id = Get-TextHash "$commit|$tree"
        sourceRevision = $commit
        treeHash = $tree
        files = $files
    }
}
