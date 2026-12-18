#Requires -Version 7
[CmdletBinding()]
param([switch]$LocalOnly)
$ErrorActionPreference = 'Stop'
$kit = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$example = Join-Path $kit 'examples/stock-ledger'
$root = Join-Path ([IO.Path]::GetTempPath()) ('stock-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root
$env:RUFF_NO_CACHE = 'true'
$env:WORKFLOW_REPORT_DIRECTORY = Join-Path $root '.workflow-evidence/validation'
$null = & "$kit/scripts/Initialize-SoftwareProject.ps1" -ProjectRoot $root -Name 'Inventory regression fixture' -RiskTier A -GitPolicy None -PipelineProvider Portable
Copy-Item "$example/requirements.md" "$root/records/WI-001/requirements.md" -Force
Copy-Item "$example/stock.py", "$example/pyproject.toml", "$example/tests" $root -Recurse
[IO.File]::WriteAllText("$root/.gitignore", ".workflow-evidence/`nrecords/WI-001/ai-workflow/`n__pycache__/`n.ruff_cache/`nsoftware-workflow.json`n")
$cli = "$kit/scripts/Invoke-AIWorkflow.ps1"
$params = @{ ProjectRoot = $root; Id = 'WI-001' }
$null = & $cli @params -Action Initialize -RiskTier A -RequireTraceability
Push-Location $root
try {
    git init -q -b fixture
    if ($LASTEXITCODE) { throw 'Git setup failed.' }
    git config --local user.name 'Synthetic stock fixture'
    git config --local user.email 'stock@example.invalid'
    git add -- .gitignore .devsecops ci stock.py pyproject.toml tests records
    if ($LASTEXITCODE) { throw 'Fixture staging failed.' }
    & "$kit/scripts/Commit-WorkItem.ps1" @params -Type test -Summary 'Exercise movement and reorder controls' -CheckScript ci/verify.ps1
    $revision = git rev-parse HEAD
    if (!$revision -or (git status --porcelain)) { throw 'Dirty stock fixture.' }
    & ./ci/verify.ps1
    if ($LASTEXITCODE) { throw 'Stock validation failed.' }
    $reports = $env:WORKFLOW_REPORT_DIRECTORY
    if ($LocalOnly) { Write-Output "Local gate passed at $revision"; return }
    $prior = $env:GITHUB_SHA
    try {
        $env:GITHUB_SHA = $revision
        python -B .devsecops/scan.py --out .workflow-evidence/security
        if ($LASTEXITCODE) { throw 'Stock security gate failed.' }
    } finally { $env:GITHUB_SHA = $prior }
    $python = python --version
    $plan = Get-Content "$kit/roles/workflow.json" -Raw | ConvertFrom-Json
    foreach ($stage in $plan.stages) {
        $b = & $cli @params -Action Brief -Stage $stage.id | ConvertFrom-Json
        $t = $b.handoffTemplate
        $t.actorId = "simulated-$($b.roleId)"
        $t.disposition = 'ready'
        $t.summary = "Synthetic transition for stock fixture $revision. No independent review."
        $file = Join-Path $b.runRoot $b.requiredOutput
        [IO.File]::WriteAllText($file, $t.summary)
        $proof = $b.requiredOutput
        if ($stage.requiresExecutedChecks) {
            $t.toolVersions = @($python, "PowerShell $($PSVersionTable.PSVersion)")
            if ($stage.id -eq 'devsecops-verification') {
                $proof = $b.assurance.requiredArtifact
                Copy-Item .workflow-evidence/security/security-report.json (Join-Path $b.runRoot $proof)
                $command = 'python -B .devsecops/scan.py --out .workflow-evidence/security'
            } else {
                $proof = "stages/$($stage.id)/output.xml"
                Copy-Item "$reports/output.xml" (Join-Path $b.runRoot $proof)
                $t.artifactPaths += $proof
                $command = 'pwsh -NoProfile -File ci/verify.ps1'
            }
            $t.checks = @(@{ command = $command; exitCode = 0; evidence = $proof })
        }
        foreach ($link in $t.trace) {
            $link.status = 'addressed'
            $link.rationale = 'Synthetic transition. See tagged executable scenarios.'
            $link.evidencePaths = @($proof)
        }
        $path = "$file.json"
        [IO.File]::WriteAllText($path, ($t | ConvertTo-Json -Depth 18))
        $result = & $cli @params -Action Submit -Stage $stage.id -SubmissionPath $path | ConvertFrom-Json
        if ($result.status -ne 'completed') { throw 'Incomplete stage.' }
    }
    $validation = & $cli @params -Action ValidateEvidence | ConvertFrom-Json
    $trace = & $cli @params -Action Trace | ConvertFrom-Json
    if (!$validation.valid -or $validation.releaseAuthorized -or $trace.sourceRevision -cne $revision -or
        $trace.stages.Count -ne 15 -or $trace.requirements.Count -ne 3 -or $trace.humanReleaseDecision -ne 'pending') { throw 'Wrong final state.' }
    $out = Join-Path $kit '.workflow-evidence/stock'
    $null = New-Item -ItemType Directory -Force -Path $out
    [IO.File]::WriteAllText("$out/trace.json", ($trace | ConvertTo-Json -Depth 25))
    Copy-Item "$reports/output.xml", '.workflow-evidence/security/security-report.json' $out
} finally { Pop-Location }
