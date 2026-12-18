BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../../scripts/modules/Workflow.psm1') -Force
}

Describe 'WI-018 independent pipeline handoffs' {
    It 'adds three distinct DevSecOps stages and retains an independent security review' {
        $root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
        $plan = (Get-WorkflowDefinition $root).plan
        $plan.roles.Count | Should -Be 8
        $plan.stages.Count | Should -Be 15
        $ops = @($plan.stages | Where-Object role -eq 'devsecops-engineer')
        $ops.id -join ',' | Should -Be 'devsecops-design,devsecops-implementation,devsecops-verification'
        $ops[1].requiresExecutedChecks | Should -BeTrue
        $ops[2].requiresExecutedChecks | Should -BeTrue
        $review = $plan.stages | Where-Object id -eq 'security-review'
        $review.role | Should -Be 'security-engineer'
        $review.dependsOn | Should -Contain 'devsecops-verification'
        ($plan.stages | Where-Object id -eq 'software-implementation').dependsOn | Should -Contain 'devsecops-implementation'
    }

    It 'requests the machine-readable scan evidence in every tier' {
        foreach ($tier in 'A', 'B', 'C') {
            (Get-StageAssurance $tier devsecops-verification).requiredArtifact | Should -Be 'stages/devsecops-verification/security-report.json'
        }
    }
}

Describe 'WI-018 security evidence' {
    It 'checks unresolved findings, exception expiry and image coverage on the actual revision' {
        $stage = 'devsecops-verification'
        $directory = Join-Path $TestDrive "stages/$stage"
        $null = New-Item -ItemType Directory -Path $directory -Force
        [IO.File]::WriteAllText((Join-Path $directory 'verification.md'), 'Synthetic handoff.')
        $assurance = Get-StageAssurance A $stage
        $source = Join-Path $TestDrive $assurance.requiredArtifact
        $submission = @{
            schemaVersion = 1; actorId = 'synthetic'; roleId = 'devsecops-engineer'; stageId = $stage
            inputFingerprint = 'test'; disposition = 'ready'; summary = 'fixture'; toolVersions = @('fixture')
            assumptions = @(); findings = @(); artifactPaths = @("stages/$stage/verification.md", $assurance.requiredArtifact)
            checks = @(@{ command = 'synthetic'; exitCode = 0; evidence = $assurance.requiredArtifact }); candidateId = 'one'
        }
        $plan = @{ output = 'verification.md'; requiresExecutedChecks = $true }
        $candidate = @{ id = 'one'; sourceRevision = 'abc'; files = @([pscustomobject]@{ path = 'app/Dockerfile' }) }
        $report = @{
            schemaVersion = 1; sourceRevision = 'abc'; passed = $true; errors = @{}; exceptions = @()
            checks = @{ sast = 'passed'; secrets = 'passed'; dependencies = 'passed'; licenses = 'passed'; iac = 'passed'; sbom = 'passed' }
            findings = @(@{ fingerprint = ('f' * 64); blocking = $true; excepted = $true })
        }
        $validate = {
            [IO.File]::WriteAllText($source, ($report | ConvertTo-Json -Depth 6))
            Test-WorkflowSubmission $submission $stage @{ id = 'devsecops-engineer' } @{ history = @() } 'test' $plan $TestDrive @() $candidate $assurance
        }
        $validate | Should -Throw '*scoped exception*'
        $report.exceptions = @(@{ fingerprint = ('f' * 64); approval = 'synthetic'; owner = 'fixture'; reason = 'test'; expires = '2001-01-01' })
        $validate | Should -Throw '*Expired exception*'
        $report.exceptions[0].expires = '2099-01-01'
        $validate | Should -Throw '*mandatory security check: image*'
        $report.checks.image = 'passed'
        @(& $validate).Count | Should -Be 2
    }
}
