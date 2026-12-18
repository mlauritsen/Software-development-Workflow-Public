[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$ProjectRoot,
    [Parameter(Mandatory)][string]$PreviousKit,
    [string]$Review,
    [string]$ExpectedFingerprint,
    [switch]$Apply
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Workflow.Common.ps1')
$target = Split-Path -Parent $PSScriptRoot
$project = (Resolve-Path -LiteralPath $ProjectRoot).Path
$prior = (Resolve-Path -LiteralPath $PreviousKit).Path
$path = Join-Path $project 'software-workflow.json'
if (!(Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).LinkType) { throw 'A local project pin is required.' }
$hash = Get-WorkflowFileHash $path
Assert-WorkflowProjectPin $prior $project
$old = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
$new = Get-WorkflowPackageIdentity $target
$null = & (Join-Path $target 'scripts/Invoke-AIWorkflow.ps1') -Action Validate -WorkflowRoot $target
$plan = [ordered]@{ previous = $old.packageFingerprint; target = $new.fingerprint; review = $Review; applied = $false }
if ($Apply -and $old.packageFingerprint -cne $new.fingerprint) {
    if ($ExpectedFingerprint -cne $new.fingerprint -or [string]::IsNullOrWhiteSpace($Review)) { throw 'Supply the reviewed target fingerprint and decision reference.' }
    if ($PSCmdlet.ShouldProcess($path, 'Archive and replace the reviewed pin')) {
        $archive = Join-Path $project ('records/migrations/' + [Guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $archive -Force
        $backup = Join-Path $archive 'previous.json'
        $temp = Join-Path $archive 'next.json'
        $next = [ordered]@{ schemaVersion = 1; workflowRoot = $target; workflowVersion = $new.version; packageFingerprint = $new.fingerprint; createdAtUtc = [DateTime]::UtcNow.ToString('o') }
        Write-WorkflowJson $temp $next
        Write-WorkflowJson (Join-Path $archive 'review.json') $plan
        if ((Get-WorkflowFileHash $path) -cne $hash -or (Get-WorkflowPackageIdentity $target).fingerprint -cne $new.fingerprint) { throw 'Migration inputs changed.' }
        [IO.File]::Replace($temp, $path, $backup)
        $plan.applied = $true
        $plan.backup = $backup
    }
}
$plan | ConvertTo-Json
