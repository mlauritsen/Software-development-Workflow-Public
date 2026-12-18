$scripts = Split-Path -Parent $PSScriptRoot
. (Join-Path $scripts 'Workflow.Common.ps1')
. (Join-Path $scripts 'Pstack.Common.ps1')
foreach ($library in 'Configuration', 'State', 'Evidence', 'Scheduling', 'Validation', 'Traceability', 'Candidate', 'Assurance', 'Commits') {
    . (Join-Path $PSScriptRoot "$library.ps1")
}
Export-ModuleMember -Function @(
    'Assert-WorkflowState', 'Assert-RequirementsBaseline', 'Get-WorkflowDefinition', 'New-WorkflowState', 'Save-WorkflowState', 'Get-WorkflowTrace',
    'Get-StageState', 'Get-InputFingerprint', 'Get-ReadyStages', 'Reset-WorkflowStage',
    'Test-WorkflowSubmission', 'Read-TraceRequirements', 'Resolve-ContainedPath', 'Get-TextHash',
    'Get-WorkflowCandidate', 'Get-StageAssurance', 'Assert-WorkflowEvidence', 'Save-WorkflowAttempt',
    'Resolve-WorkflowRoots', 'Get-WorkflowPackageIdentity', 'Assert-WorkflowProjectPin',
    'Assert-WorkItemId', 'Get-PstackStageContext'
)
