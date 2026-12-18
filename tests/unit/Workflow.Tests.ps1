BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../../scripts/modules/Workflow.psm1') -Force
    function Convert-Requirements([string]$Text) {
        Read-TraceRequirements ([Text.Encoding]::UTF8.GetBytes($Text))
    }
}

Describe 'Requirements WI-006 and WI-012' {
    It 'retains escaped pipes, lineage and supersession' {
        $rows = @(Convert-Requirements "| REQ-001 | interview | print a\|b | supersedes=WI-010/REQ-002 |`n| REQ-002 | spec | encode | derived-from=REQ-001 |")
        $rows.Count | Should -Be 2
        $rows[0].acceptance | Should -Be 'print a|b'
        $rows[0].supersedes | Should -Be 'WI-010/REQ-002'
        $rows[1].derivedFrom | Should -Be 'REQ-001'
    }
    It 'rejects <bad> with its line' -ForEach @(
        @{ bad = '| REQ-002 || x |' }
        @{ bad = '| | orphan | missing ID |' }
        @{ bad = '| wrong | unknown | ID |' }
        @{ bad = '| REQ-001 | source | duplicate |' }
        @{ bad = '| REQ-002 | source | TODO |' }
        @{ bad = '| REQ-002 | source | x | derived-from=REQ-002 |' }
        @{ bad = '| REQ-002 | source | x | derived-from=REQ-099 |' }
        @{ bad = '| REQ-2 | source | x |' }
        @{ bad = '| REQ-003 | missing |' }
    ) {
        { Convert-Requirements "| REQ-001 | valid | valid |`n$bad" } | Should -Throw '*line 2*'
    }
}

Describe 'Identity WI-007 WI-011' {
    It 'changes with tier and revision' {
        $stage = @{ id = 'system-definition'; revision = 1 }
        $state = @{ stages = @($stage); riskTier = 'A'; runId = 'one' }
        $first = Get-InputFingerprint $state $stage
        $state.riskTier = 'C'
        $second = Get-InputFingerprint $state $stage
        $second | Should -Not -Be $first
        $stage.revision++
        Get-InputFingerprint $state $stage | Should -Not -Be $second
    }
    It 'tracks configuration, lock, build and uncommitted changes while ignoring records' {
        $null = New-Item -Path "$TestDrive/records", "$TestDrive/dist" -ItemType Directory
        foreach ($name in 'app.ps1', 'app.lock', 'app.json', 'dist/app.bin') { Set-Content -LiteralPath "$TestDrive/$name" -Value 'v1' }
        $before = Get-WorkflowCandidate $TestDrive
        $before.files.Count | Should -Be 4
        $before.files.kind | Should -Contain 'build'
        $before.files.kind | Should -Contain 'configuration'
        $before.files.kind | Should -Contain 'dependency'
        Set-Content -LiteralPath "$TestDrive/records/result" -Value 'report'
        (Get-WorkflowCandidate $TestDrive).id | Should -Be $before.id
        Set-Content -LiteralPath "$TestDrive/app.ps1" -Value 'v2'
        (Get-WorkflowCandidate $TestDrive).id | Should -Not -Be $before.id
    }
}

Describe 'Risk WI-014' {
    It 'scales required evidence without dropping roles' {
        (Get-StageAssurance A test-execution).requiredArtifact | Should -BeNullOrEmpty
        (Get-StageAssurance B test-execution).requiredArtifact | Should -BeLike '*/restore-test.md'
        (Get-StageAssurance C safety-analysis).requiredArtifact | Should -BeLike '*/domain-hazards.md'
        (Get-StageAssurance C quality-review).requiredArtifact | Should -BeLike '*/qualified-review.md'
    }
}

Describe 'Quality controls WI-010' {
    It 'rejects an analyzer diagnostic and whitespace drift' {
        $root = Join-Path $PSScriptRoot '../..'
        $analyzer = Join-Path $root 'scripts/Analysis.psd1'
        $format = Join-Path $root 'scripts/Formatting.psd1'
        Import-Module (Join-Path $env:WORKFLOW_TEST_TOOLS 'PSScriptAnalyzer.1.24.0/PSScriptAnalyzer.psd1') -RequiredVersion 1.24.0
        $seed = ('Invoke-' + 'Expression $inputText')
        $found = @(Invoke-ScriptAnalyzer -ScriptDefinition $seed -Settings $analyzer)
        $found.RuleName | Should -Contain 'PSAvoidUsingInvokeExpression'
        $drift = '$value=1'
        Invoke-Formatter -ScriptDefinition $drift -Settings $format | Should -Not -Be $drift
    }
}

Describe 'Tier and evidence enforcement WI-014' {
    It 'requires a distinct higher-tier artifact on ready submissions' {
        $stage = 'quality-review'
        $role = @{ id = 'quality-assurance' }
        $folder = Join-Path $TestDrive "stages/$stage"
        $null = New-Item -ItemType Directory -Path $folder -Force
        Set-Content -LiteralPath "$folder/review.md" -Value 'synthetic review'
        $submission = [pscustomobject]@{
            schemaVersion = 1; actorId = 'synthetic'; roleId = $role.id; stageId = $stage
            inputFingerprint = 'sample'; disposition = 'ready'; summary = 'fixture'
            findings = @(); assumptions = @(); checks = @(); artifactPaths = @("stages/$stage/review.md")
        }
        $assurance = Get-StageAssurance C $stage
        $state = @{ riskTier = 'C' }
        $plan = @{ output = 'review.md' }
        { Test-WorkflowSubmission $submission $stage $role $state 'sample' $plan $TestDrive @() $null $assurance } | Should -Throw '*qualified-review.md*'
        $submission.artifactPaths += $assurance.requiredArtifact
        Set-Content -LiteralPath "$folder/qualified-review.md" -Value 'synthetic artifact'
        @(Test-WorkflowSubmission $submission $stage $role $state 'sample' $plan $TestDrive @() $null $assurance).Count | Should -Be 2
    }
}

Describe 'Trace matrix WI-012' {
    It 'associates several checks with one requirement and shares a report across requirements' {
        $handoff = @{
            checks = @(@{ command = 'test shared'; evidence = 'shared' }, @{ command = 'test first'; evidence = 'first' })
            trace = @(
                @{ requirementId = 'REQ-001'; status = 'addressed'; evidencePaths = @('shared', 'first') }
                @{ requirementId = 'REQ-002'; status = 'addressed'; evidencePaths = @('shared') }
            )
        }
        Set-Content -LiteralPath "$TestDrive/handoff.json" -Value ($handoff | ConvertTo-Json -Depth 6) -Encoding UTF8
        $result = [pscustomobject]@{ artifacts = @(@{ source = 'submitted handoff'; path = 'handoff.json' }) }
        $task = @{ id = 'test-execution'; status = 'completed'; result = $result }
        $state = @{ requireTraceability = $true; stages = @($task) }
        $items = @(@{ id = 'REQ-001' }, @{ id = 'REQ-002' })
        $report = Get-WorkflowTrace $state $items $TestDrive
        $report.matrixMarkdown | Should -Match 'REQ-001 \|  \| addressed'
        $report.matrix[0].executedTests.Count | Should -Be 2
        $report.matrix[1].executedTests.Count | Should -Be 1
        $report.matrix[0].implemented | Should -BeFalse
    }
}
