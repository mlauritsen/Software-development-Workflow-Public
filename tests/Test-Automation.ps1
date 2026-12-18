[CmdletBinding()]
param([string]$RepositoryRoot)

$ErrorActionPreference = 'Stop'
if (-not $RepositoryRoot) { $RepositoryRoot = Split-Path -Parent $PSScriptRoot }
$root = (Resolve-Path -LiteralPath $RepositoryRoot).Path
$shell = (Get-Process -Id $PID).Path
$scratchParent = Join-Path ([IO.Path]::GetTempPath()) 'software-workflow-tests'
$scratch = Join-Path $scratchParent ([Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $scratch -Force
$failures = New-Object 'System.Collections.Generic.List[string]'
$script:passed = 0

function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}

function Invoke-Script([string]$Path, [string[]]$Parameters) {
    try {
        $ErrorActionPreference = 'Continue'
        $output = @(& $shell -NoProfile -ExecutionPolicy Bypass -File $Path @Parameters 2>&1 | ForEach-Object { "$_" })
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = 'Stop' }
    return [pscustomobject]@{ ExitCode = $code; Output = ($output -join "`n") }
}

function New-Fixture {
    $destination = Join-Path $scratch ([Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $destination
    foreach ($entry in @('README.md', 'LICENSE', 'CHANGELOG.md', 'AGENTS.md', 'CONTRIBUTING.md', '.gitignore', '.gitattributes', 'requirements-robot.txt', 'workflow-package.json', 'docs', 'templates', 'examples', 'records', '.github', 'scripts', 'tests', 'roles', 'skills', 'third_party')) {
        Copy-Item -LiteralPath (Join-Path $root $entry) -Destination $destination -Recurse -Force
    }
    return $destination
}

function Invoke-Checker([string]$Fixture) {
    return Invoke-Script (Join-Path $root 'scripts/Test-Workflow.ps1') @('-RepositoryRoot', $Fixture)
}

function New-GeneratorFixture {
    $destination = Join-Path $scratch ([Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $destination
    Copy-Item -LiteralPath (Join-Path $root 'templates') -Destination $destination -Recurse
    $null = New-Item -ItemType Directory -Path (Join-Path $destination 'records')
    return $destination
}

function Invoke-Generator([string]$Fixture, [string]$Id, [string]$Title = 'Synthetic acceptance probe') {
    return Invoke-Script (Join-Path $root 'scripts/New-WorkItem.ps1') @('-RepositoryRoot', $Fixture, '-Id', $Id, '-Title', $Title)
}

function Test-Case([string]$Name, [scriptblock]$Body) {
    try {
        & $Body
        $script:passed++
        Write-Output "PASS: $Name"
    } catch {
        $failures.Add("${Name}: $($_.Exception.Message)")
        Write-Output "FAIL: ${Name}: $($_.Exception.Message)"
    }
}

function New-RunnerFixture([int]$WorkflowExit = 0) {
    $destination = Join-Path $scratch ([Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path (Join-Path $destination 'scripts') -Force
    $null = New-Item -ItemType Directory -Path (Join-Path $destination 'tests') -Force
    [IO.File]::WriteAllText((Join-Path $destination 'scripts/Test-Workflow.ps1'), "param([string]`$RepositoryRoot)`nWrite-Output 'synthetic workflow check'`nexit $WorkflowExit")
    [IO.File]::WriteAllText((Join-Path $destination 'tests/Test-Automation.ps1'), "param([string]`$RepositoryRoot)`nWrite-Output 'synthetic automation check'`nexit 0")
    return $destination
}

function Invoke-RoleWorkflow([string]$Fixture, [string[]]$Parameters) {
    return Invoke-Script (Join-Path $root 'scripts/Invoke-AIWorkflow.ps1') (@('-RepositoryRoot', $Fixture) + $Parameters)
}

function New-RoleFixture([switch]$Trace) {
    $destination = Join-Path $scratch ([Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path (Join-Path $destination 'records/WI-777') -Force
    Copy-Item -LiteralPath (Join-Path $root 'roles') -Destination $destination -Recurse
    Copy-Item -LiteralPath (Join-Path $root 'third_party') -Destination $destination -Recurse
    Copy-Item -LiteralPath (Join-Path $root 'templates') -Destination $destination -Recurse
    [IO.File]::WriteAllText((Join-Path $destination 'records/WI-777/work-item.md'), '# Synthetic role-flow fixture; no product assessment or approval')
    $arguments = @('-Action', 'Initialize', '-Id', 'WI-777', '-RiskTier', 'A')
    if (!$Trace) {
        [IO.File]::WriteAllText((Join-Path $destination 'records/WI-777/requirements.md'), '| REQ-001 | Fixture | Validate test flow |')
    }
    if ($Trace) {
        [IO.File]::WriteAllText((Join-Path $destination 'records/WI-777/requirements.md'), "| REQ-001 | Synthetic stakeholder interview | Export includes the header row |`n| REQ-002 | Derived | Header uses UTF8 | derived-from=REQ-001 |")
        $arguments += '-RequireTraceability'
    }
    $initialized = Invoke-RoleWorkflow $destination $arguments
    Assert-True ($initialized.ExitCode -eq 0) $initialized.Output
    return $destination
}

function New-RoleSubmission([string]$Fixture, [string]$StageName, [string]$Disposition = 'ready') {
    $briefResult = Invoke-RoleWorkflow $Fixture @('-Action', 'Brief', '-Id', 'WI-777', '-Stage', $StageName)
    Assert-True ($briefResult.ExitCode -eq 0) $briefResult.Output
    $brief = $briefResult.Output | ConvertFrom-Json
    Assert-True (@($brief.pstack.skills).Count -gt 0 -and $brief.pstack.adapterInstructions.Length -gt 0) 'Role brief omitted pstack routing/adapter.'
    foreach ($skill in $brief.pstack.skills) {
        Assert-True ((Get-FileHash -LiteralPath $skill.path).Hash -ceq $skill.sha256) 'Role brief referenced changed pstack bytes.'
    }
    if ($StageName -eq 'software-implementation') {
        Assert-True (@($brief.pstack.implementationPlaybooks).Count -eq 4) 'Implementation brief omitted task playbooks.'
        foreach ($playbook in $brief.pstack.implementationPlaybooks) {
            Assert-True ((Get-FileHash -LiteralPath $playbook.path).Hash -ceq $playbook.sha256) 'Implementation playbook reference was not pinned.'
        }
    } else {
        Assert-True (@($brief.pstack.implementationPlaybooks).Count -eq 0) 'A reviewer received implementation playbooks.'
    }
    $submission = $brief.handoffTemplate
    $submission.actorId = 'synthetic-context-' + $brief.roleId
    $submission.disposition = $Disposition
    $submission.summary = 'Synthetic state-machine test, not actual engineering work or executed product checks.'
    $artifact = Join-Path $brief.runRoot $brief.requiredOutput
    [IO.File]::WriteAllText($artifact, "Synthetic artifact for $StageName. No product approval is represented.")
    if ($submission.PSObject.Properties['trace']) {
        foreach ($link in $submission.trace) {
            $link.status = 'addressed'
            $link.rationale = 'Synthetic stage coverage for the captured export requirement.'
            $link.evidencePaths = @($brief.requiredOutput)
        }
    }
    if ($StageName -in @('software-implementation', 'test-execution', 'devsecops-implementation', 'devsecops-verification')) {
        $submission.toolVersions = @('synthetic 1.0')
        $submission.checks = @([pscustomobject]@{ command = 'synthetic fixture command'; exitCode = 0; evidence = $brief.requiredOutput })
    }
    if ($StageName -eq 'devsecops-verification') {
        $securityReport = @{
            schemaVersion = 1; sourceRevision = (& git -C $Fixture rev-parse HEAD); passed = $true
            errors = @{}; findings = @(); exceptions = @()
            checks = @{ sast = 'passed'; secrets = 'passed'; dependencies = 'passed'; licenses = 'passed'; iac = 'passed'; sbom = 'passed' }
        }
        $file = $brief.assurance.requiredArtifact
        [IO.File]::WriteAllText((Join-Path $brief.runRoot $file), ($securityReport | ConvertTo-Json))
        $submission.checks[0].evidence = $file
    }
    return $submission
}

function Submit-RoleFixture([string]$Fixture, $Submission) {
    $path = Join-Path $Fixture 'records/submission.json'
    [IO.File]::WriteAllText($path, ($Submission | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding($false)))
    return Invoke-RoleWorkflow $Fixture @('-Action', 'Submit', '-Id', 'WI-777', '-Stage', $Submission.stageId, '-SubmissionPath', $path)
}

function Complete-RoleFixture([string]$Fixture, [string]$StageName) {
    $submission = New-RoleSubmission $Fixture $StageName
    $result = Submit-RoleFixture $Fixture $submission
    Assert-True ($result.ExitCode -eq 0) $result.Output
}

try {
    Test-Case 'CHK-001 valid kit passes' {
        $result = Invoke-Checker (New-Fixture)
        Assert-True ($result.ExitCode -eq 0) $result.Output
    }
    Test-Case 'CHK-002 missing required file fails' {
        $fixture = New-Fixture
        Remove-Item -LiteralPath (Join-Path $fixture '.gitignore') -Force
        $result = Invoke-Checker $fixture
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('Missing required file')) $result.Output
    }
    Test-Case 'CHK-003 empty required file fails' {
        $fixture = New-Fixture
        [IO.File]::WriteAllText((Join-Path $fixture 'README.md'), '')
        $result = Invoke-Checker $fixture
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('Empty required file')) $result.Output
    }
    Test-Case 'CHK-004 broken encoded local link fails' {
        $fixture = New-Fixture
        Add-Content -LiteralPath (Join-Path $fixture 'README.md') -Value '[Broken](docs/nonexistent%20file.md)'
        $result = Invoke-Checker $fixture
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('Broken local link')) $result.Output
    }
    Test-Case 'CHK-005 incorrect filename case fails on every platform' {
        $fixture = New-Fixture
        Add-Content -LiteralPath (Join-Path $fixture 'README.md') -Value '[Wrong case](docs/01-OPERATING-MODEL.md)'
        $result = Invoke-Checker $fixture
        Assert-True ($result.ExitCode -ne 0) 'Incorrect filename case passed.'
    }
    Test-Case 'CHK-006 invalid generator syntax fails' {
        $fixture = New-Fixture
        [IO.File]::WriteAllText((Join-Path $fixture 'scripts/New-WorkItem.ps1'), '{')
        $result = Invoke-Checker $fixture
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('PowerShell syntax error')) $result.Output
    }
    Test-Case 'CHK-007 nested scripts are parsed' {
        $fixture = New-Fixture
        $null = New-Item -ItemType Directory -Path (Join-Path $fixture 'scripts/nested')
        [IO.File]::WriteAllText((Join-Path $fixture 'scripts/nested/Broken.ps1'), '{')
        $result = Invoke-Checker $fixture
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('Broken.ps1')) $result.Output
    }
    Test-Case 'CHK-008 existing targets outside the repository fail' {
        $fixture = New-Fixture
        [IO.File]::WriteAllText((Join-Path $scratch 'outside.md'), 'Synthetic outside target')
        Add-Content -LiteralPath (Join-Path $fixture 'README.md') -Value '[Outside](../outside.md)'
        $result = Invoke-Checker $fixture
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('must stay in the repository')) $result.Output
    }
    Test-Case 'CHK-009 encoded spaces and root-relative links resolve' {
        $fixture = New-Fixture
        [IO.File]::WriteAllText((Join-Path $fixture 'docs/space probe.md'), 'Synthetic link target')
        Add-Content -LiteralPath (Join-Path $fixture 'README.md') -Value "[Space](docs/space%20probe.md)`n[Root](/docs/01-operating-model.md)`n[Anchor](#unchecked-heading)`n[External](https://example.invalid/)"
        $result = Invoke-Checker $fixture
        Assert-True ($result.ExitCode -eq 0) $result.Output
    }
    Test-Case 'GEN-001 generation creates five linked records with literal substitutions' {
        $fixture = New-Fixture
        $id = 'WI-' + [DateTime]::UtcNow.Ticks.ToString()
        $title = 'Synthetic [title] with $literal & spaces'
        $result = Invoke-Generator $fixture $id $title
        Assert-True ($result.ExitCode -eq 0) $result.Output
        $files = @(Get-ChildItem -LiteralPath (Join-Path $fixture "records/$id") -File)
        Assert-True ($files.Count -eq 5) 'Expected five records.'
        $body = [IO.File]::ReadAllText((Join-Path $fixture "records/$id/work-item.md"))
        Assert-True ($body.Contains("# ${id}: $title")) 'The title or ID was altered.'
        foreach ($file in $files) {
            Assert-True (-not ([IO.File]::ReadAllText($file.FullName) -match '\{\{(WORK_ITEM_ID|TITLE)\}\}')) "Unresolved substitution: $($file.Name)"
        }
        $checked = Invoke-Checker $fixture
        Assert-True ($checked.ExitCode -eq 0) $checked.Output
    }
    Test-Case 'GEN-002 duplicate generation preserves every existing file' {
        $fixture = New-GeneratorFixture
        $first = Invoke-Generator $fixture 'WI-902'
        Assert-True ($first.ExitCode -eq 0) $first.Output
        $files = @(Get-ChildItem -LiteralPath (Join-Path $fixture 'records/WI-902') -File | Sort-Object Name)
        $before = @($files | Get-FileHash | ForEach-Object { $_.Hash }) -join ','
        $second = Invoke-Generator $fixture 'WI-902' 'Replacement title'
        $after = @($files | Get-FileHash | ForEach-Object { $_.Hash }) -join ','
        Assert-True ($second.ExitCode -ne 0 -and $second.Output.Contains('Refusing to overwrite')) $second.Output
        Assert-True ($before -eq $after) 'Existing records changed.'
    }
    Test-Case 'GEN-003 invalid IDs cannot create a bundle or escape records' {
        $fixture = New-GeneratorFixture
        $originalDirectories = @(Get-ChildItem -LiteralPath (Join-Path $fixture 'records') -Directory).Count
        foreach ($id in @('wi-903', 'WI-12', 'BAD-903', '../WI-903', 'WI-903/child')) {
            $result = Invoke-Generator $fixture $id
            Assert-True ($result.ExitCode -ne 0) "Invalid ID accepted: $id"
        }
        Assert-True (@(Get-ChildItem -LiteralPath (Join-Path $fixture 'records') -Directory).Count -eq $originalDirectories) 'Invalid ID created a directory.'
    }
    Test-Case 'GEN-004 blank and multiline titles fail before writing' {
        $fixture = New-GeneratorFixture
        foreach ($title in @('   ', "first`nsecond", "first`rsecond")) {
            $result = Invoke-Generator $fixture 'WI-904' $title
            Assert-True ($result.ExitCode -ne 0) 'Invalid title accepted.'
        }
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $fixture 'records/WI-904'))) 'Invalid title created a bundle.'
    }
    Test-Case 'GEN-005 missing template creates no partial bundle' {
        $fixture = New-GeneratorFixture
        Remove-Item -LiteralPath (Join-Path $fixture 'templates/release.md')
        $result = Invoke-Generator $fixture 'WI-905'
        Assert-True ($result.ExitCode -ne 0) 'Missing template accepted.'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $fixture 'records/WI-905'))) 'Partial bundle created.'
    }
    Test-Case 'GEN-006 IDs remain distinct across the three-digit boundary' {
        $fixture = New-GeneratorFixture
        foreach ($id in @('WI-999', 'WI-1000')) {
            $result = Invoke-Generator $fixture $id
            Assert-True ($result.ExitCode -eq 0) $result.Output
            $body = [IO.File]::ReadAllText((Join-Path $fixture "records/$id/requirements.md"))
            Assert-True ($body.Contains($id)) "Wrong ID in $id requirements."
        }
    }
    Test-Case 'RUN-001 successful verification records commands, source hashes, revision, and results' {
        $fixture = New-RunnerFixture
        $reportPath = Join-Path $fixture 'report.json'
        $result = Invoke-Script (Join-Path $root 'scripts/Invoke-Verification.ps1') @('-RepositoryRoot', $fixture, '-ReportPath', $reportPath, '-SourceRevision', 'synthetic-revision')
        Assert-True ($result.ExitCode -eq 0) $result.Output
        $report = Get-Content -LiteralPath $reportPath -Raw | ConvertFrom-Json
        Assert-True ($report.passed -and $report.checks.Count -eq 2) 'Missing successful check results.'
        Assert-True ($report.sourceRevision -eq 'synthetic-revision') 'Revision missing.'
        Assert-True ($report.powershellVersion -eq $PSVersionTable.PSVersion.ToString()) 'Child used a different runtime.'
        Assert-True ($report.sourceFiles.Count -eq 2) 'Expected hashes for both synthetic scripts.'
        foreach ($file in $report.sourceFiles) {
            Assert-True ($file.sha256 -eq (Get-FileHash -LiteralPath (Join-Path $fixture $file.path)).Hash) 'Evidence hash does not match input.'
        }
        Assert-True ($report.checks[0].arguments -contains '-File') 'Executed arguments missing.'
        Assert-True ($report.checks[1].output -contains 'synthetic automation check') 'Output missing.'
    }
    Test-Case 'RUN-002 a failed check fails verification and preserves both results' {
        $fixture = New-RunnerFixture 7
        $reportPath = Join-Path $fixture 'report.json'
        $result = Invoke-Script (Join-Path $root 'scripts/Invoke-Verification.ps1') @('-RepositoryRoot', $fixture, '-ReportPath', $reportPath)
        $report = Get-Content -LiteralPath $reportPath -Raw | ConvertFrom-Json
        Assert-True ($result.ExitCode -ne 0 -and -not $report.passed) 'Failure reported as success.'
        Assert-True ($report.checks[0].exitCode -eq 7 -and $report.checks[1].exitCode -eq 0) 'Failure lost or later check skipped.'
    }
    Test-Case 'RUN-003 missing command fails with diagnostic evidence' {
        $fixture = New-RunnerFixture
        Remove-Item -LiteralPath (Join-Path $fixture 'scripts/Test-Workflow.ps1')
        $reportPath = Join-Path $fixture 'report.json'
        $result = Invoke-Script (Join-Path $root 'scripts/Invoke-Verification.ps1') @('-RepositoryRoot', $fixture, '-ReportPath', $reportPath)
        $report = Get-Content -LiteralPath $reportPath -Raw | ConvertFrom-Json
        Assert-True ($result.ExitCode -ne 0 -and -not $report.passed -and $report.checks[0].exitCode -ne 0) 'Missing command passed.'
        Assert-True ($report.checks[0].output.Count -gt 0) 'Diagnostic output missing.'
    }
    Test-Case 'RUN-004 previous evidence cannot be overwritten' {
        $fixture = New-RunnerFixture
        $reportPath = Join-Path $fixture 'report.json'
        [IO.File]::WriteAllText($reportPath, 'preserved evidence')
        $result = Invoke-Script (Join-Path $root 'scripts/Invoke-Verification.ps1') @('-RepositoryRoot', $fixture, '-ReportPath', $reportPath)
        Assert-True ($result.ExitCode -ne 0) 'Existing evidence accepted.'
        Assert-True ([IO.File]::ReadAllText($reportPath) -eq 'preserved evidence') 'Previous evidence changed.'
    }
    Test-Case 'ROLE-001 plan validates eight roles and rejects a removed safety handoff' {
        $fixture = New-RoleFixture
        $result = Invoke-RoleWorkflow $fixture @('-Action', 'Validate')
        Assert-True ($result.ExitCode -eq 0) $result.Output
        $counts = $result.Output | ConvertFrom-Json
        Assert-True ($counts.roles -eq 8 -and $counts.stages -eq 15) 'Incorrect role or stage count.'
        $planPath = Join-Path $fixture 'roles/workflow.json'
        $plan = Get-Content -LiteralPath $planPath -Raw | ConvertFrom-Json
        $review = $plan.stages | Where-Object { $_.id -eq 'security-review' }
        $review.dependsOn = @('test-execution')
        [IO.File]::WriteAllText($planPath, ($plan | ConvertTo-Json -Depth 10))
        $missing = Invoke-RoleWorkflow $fixture @('-Action', 'Validate')
        Assert-True ($missing.ExitCode -ne 0 -and $missing.Output.Contains('devsecops-verification')) $missing.Output
        $review.dependsOn = @('test-execution', 'devsecops-verification')
        ($plan.stages | Where-Object { $_.id -eq 'quality-review' }).dependsOn = @('security-review')
        [IO.File]::WriteAllText($planPath, ($plan | ConvertTo-Json -Depth 10))
        $invalid = Invoke-RoleWorkflow $fixture @('-Action', 'Validate')
        Assert-True ($invalid.ExitCode -ne 0 -and $invalid.Output.Contains('Required handoff missing')) $invalid.Output
    }
    Test-Case 'ROLE-002 initialization preserves source context and refuses overwrite' {
        $fixture = New-RoleFixture
        $captured = Join-Path $fixture 'records/WI-777/ai-workflow/inputs/work-item.md.txt'
        $before = [IO.File]::ReadAllText($captured)
        [IO.File]::WriteAllText((Join-Path $fixture 'records/WI-777/work-item.md'), 'Changed live request')
        $duplicate = Invoke-RoleWorkflow $fixture @('-Action', 'Initialize', '-Id', 'WI-777', '-RiskTier', 'A')
        Assert-True ($duplicate.ExitCode -ne 0 -and [IO.File]::ReadAllText($captured) -eq $before) 'Initialization changed captured context.'
    }
    Test-Case 'ROLE-003 scheduling blocks implementation before requirements and reviews' {
        $fixture = New-RoleFixture
        $status = Invoke-RoleWorkflow $fixture @('-Action', 'Status', '-Id', 'WI-777')
        $body = $status.Output | ConvertFrom-Json
        Assert-True ($body.readyStages.Count -eq 1 -and $body.readyStages[0] -eq 'system-definition') 'Wrong initial task.'
        $early = Invoke-RoleWorkflow $fixture @('-Action', 'Brief', '-Id', 'WI-777', '-Stage', 'software-implementation')
        Assert-True ($early.ExitCode -ne 0) 'Implementation started before its dependencies.'
        $brief = Invoke-RoleWorkflow $fixture @('-Action', 'Brief', '-Id', 'WI-777', '-Stage', 'system-definition')
        $packet = $brief.Output | ConvertFrom-Json
        Assert-True ($brief.ExitCode -eq 0 -and $packet.roleBrief -is [string] -and $brief.Output.Length -lt 50000) 'Role brief is not compact plain-text JSON.'
    }
    Test-Case 'ROLE-004 different role labels cannot reuse the same actor' {
        $fixture = New-RoleFixture
        Complete-RoleFixture $fixture 'system-definition'
        $submission = New-RoleSubmission $fixture 'security-analysis'
        $submission.actorId = 'synthetic-context-system-engineer'
        $result = Submit-RoleFixture $fixture $submission
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('Role separation violation')) $result.Output
    }
    Test-Case 'ROLE-005 stale handoffs fail after upstream rework' {
        $fixture = New-RoleFixture
        Complete-RoleFixture $fixture 'system-definition'
        $stale = New-RoleSubmission $fixture 'safety-analysis'
        $reopen = Invoke-RoleWorkflow $fixture @('-Action', 'Reopen', '-Id', 'WI-777', '-Stage', 'system-definition', '-Reason', 'Synthetic requirement revision')
        Assert-True ($reopen.ExitCode -eq 0) $reopen.Output
        Complete-RoleFixture $fixture 'system-definition'
        $result = Submit-RoleFixture $fixture $stale
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('Stale input fingerprint')) $result.Output
    }
    Test-Case 'ROLE-012 identical inputs cannot reuse a handoff after direct reopen or on another run' {
        $fixture = New-RoleFixture
        $other = New-RoleFixture
        $first = New-RoleSubmission $fixture 'system-definition'
        $second = New-RoleSubmission $other 'system-definition'
        Assert-True ($first.inputFingerprint -cne $second.inputFingerprint) 'Two runs have the same fingerprint.'
        $ok = Submit-RoleFixture $fixture $first
        Assert-True ($ok.ExitCode -eq 0) $ok.Output
        $again = Invoke-RoleWorkflow $fixture @('-Action', 'Reopen', '-Id', 'WI-777', '-Stage', 'system-definition', '-Reason', 'Repeat review')
        Assert-True ($again.ExitCode -eq 0) $again.Output
        $stale = Submit-RoleFixture $fixture $first
        Assert-True ($stale.ExitCode -ne 0 -and $stale.Output.Contains('Stale input fingerprint')) $stale.Output
        $next = Invoke-RoleWorkflow $fixture @('-Action', 'Brief', '-Id', 'WI-777', '-Stage', 'system-definition')
        $brief = $next.Output | ConvertFrom-Json
        Assert-True ($brief.revision -eq 2 -and $brief.reworkReason -eq 'Repeat review') 'Missing revision/reason.'
    }
    Test-Case 'ROLE-006 missing required artifact cannot advance a stage' {
        $fixture = New-RoleFixture
        $submission = New-RoleSubmission $fixture 'system-definition'
        Remove-Item -LiteralPath (Join-Path $fixture ('records/WI-777/ai-workflow/' + $submission.artifactPaths[0]))
        $result = Submit-RoleFixture $fixture $submission
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('Missing or empty artifact')) $result.Output
    }
    Test-Case 'ROLE-007 an open blocker cannot be relabeled ready' {
        $fixture = New-RoleFixture
        $submission = New-RoleSubmission $fixture 'system-definition'
        $submission.findings = @([pscustomobject]@{ id = 'SYN-001'; description = 'Synthetic unresolved blocker'; blocking = $true; status = 'open' })
        $rejected = Submit-RoleFixture $fixture $submission
        Assert-True ($rejected.ExitCode -ne 0 -and $rejected.Output.Contains('Open blocking findings')) $rejected.Output
        $submission.disposition = 'blocked'
        $blocked = Submit-RoleFixture $fixture $submission
        Assert-True ($blocked.ExitCode -eq 0) $blocked.Output
        $status = Invoke-RoleWorkflow $fixture @('-Action', 'Status', '-Id', 'WI-777')
        $body = $status.Output | ConvertFrom-Json
        Assert-True ($body.outcome -eq 'Blocked' -and $body.readyStages.Count -eq 0) 'Blocked status exposed a nonempty ready-stage list.'
    }
    Test-Case 'ROLE-008 stage artifacts cannot escape the assigned directory' {
        $fixture = New-RoleFixture
        $submission = New-RoleSubmission $fixture 'system-definition'
        $submission.artifactPaths += 'stages/system-definition/../safety-analysis/outside.md'
        $result = Submit-RoleFixture $fixture $submission
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('Path escapes')) $result.Output
    }
    Test-Case 'ROLE-009 completed workflow awaits human decision and rework invalidates downstream' {
        $fixture = New-RoleFixture -Trace
        & git init --quiet $fixture
        Assert-True ($LASTEXITCODE -eq 0) 'Could not initialize the candidate repository.'
        & git -C $fixture config core.autocrlf false
        & git -C $fixture add -- roles templates third_party records/WI-777/work-item.md records/WI-777/requirements.md
        Assert-True ($LASTEXITCODE -eq 0) 'Could not stage the candidate.'
        & git -C $fixture -c user.name=Synthetic -c user.email=test@example.invalid commit --quiet -m 'feat(WI-777): Create the synthetic candidate'
        Assert-True ($LASTEXITCODE -eq 0) 'Could not commit the candidate.'
        $revision = & git -C $fixture rev-parse HEAD
        $early = Invoke-RoleWorkflow $fixture @('-Action', 'ValidateEvidence', '-Id', 'WI-777')
        $pending = $early.Output | ConvertFrom-Json
        Assert-True ($early.ExitCode -ne 0 -and $pending.integrityValid -and !$pending.valid -and !$pending.complete) 'Premature evidence acceptance.'
        $missingTrace = New-RoleSubmission $fixture 'system-definition'
        $missingTrace.trace = @()
        $rejectedTrace = Submit-RoleFixture $fixture $missingTrace
        Assert-True ($rejectedTrace.ExitCode -ne 0 -and $rejectedTrace.Output.Contains('one entry per captured requirement')) $rejectedTrace.Output
        $plan = Get-Content -LiteralPath (Join-Path $fixture 'roles/workflow.json') -Raw | ConvertFrom-Json
        foreach ($stagePlan in $plan.stages) {
            if ($stagePlan.id -eq 'software-implementation') {
                $invalid = New-RoleSubmission $fixture $stagePlan.id
                $invalid.checks = @()
                $missing = Submit-RoleFixture $fixture $invalid
                Assert-True ($missing.ExitCode -ne 0 -and $missing.Output.Contains('requires actually executed checks')) $missing.Output
                $invalid.checks = @([pscustomobject]@{ command = 'synthetic failing check'; exitCode = 9; evidence = $invalid.artifactPaths[0] })
                $failed = Submit-RoleFixture $fixture $invalid
                Assert-True ($failed.ExitCode -ne 0 -and $failed.Output.Contains('failed check cannot be ready')) $failed.Output
            }
            if ($stagePlan.id -eq 'devsecops-verification') {
                $invalid = New-RoleSubmission $fixture $stagePlan.id
                $path = Join-Path $fixture 'records/WI-777/ai-workflow/stages/devsecops-verification/security-report.json'
                $report = [IO.File]::ReadAllText($path) | ConvertFrom-Json
                $report.checks.sast = 'failed'
                [IO.File]::WriteAllText($path, ($report | ConvertTo-Json))
                $rejected = Submit-RoleFixture $fixture $invalid
                Assert-True ($rejected.ExitCode -ne 0 -and $rejected.Output.Contains('mandatory security check')) $rejected.Output
                $report.sourceRevision = 'wrong'
                [IO.File]::WriteAllText($path, ($report | ConvertTo-Json))
                $stale = Submit-RoleFixture $fixture $invalid
                Assert-True ($stale.ExitCode -ne 0 -and $stale.Output.Contains('stale security report')) $stale.Output
            }
            if ($stagePlan.id -eq 'test-execution') {
                $invalid = New-RoleSubmission $fixture $stagePlan.id
                $invalid.trace[0].status = 'not-applicable'
                $unverified = Submit-RoleFixture $fixture $invalid
                Assert-True ($unverified.ExitCode -ne 0 -and $unverified.Output.Contains('link an executed check')) $unverified.Output
            }
            Complete-RoleFixture $fixture $stagePlan.id
        }
        $status = Invoke-RoleWorkflow $fixture @('-Action', 'Status', '-Id', 'WI-777')
        $body = $status.Output | ConvertFrom-Json
        Assert-True ($body.outcome -eq 'AwaitingHumanReleaseDecision' -and $body.humanReleaseDecision -eq 'pending') 'Workflow claimed release approval.'
        $check = Invoke-RoleWorkflow $fixture @('-Action', 'ValidateEvidence', '-Id', 'WI-777')
        $verified = $check.Output | ConvertFrom-Json
        Assert-True ($check.ExitCode -eq 0 -and $verified.complete -and $verified.readyForHumanReview -and !$verified.releaseAuthorized) 'Wrong release boundary.'
        $traceResult = Invoke-RoleWorkflow $fixture @('-Action', 'Trace', '-Id', 'WI-777')
        Assert-True ($traceResult.ExitCode -eq 0) $traceResult.Output
        $trace = $traceResult.Output | ConvertFrom-Json
        Assert-True ($trace.requirements[0].source -ceq 'Synthetic stakeholder interview' -and $trace.stages.Count -eq 15) 'Trace did not retain the source and fifteen stages.'
        foreach ($entry in $trace.stages) {
            Assert-True ($entry.trace[0].requirementId -ceq 'REQ-001' -and $entry.attemptId -and $entry.handoffPath -and $entry.artifacts.Count -gt 0) 'Incomplete stage evidence chain.'
        }
        Assert-True ($trace.stages[-1].inputs[0].attemptId -ceq $trace.stages[-2].attemptId) 'Release trace did not reference the audited attempt.'
        $statePath = Join-Path $fixture 'records/WI-777/ai-workflow/state.json'
        $before = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
        Assert-True ($before.history.Count -eq 15) 'Missing stage history.'
        Assert-True ($trace.sourceRevision -ceq $revision -and $trace.matrix[1].sourceRevision -ceq $revision -and $trace.matrixMarkdown.Contains($revision)) 'Trace omitted source commit.'
        Assert-True ($trace.matrix.Count -eq 2 -and $trace.matrix[1].verified -and $trace.matrix[0].implemented -and $trace.requirements[1].derivedFrom -eq 'REQ-001') 'Multi-requirement coverage missing.'
        Assert-True ($trace.stages[8].candidateId -and $trace.stages[8].candidateId -ceq $trace.stages[-1].candidateId) 'Candidate identity missing.'
        [IO.File]::WriteAllText((Join-Path $fixture 'source.txt'), 'changed candidate')
        $drift = Invoke-RoleWorkflow $fixture @('-Action', 'Status', '-Id', 'WI-777')
        $now = $drift.Output | ConvertFrom-Json
        Assert-True ($now.candidateChanged -and $now.readyStages[0] -ceq 'software-implementation') 'Changed candidate still ready.'
        $reopen = Invoke-RoleWorkflow $fixture @('-Action', 'Reopen', '-Id', 'WI-777', '-Stage', 'software-implementation', '-Reason', 'Synthetic defect reproduction')
        Assert-True ($reopen.ExitCode -eq 0) $reopen.Output
        $after = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
        Assert-True ($after.history.Count -eq 17) 'History was discarded.'
        Assert-True (@($after.stages | Where-Object { $_.status -eq 'completed' }).Count -eq 8) 'Wrong downstream invalidation.'
        $reopenedTrace = Invoke-RoleWorkflow $fixture @('-Action', 'Trace', '-Id', 'WI-777')
        Assert-True ($reopenedTrace.ExitCode -eq 0) $reopenedTrace.Output
        $active = $reopenedTrace.Output | ConvertFrom-Json
        Assert-True ($active.stages[-1].status -ceq 'pending' -and -not $active.stages[-1].attemptId -and -not $active.stages[-1].trace) 'Trace retained stale release evidence as current.'
        Assert-True (!$active.sourceRevision -and !$active.matrix[0].sourceRevision) 'Superseded commit is still active.'
        Assert-True ($active.superseded.Count -eq 7 -and !$active.matrix[1].verified -and !$active.matrix[0].implemented) 'Stale coverage after rework.'
        foreach ($oldRecord in $before.history) {
            foreach ($artifact in $oldRecord.artifacts) {
                Assert-True ((Get-FileHash -LiteralPath (Join-Path $fixture ('records/WI-777/ai-workflow/' + $artifact.path))).Hash -eq $artifact.sha256) 'Prior evidence changed.'
            }
        }
    }
    Test-Case 'ROLE-010 tampering with captured evidence is detected' {
        $fixture = New-RoleFixture
        Complete-RoleFixture $fixture 'system-definition'
        $state = Get-Content -LiteralPath (Join-Path $fixture 'records/WI-777/ai-workflow/state.json') -Raw | ConvertFrom-Json
        $path = Join-Path $fixture ('records/WI-777/ai-workflow/' + $state.history[0].artifacts[0].path)
        [IO.File]::WriteAllText($path, 'Tampered synthetic historical evidence')
        $result = Invoke-RoleWorkflow $fixture @('-Action', 'Status', '-Id', 'WI-777')
        Assert-True ($result.ExitCode -ne 0 -and $result.Output.Contains('Captured evidence changed')) $result.Output
    }
    Test-Case 'ROLE-011 schema and role spoofing cannot advance the workflow' {
        $fixture = New-RoleFixture
        $submission = New-RoleSubmission $fixture 'system-definition'
        $submission.roleId = 'configuration-manager'
        $wrongRole = Submit-RoleFixture $fixture $submission
        Assert-True ($wrongRole.ExitCode -ne 0 -and $wrongRole.Output.Contains('stage/role/schema mismatch')) $wrongRole.Output
        $submission.roleId = 'system-engineer'
        $submission.disposition = 'approved'
        $approval = Submit-RoleFixture $fixture $submission
        Assert-True ($approval.ExitCode -ne 0 -and $approval.Output.Contains('cannot grant approval')) $approval.Output
    }
} finally {
    $resolvedScratch = [IO.Path]::GetFullPath($scratch)
    $prefix = [IO.Path]::GetFullPath($scratchParent) + [IO.Path]::DirectorySeparatorChar
    if (-not $resolvedScratch.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'Unexpected scratch target; refusing cleanup.' }
    for ($attempt = 0; $attempt -lt 5; $attempt++) {
        try {
            if (Test-Path -LiteralPath $resolvedScratch) { Remove-Item -LiteralPath $resolvedScratch -Recurse -Force }
            break
        } catch {
            if ($attempt -eq 4) { $failures.Add("Scratch cleanup failed: $($_.Exception.Message)") }
            else { Start-Sleep -Milliseconds 200 }
        }
    }
}
Write-Output "Automation tests: $script:passed passed; $($failures.Count) failed."
if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Output "ERROR: $_" }
    exit 1
}
exit 0
