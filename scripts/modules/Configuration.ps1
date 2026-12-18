function Get-WorkflowDefinition([string]$Root) {
    $plan = Get-Content -LiteralPath (Join-Path $root 'roles/workflow.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $handoffTemplate = Get-Content -LiteralPath (Join-Path $root 'templates/role-handoff.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($handoffTemplate.schemaVersion -ne 1 -or $handoffTemplate.disposition -cne 'blocked') { throw 'Expected a schema 1 handoff template defaulting to blocked.' }
    $expectedRoles = @('devsecops-engineer', 'system-engineer', 'safety-engineer', 'security-engineer', 'software-engineer', 'quality-assurance', 'test-engineer', 'configuration-manager')
    $stageRoles = [ordered]@{
        'devsecops-design' = 'devsecops-engineer'; 'devsecops-implementation' = 'devsecops-engineer'; 'devsecops-verification' = 'devsecops-engineer'
        'system-definition' = 'system-engineer'; 'safety-analysis' = 'safety-engineer'; 'security-analysis' = 'security-engineer'
        'test-design' = 'test-engineer'; 'quality-plan' = 'quality-assurance'; 'configuration-baseline' = 'configuration-manager'
        'software-implementation' = 'software-engineer'; 'test-execution' = 'test-engineer'
        'safety-review' = 'safety-engineer'; 'security-review' = 'security-engineer'
        'quality-review' = 'quality-assurance'; 'configuration-release' = 'configuration-manager'
    }
    $requiredDependencies = @{
        'devsecops-design' = @('security-analysis', 'safety-analysis', 'test-design')
        'devsecops-implementation' = @('configuration-baseline', 'devsecops-design')
        'devsecops-verification' = @('software-implementation', 'test-execution')
        'system-definition' = @(); 'safety-analysis' = @('system-definition'); 'security-analysis' = @('system-definition')
        'test-design' = @('safety-analysis', 'security-analysis'); 'quality-plan' = @('test-design', 'devsecops-design')
        'configuration-baseline' = @('quality-plan'); 'software-implementation' = @('configuration-baseline', 'devsecops-implementation')
        'test-execution' = @('software-implementation'); 'safety-review' = @('test-execution', 'devsecops-verification'); 'security-review' = @('test-execution', 'devsecops-verification')
        'quality-review' = @('safety-review', 'security-review'); 'configuration-release' = @('quality-review')
    }
    if ($plan.schemaVersion -ne 1 -or @($plan.roles).Count -ne 8 -or @($plan.stages).Count -ne 15) { throw 'Expected schema 1, eight roles, and fifteen stages.' }
    if (@($plan.roles.id | Select-Object -Unique).Count -ne 8) { throw 'Duplicate role IDs.' }
    $definitionParts = @((Get-WorkflowFileHash (Join-Path $root 'roles/workflow.json')))
    foreach ($role in $plan.roles) {
        if ($expectedRoles -cnotcontains $role.id -or $role.brief -cne "roles/$($role.id).md") { throw "Unknown role or brief: $($role.id)" }
        Assert-Text $role.name 'Role name'
        $briefPath = Resolve-ContainedPath $root $role.brief
        if (-not (Test-Path -LiteralPath $briefPath -PathType Leaf) -or (Get-Item -LiteralPath $briefPath).Length -eq 0) { throw "Missing or empty role brief: $($role.brief)" }
        $definitionParts += Get-WorkflowFileHash $briefPath
    }
    $seen = @()
    foreach ($item in $plan.stages) {
        if (-not $stageRoles.Contains($item.id) -or $item.role -cne $stageRoles[$item.id] -or $seen -contains $item.id) { throw "Invalid stage or role assignment: $($item.id)" }
        Assert-Text $item.task 'Stage task'
        if ($item.output -cnotmatch '^[a-z0-9-]+\.md$') { throw 'Stage output must be a Markdown filename.' }
        if ($item.requiresExecutedChecks -isnot [bool]) { throw 'requiresExecutedChecks must be Boolean.' }
        if ($item.id -in @('software-implementation', 'test-execution', 'devsecops-implementation', 'devsecops-verification') -and -not $item.requiresExecutedChecks) { throw 'Implementation and execution require executed checks.' }
        foreach ($dependency in @($item.dependsOn)) {
            if ($seen -cnotcontains $dependency) { throw "Stage dependency is unknown, cyclic, or out of order: $dependency" }
        }
        foreach ($dependency in $requiredDependencies[$item.id]) {
            if (@($item.dependsOn) -cnotcontains $dependency) { throw "Required handoff missing: $($item.id) needs $dependency" }
        }
        $seen += $item.id
    }
    $pstack = Get-PstackIntegration $root @($plan.stages.id)
    $definitionParts += $pstack.definitionParts
    $definitionHash = Get-TextHash ($definitionParts -join '|')
    [pscustomobject]@{ plan = $plan; template = $handoffTemplate; pstack = $pstack; hash = $definitionHash }
}
