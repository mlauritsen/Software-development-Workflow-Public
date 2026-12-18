[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ProjectRoot,
    [Parameter(Mandatory = $true)][ValidateNotNullOrEmpty()][string]$Name,
    [Parameter(Mandatory = $true)][ValidateSet('A', 'B', 'C')][string]$RiskTier,
    [string]$WorkflowRoot,
    [ValidateSet('Auto', 'GitHub', 'Portable')][string]$PipelineProvider = 'Auto',
    [ValidateSet('Auto', 'None', 'Commit', 'Publish')][string]$GitPolicy = 'Auto',
    [switch]$DraftOnly
)

$ErrorActionPreference = 'Stop'
if (-not $WorkflowRoot) { $WorkflowRoot = Split-Path -Parent $PSScriptRoot }
. (Join-Path $PSScriptRoot 'Workflow.Common.ps1')
$roots = Resolve-WorkflowRoots $WorkflowRoot $ProjectRoot '' (Split-Path -Parent $PSScriptRoot)
$workflow = $roots.WorkflowRoot
$project = $roots.ProjectRoot
if ($workflow -eq $project) { throw 'Choose the application project folder, separate from the shared workflow folder.' }
if ([string]::IsNullOrWhiteSpace($Name) -or $Name.Contains("`n") -or $Name.Contains("`r")) { throw 'Name must be a nonempty single line.' }
# All tiers capture requirements only after intake. DraftOnly remains a compatible switch.
# Existing applications may already own these paths. Check before creating CI files.
foreach ($relative in 'records', 'records/.gitattributes') {
    $entry = Get-Item -LiteralPath (Join-Path $project $relative) -Force -ErrorAction SilentlyContinue
    if ($entry -and (($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            $entry.PSIsContainer -ne ($relative -eq 'records'))) {
        throw "Unsafe records destination: $relative"
    }
}
$pinPath = Join-Path $project 'software-workflow.json'
$charterPath = Join-Path $project 'records/project-charter.md'
$workPath = Join-Path $project 'records/WI-001'
foreach ($path in @($pinPath, $charterPath, $workPath)) {
    if (Test-Path -LiteralPath $path) { throw "Refusing to overwrite existing project setup: $path" }
}
$generator = Join-Path $workflow 'scripts/New-DevSecOpsPipeline.ps1'
$plan = & $generator -ProjectRoot $project -WorkflowRoot $workflow -Provider $PipelineProvider -PlanOnly
$identity = Get-WorkflowPackageIdentity $workflow
$null = & (Join-Path $workflow 'scripts/Invoke-AIWorkflow.ps1') -Action Validate -WorkflowRoot $workflow -ProjectRoot $project
$charter = [IO.File]::ReadAllText((Join-Path $workflow 'templates/project-charter.md')).Replace('{{PROJECT_NAME}}', $Name)
$pipeline = & $generator -ProjectRoot $project -WorkflowRoot $workflow -Provider $plan.provider
$null = & (Join-Path $workflow 'scripts/New-WorkItem.ps1') -WorkflowRoot $workflow -ProjectRoot $project -Id WI-001 -Title $Name
$attributes = Join-Path $project 'records/.gitattributes'
if (!(Test-Path -LiteralPath $attributes)) {
    [IO.File]::WriteAllText($attributes, "# Preserve captured input and evidence bytes.`n* -text`n")
}
[IO.File]::WriteAllText($charterPath, $charter, (New-Object Text.UTF8Encoding($false)))
Write-WorkflowJson $pinPath ([ordered]@{
    schemaVersion = 1
    workflowRoot = $workflow
    workflowVersion = $identity.version
    packageFingerprint = $identity.fingerprint
    createdAtUtc = [DateTime]::UtcNow.ToString('o')
})
[ordered]@{
    projectRoot = $project; workflowRoot = $workflow; workflowVersion = $identity.version
    pipeline = $pipeline
    gitPolicy = & (Join-Path $workflow 'scripts/Set-ProjectGitPolicy.ps1') -ProjectRoot $project -GitPolicy $GitPolicy
    reference = $pinPath; firstWorkItem = 'WI-001'
    nextAction = 'Initialize'
    nextStage = $null
    status = 'Complete requirements.md then initialize a traceable run.'
} | ConvertTo-Json
