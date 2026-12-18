function Get-PstackIntegration([string]$WorkflowRoot, [string[]]$StageIds) {
    $snapshotRoot = Join-Path $WorkflowRoot 'third_party/pstack'
    $lockPath = Join-Path $WorkflowRoot 'third_party/pstack.lock.json'
    $mapPath = Join-Path $WorkflowRoot 'roles/pstack.json'
    $adapterPath = Join-Path $WorkflowRoot 'roles/pstack-adapter.md'
    $lock = [IO.File]::ReadAllText($lockPath) | ConvertFrom-Json
    $map = [IO.File]::ReadAllText($mapPath) | ConvertFrom-Json
    if ($lock.schemaVersion -ne 1 -or $lock.repository -cne 'https://github.com/cursor/plugins' -or $lock.revision -cnotmatch '^[a-f0-9]{40}$' -or $lock.archiveSha256 -cnotmatch '^[A-F0-9]{64}$' -or $lock.license -cne 'MIT' -or $lock.sourceDirectory -cne 'pstack') {
        throw 'Invalid pstack snapshot provenance.'
    }
    $files = @($lock.files)
    if ($files.Count -eq 0 -or @($files.path | Select-Object -Unique).Count -ne $files.Count -or $files.path -cnotcontains 'LICENSE') { throw 'Invalid pstack file inventory.' }
    $hashes = @{}
    foreach ($file in $files) {
        if ($file.path -cnotmatch '^(LICENSE|(?:skills|agents)/[A-Za-z0-9_./-]+)$' -or @($file.path -split '/') -contains '..' -or $file.sha256 -cnotmatch '^[A-F0-9]{64}$') { throw 'Invalid pstack snapshot path or hash.' }
        $path = Join-Path $snapshotRoot $file.path
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-WorkflowFileHash $path) -cne $file.sha256) {
            throw "Pstack snapshot changed or is missing: $($file.path). Restore the pinned bytes or review an upgrade."
        }
        $hashes[$file.path] = $file.sha256
    }
    $actual = @(Get-ChildItem -LiteralPath $snapshotRoot -Recurse -File -Force)
    if ($actual.Count -ne $files.Count) { throw 'Pstack snapshot contains untracked files; review the snapshot inventory.' }
    $stages = @($map.stages)
    if ($map.schemaVersion -ne 1 -or $stages.Count -ne $StageIds.Count -or @($stages.id | Select-Object -Unique).Count -ne $StageIds.Count) { throw 'Invalid pstack stage mapping.' }
    foreach ($stage in $stages) {
        if ($StageIds -cnotcontains $stage.id -or @($stage.skills).Count -eq 0) { throw 'Unknown or empty pstack stage mapping.' }
        $selected = @()
        foreach ($skill in $stage.skills) {
            if ($skill.name -cnotmatch '^[a-z][a-z0-9-]+$' -or [string]::IsNullOrWhiteSpace($skill.when) -or $selected -ccontains $skill.name -or -not $hashes.ContainsKey("skills/$($skill.name)/SKILL.md")) { throw 'Invalid or missing mapped pstack skill.' }
            $selected += $skill.name
        }
    }
    if (@($map.implementationPlaybooks).Count -eq 0) { throw 'Missing pstack implementation playbooks.' }
    foreach ($name in $map.implementationPlaybooks) {
        if ($name -cnotmatch '^[a-z][a-z0-9-]+$' -or -not $hashes.ContainsKey("skills/poteto-mode/playbooks/$name.md")) { throw 'Invalid or missing pstack implementation playbook.' }
    }
    $adapter = [IO.File]::ReadAllText($adapterPath, [Text.Encoding]::UTF8)
    if ([string]::IsNullOrWhiteSpace($adapter)) { throw 'Missing pstack host/role adapter.' }
    [pscustomobject]@{
        revision = $lock.revision; repository = $lock.repository; skillRoot = (Join-Path $snapshotRoot 'skills')
        adapterInstructions = $adapter; stages = $stages; hashes = $hashes; implementationPlaybooks = @($map.implementationPlaybooks)
        definitionParts = @((Get-WorkflowFileHash $lockPath), (Get-WorkflowFileHash $mapPath), (Get-WorkflowFileHash $adapterPath))
    }
}

function Get-PstackStageContext($Integration, [string]$StageId) {
    $stage = $Integration.stages | Where-Object { $_.id -ceq $StageId }
    $skills = @($stage.skills | ForEach-Object {
        [ordered]@{ name = $_.name; when = $_.when; path = (Join-Path $Integration.skillRoot "$($_.name)/SKILL.md"); sha256 = $Integration.hashes["skills/$($_.name)/SKILL.md"] }
    })
    $playbooks = @()
    if ($StageId -ceq 'software-implementation') {
        $playbooks = @($Integration.implementationPlaybooks | ForEach-Object {
            [ordered]@{ name = $_; path = (Join-Path $Integration.skillRoot "poteto-mode/playbooks/$_.md"); sha256 = $Integration.hashes["skills/poteto-mode/playbooks/$_.md"] }
        })
    }
    [ordered]@{
        repository = $Integration.repository; revision = $Integration.revision; skillRoot = $Integration.skillRoot
        adapterInstructions = $Integration.adapterInstructions; skills = $skills; implementationPlaybooks = $playbooks
    }
}
