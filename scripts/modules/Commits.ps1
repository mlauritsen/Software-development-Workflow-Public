function Invoke-PolicyGit([string]$Root, [string[]]$Arguments) {
    $output = & git -C $Root @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Git $($Arguments[0]) failed during commit validation." }
    return $output
}

function Read-WorkItemMessage([string]$Message, [string[]]$Paths) {
    $subject = ($Message -split '\r?\n', 2)[0]
    if ($subject -cnotmatch '\A[a-z][a-z0-9-]*\((WI-[0-9]{3,})\)!?:[ \t]+\S.*\z') {
        throw 'Use a commit subject such as feat(WI-016): Enforce commit ownership.'
    }
    $id = $Matches[1]
    $owners = @($id)
    foreach ($match in [regex]::Matches($Message, '(?i)(?<![a-z0-9])WI-[0-9]+(?:-[0-9]+)?')) {
        if ($match.Value -cnotmatch '^WI-[0-9]{3,}$') { throw 'Use individual uppercase work-item IDs. Ranges are invalid.' }
        $owners += $match.Value
    }
    foreach ($path in $Paths) {
        if ($path -match '^"?records/(wi-[^/]+)(/|$)') {
            $owner = $Matches[1]
            if ($owner -cnotmatch '^WI-[0-9]{3,}$') { throw 'Invalid work-item directory in commit.' }
            $owners += $owner
        }
    }
    [pscustomobject]@{ Id = $id; Ids = @($owners | Sort-Object -Unique); Subject = $subject }
}

function Assert-CommitException($Info, $Paths, $Root, $Tree, $Date) {
    $file = "records/$($Info.Id)/commit-exception.json"
    if ($Paths -cnotcontains $file) { throw "Multiple work items detected ($($Info.Ids -join ', ')). Split the commit or document an inseparable change in $file." }
    $record = (Invoke-PolicyGit $Root @('show', "${Tree}:$file")) -join "`n" | ConvertFrom-Json
    foreach ($field in 'owner', 'reviewer', 'rationale') {
        if ($record.$field -isnot [string] -or [string]::IsNullOrWhiteSpace($record.$field) -or $record.$field -match '^(TODO|TBD|pending)$') {
            throw "Missing commit exception $field."
        }
    }
    $expiry = [DateTime]::ParseExact($record.expires, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
    if ($record.subject -cne $Info.Subject -or $record.ids -isnot [array] -or
        ($record.ids | Sort-Object) -join ',' -cne ($Info.Ids -join ',') -or $expiry.Date -lt $Date.Date) {
        throw 'Commit exception expired or does not match this subject and all affected IDs.'
    }
}

function Test-WorkItemTree($Root, $Tree, $Message, $Paths, $Date) {
    $info = Read-WorkItemMessage $Message $Paths
    if ($info.Ids.Count -gt 1) { Assert-CommitException $info $Paths $Root $Tree $Date }
    foreach ($owner in $info.Ids) {
        $path = "records/$owner/work-item.md"
        $line = Invoke-PolicyGit $Root @('ls-tree', '-l', $Tree, '--', $path)
        if (!$line -or $line -cnotmatch '^100(644|755) blob [0-9a-f]+ +[1-9][0-9]*\t') {
            throw "Missing or empty $path in this commit. Stage the work-item record first."
        }
    }
    return $info
}

function Get-CommitOwnership([string]$Root, [string]$Revision) {
    if ($Revision -cnotmatch '\A(?:[0-9a-f]{40}|[0-9a-f]{64})\z') { throw 'Supply a full Git commit SHA.' }
    $content = @(Invoke-PolicyGit $Root @('show', '-s', '--format=%ct%n%B', $Revision, '--'))
    $message = $content[1..($content.Count - 1)] -join "`n"
    $date = [DateTimeOffset]::FromUnixTimeSeconds([long]$content[0]).UtcDateTime
    $paths = @(Invoke-PolicyGit $Root @('diff-tree', '--root', '--no-commit-id', '-r', '--no-renames', '--name-only', $Revision, '--', 'records'))
    Test-WorkItemTree $Root $Revision $message $paths $date
}
