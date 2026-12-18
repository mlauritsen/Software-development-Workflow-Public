[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$ProjectRoot,
    [string]$WorkflowRoot = (Split-Path -Parent $PSScriptRoot),
    [ValidateSet('Auto', 'GitHub', 'Portable')][string]$Provider = 'Auto',
    [switch]$PlanOnly
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Workflow.Common.ps1')
$roots = Resolve-WorkflowRoots $WorkflowRoot $ProjectRoot '' $WorkflowRoot
$project = $roots.ProjectRoot
$workflow = $roots.WorkflowRoot
if ($project -eq $workflow) { throw 'Select a separate application directory.' }
Assert-WorkflowProjectPin $workflow $project
if ($Provider -eq 'Auto') {
    $Provider = 'GitHub'
    foreach ($marker in '.gitlab-ci.yml', 'azure-pipelines.yml', 'Jenkinsfile', 'bitbucket-pipelines.yml', '.circleci') {
        if (Test-Path -LiteralPath (Join-Path $project $marker)) { $Provider = 'Portable' }
    }
    if (Test-Path -LiteralPath (Join-Path $project '.git')) {
        $origin = & git -C $project config --get remote.origin.url
        if ($LASTEXITCODE -eq 0 -and $origin -notmatch '[:/@]github\.com[:/]') { $Provider = 'Portable' }
    }
}
$files = [ordered]@{ 'scan.py' = '.devsecops/scan.py'; 'baseline.json' = '.devsecops/baseline.json' }
if (!(Test-Path -LiteralPath (Join-Path $project 'ci/verify.ps1')) -and !(Test-Path -LiteralPath (Join-Path $project 'ci/verify.sh'))) {
    $files['verify.ps1'] = 'ci/verify.ps1'
}
foreach ($adapter in 'check-tools.ps1', 'verify-environment.ps1', 'verify-compiled.ps1') {
    if (!(Test-Path -LiteralPath (Join-Path $project "ci/$adapter"))) { $files[$adapter] = "ci/$adapter" }
}
if ($Provider -eq 'GitHub') { $files['github.yml'] = '.github/workflows/devsecops.yml' }
$source = Join-Path $workflow 'templates/devsecops'
foreach ($name in $files.Keys) {
    $null = Get-Item -LiteralPath (Join-Path $source $name) -ErrorAction Stop
    $path = Join-Path $project $files[$name]
    if (Test-Path -LiteralPath $path) { throw "Refusing to overwrite existing pipeline file: $path" }
    $parent = Split-Path -Parent $path
    while ($parent -and $parent -ne $project) {
        if (Test-Path -LiteralPath $parent) {
            $item = Get-Item -Force -LiteralPath $parent
            if (!$item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                throw "Unsafe pipeline destination: $parent"
            }
        }
        $parent = Split-Path -Parent $parent
    }
}
if (!$PlanOnly -and $PSCmdlet.ShouldProcess($project, "Generate $Provider DevSecOps files")) {
    $created = @()
    try {
        foreach ($name in $files.Keys) {
            $path = Join-Path $project $files[$name]
            $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $path))
            [IO.File]::Copy((Join-Path $source $name), $path, $false)
            $created += $path
        }
    } catch {
        foreach ($file in $created) { Remove-Item -LiteralPath $file }
        throw
    }
}
[pscustomobject]@{ provider = $Provider; files = @($files.Values); reviewRequired = $true }
