function Get-StageAssurance([string]$Tier, [string]$Stage) {
    $depth = @{
        A = 'Concise analysis, safety screening, review, automated checks and documented recovery.'
        B = 'Detailed threat and hazard assessment, service objectives, restore test and independent review.'
        C = 'Domain hazards, controlled evidence, demonstrated recovery and qualified independent human assurance.'
    }
    $obligations = @{
        B = @{ 'test-execution' = 'restore-test.md'; 'quality-review' = 'independent-review.md' }
        C = @{ 'safety-analysis' = 'domain-hazards.md'; 'test-execution' = 'recovery-demonstration.md'; 'quality-review' = 'qualified-review.md' }
    }
    $required = $null
    if ($Stage -ceq 'devsecops-verification') { $required = "stages/$Stage/security-report.json" }
    if ($obligations[$Tier] -and $obligations[$Tier][$Stage]) {
        $required = "stages/$Stage/" + $obligations[$Tier][$Stage]
    }
    [pscustomobject]@{ tier = $Tier; guidance = $depth[$Tier]; requiredArtifact = $required }
}
