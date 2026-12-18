[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Id,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Title,

    [string]$RepositoryRoot,
    [string]$WorkflowRoot,
    [string]$ProjectRoot
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Workflow.Common.ps1')
Assert-WorkItemId $Id
$roots = Resolve-WorkflowRoots $WorkflowRoot $ProjectRoot $RepositoryRoot (Split-Path -Parent $PSScriptRoot)
$root = $roots.WorkflowRoot
Assert-WorkflowProjectPin $root $roots.ProjectRoot
$destination = Join-Path $roots.ProjectRoot "records/$Id"
$templateNames = @('work-item.md', 'requirements.md', 'risk-register.md', 'verification.md', 'release.md')

if ([string]::IsNullOrWhiteSpace($Title) -or $Title.Contains("`n") -or $Title.Contains("`r")) {
    throw 'Title must be a nonempty single line.'
}
if (Test-Path -LiteralPath $destination) {
    throw "Refusing to overwrite existing work item: $destination"
}

# Read every input before creating the destination so missing templates cause no partial bundle.
$contents = @{}
foreach ($name in $templateNames) {
    $source = Join-Path $root "templates/$name"
    $contents[$name] = (Get-Content -LiteralPath $source -Raw -Encoding UTF8).Replace('{{WORK_ITEM_ID}}', $Id).Replace('{{TITLE}}', $Title)
}

$null = New-Item -ItemType Directory -Path $destination -ErrorAction Stop
foreach ($name in $templateNames) {
    $target = Join-Path $destination $name
    [System.IO.File]::WriteAllText($target, $contents[$name], (New-Object System.Text.UTF8Encoding($false)))
}
Write-Output "Created $destination. Complete the placeholders and obtain the relevant gate decisions."
