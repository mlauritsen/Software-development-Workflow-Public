[CmdletBinding()]
param([string]$RepositoryRoot)

$ErrorActionPreference = 'Stop'
if (-not $RepositoryRoot) { $RepositoryRoot = Split-Path -Parent $PSScriptRoot }
$root = [IO.Path]::GetFullPath((Resolve-Path -LiteralPath $RepositoryRoot).Path)
$failures = New-Object 'System.Collections.Generic.List[string]'
$required = @(
    'README.md', 'AGENTS.md', 'CONTRIBUTING.md', '.gitignore', '.gitattributes',
    'docs/01-operating-model.md', 'docs/02-lifecycle.md', 'docs/03-delivery.md',
    'docs/04-verification.md', 'docs/05-operations.md', 'docs/06-automation.md',
    'docs/07-references.md', 'examples/search-export.md', 'records/README.md',
    'docs/08-agent-workflow.md', 'docs/09-feature-map.md',
    'templates/project-charter.md', 'templates/work-item.md', 'templates/requirements.md',
    'templates/architecture.md', 'templates/decision.md', 'templates/risk-register.md',
    'templates/verification.md', 'templates/release.md', 'templates/operations-runbook.md',
    'templates/incident.md', 'templates/retirement.md',
    'templates/feature-map.md', 'templates/engineering-control.md',
    'scripts/modules/Commits.ps1', 'scripts/Install-CommitPolicy.ps1', 'scripts/Test-WorkItemCommit.ps1',
    'scripts/Publish-WorkItem.ps1', 'scripts/Invoke-CommitGate.ps1', 'scripts/Invoke-CommitChecks.ps1', 'scripts/Commit-WorkItem.ps1',
    'tests/unit/Commit.Tests.ps1', 'tests/robot/commit_policy.robot', 'docs/16-work-item-commits.md',
    'tests/unit/Workflow.Tests.ps1', 'tests/Test-Portability.ps1',
    'scripts/Analysis.psd1', 'scripts/Formatting.psd1', 'scripts/Invoke-Quality.ps1', 'scripts/Install-QualityTools.ps1',
    'scripts/modules/Workflow.psm1', 'scripts/Start-WorkflowDemo.ps1',
    'scripts/New-WorkItem.ps1', 'scripts/Test-Workflow.ps1',
    'scripts/Invoke-Verification.ps1', 'tests/Test-Automation.ps1',
    'scripts/Invoke-AIWorkflow.ps1', 'templates/role-handoff.json',
    'requirements-robot.txt', 'tests/robot/workflow_acceptance.robot', 'docs/11-robot-testing.md',
    'workflow-package.json', 'scripts/Workflow.Common.ps1', 'scripts/Initialize-SoftwareProject.ps1',
    'scripts/Install-WorkflowSkill.ps1', 'docs/12-global-workflow.md',
    'skills/software-development-workflow/SKILL.md',
    'skills/software-development-workflow/agents/openai.yaml',
    'skills/software-development-workflow/assets/global-instructions.md',
    'docs/10-role-workflow.md', 'roles/workflow.json',
    'docs/13-pstack-integration.md', 'docs/14-hands-off-delivery.md', 'roles/pstack.json', 'roles/pstack-adapter.md',
    'scripts/Pstack.Common.ps1', 'third_party/pstack.lock.json', 'third_party/pstack/LICENSE',
    'templates/devsecops/scan.py', 'templates/devsecops/baseline.json', 'templates/devsecops/github.yml',
    'scripts/New-DevSecOpsPipeline.ps1', 'docs/17-devsecops.md', 'tests/test_pipeline.py', '.github/workflows/devsecops.yml',
    'roles/devsecops-engineer.md', 'tests/unit/DevSecOps.Tests.ps1',
    'roles/system-engineer.md', 'roles/safety-engineer.md', 'roles/security-engineer.md',
    'roles/software-engineer.md', 'roles/quality-assurance.md',
    'roles/test-engineer.md', 'roles/configuration-manager.md',
    '.github/pull_request_template.md', '.github/workflows/workflow-checks.yml'
)

function Test-ExactRepositoryPath([string]$Path) {
    $fullPath = [System.IO.Path]::GetFullPath($Path)
    $prefix = $root.TrimEnd([char[]]@('/', '\')) + [System.IO.Path]::DirectorySeparatorChar
    if ($fullPath -eq $root) { return $true }
    if (-not $fullPath.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
    $current = $root
    foreach ($part in ($fullPath.Substring($prefix.Length) -split '[/\\]')) {
        $match = @(Get-ChildItem -LiteralPath $current -Force | Where-Object { $_.Name -ceq $part })
        if ($match.Count -ne 1) { return $false }
        $current = $match[0].FullName
    }
    return $true
}

foreach ($relative in $required) {
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        $failures.Add("Missing required file: $relative")
    } elseif ((Get-Item -LiteralPath $path -Force).Length -eq 0) {
        $failures.Add("Empty required file: $relative")
    } elseif (-not (Test-ExactRepositoryPath $path)) {
        $failures.Add("Incorrect required filename case: $relative")
    }
}

$scriptCount = 0
foreach ($directory in @('scripts', 'tests')) {
    $path = Join-Path $root $directory
    if (-not (Test-Path -LiteralPath $path -PathType Container)) { continue }
    foreach ($file in (Get-ChildItem -LiteralPath $path -File -Recurse | Where-Object { $_.Extension -in '.ps1', '.psm1', '.psd1' })) {
        $tokens = $null
        $parseErrors = $null
        $null = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$parseErrors)
        $scriptCount++
        foreach ($parseError in $parseErrors) {
            $failures.Add("PowerShell syntax error in $($file.FullName):$($parseError.Extent.StartLineNumber): $($parseError.Message)")
        }
    }
}

# Check inline Markdown links in the kit's maintained documentation trees.
# This intentionally is not a full Markdown parser or an external URL checker.
$markdownFiles = @(Get-ChildItem -LiteralPath $root -Filter '*.md' -File -Force)
foreach ($directory in @('docs', 'templates', 'examples', 'records', '.github', 'roles', 'skills')) {
    $path = Join-Path $root $directory
    if (Test-Path -LiteralPath $path -PathType Container) {
        $markdownFiles += @(Get-ChildItem -LiteralPath $path -Filter '*.md' -File -Recurse -Force)
    }
}
$linkCount = 0
foreach ($file in $markdownFiles) {
    $body = Get-Content -LiteralPath $file.FullName -Raw
    if (-not $body) { continue }
    $links = [regex]::Matches($body, '\[[^\]\r\n]+\]\((?<target><[^>]+>|[^\s)]+)(?:\s+"[^"]*")?\)')
    foreach ($link in $links) {
        $target = $link.Groups['target'].Value.Trim('<', '>')
        if ($target -match '^[a-zA-Z][a-zA-Z0-9+.-]*:' -or $target.StartsWith('#') -or $target.StartsWith('//')) { continue }
        $target = [Uri]::UnescapeDataString(($target -split '[#?]', 2)[0])
        if ([string]::IsNullOrEmpty($target)) { continue }
        $linkCount++
        if ($target.StartsWith('/')) {
            $resolvedTarget = Join-Path $root $target.TrimStart('/')
        } else {
            $resolvedTarget = Join-Path $file.DirectoryName $target
        }
        if (-not (Test-Path -LiteralPath $resolvedTarget)) {
            $failures.Add("Broken local link in $($file.FullName): $target")
        } elseif (-not (Test-ExactRepositoryPath $resolvedTarget)) {
            $failures.Add("Local link must stay in the repository and match filename case in $($file.FullName): $target")
        }
    }
}

try {
    $null = & (Join-Path $root 'scripts/Invoke-AIWorkflow.ps1') -Action Validate -RepositoryRoot $root
} catch {
    $failures.Add("Invalid AI role workflow: $($_.Exception.Message)")
}

if ($failures.Count -gt 0) {
    foreach ($failure in $failures) { Write-Output "ERROR: $failure" }
    Write-Output "Workflow check failed with $($failures.Count) error(s)."
    exit 1
}
Write-Output "PASS: $($required.Count) required files and $linkCount local links checked across $($markdownFiles.Count) Markdown files."
Write-Output "PASS: $scriptCount PowerShell scripts parsed."
Write-Output 'PASS: eight AI roles and fifteen required handoff stages validated.'
Write-Output 'This checks workflow structure only, not application correctness, approvals, or evidence quality.'
exit 0
