[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidateSet('Analyze', 'Format', 'Unit')][string]$Check,
    [string]$ToolRoot = (Join-Path ([IO.Path]::GetTempPath()) 'wf-tools-05'),
    [string]$ReportDirectory,
    [switch]$Fix
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (!$ReportDirectory) { $ReportDirectory = Join-Path $root ('.workflow-evidence/quality-' + [Guid]::NewGuid().ToString('N')) }
$null = New-Item -ItemType Directory -Path $ReportDirectory -Force
if ($Fix -and $Check -ne 'Format') { throw 'Fix only applies to formatting.' }
$target = Join-Path $ReportDirectory "$Check.json"
if (Test-Path -LiteralPath $target) { throw 'Use a new report directory.' }
$report = [ordered]@{ check = $Check; passed = $false; issue = $null; files = @(); diagnostics = @() }
try {
    if ($Check -eq 'Unit') {
        Import-Module (Join-Path $ToolRoot 'Pester.5.7.1/Pester.psd1') -RequiredVersion 5.7.1 -Force
        $report.tool = 'Pester 5.7.1'
        $settings = New-PesterConfiguration
        $settings.Run.Path = Join-Path $root 'tests/unit'
        $settings.Run.PassThru = $true
        $settings.TestRegistry.Enabled = $false
        $priorTools = $env:WORKFLOW_TEST_TOOLS
        try {
            $env:WORKFLOW_TEST_TOOLS = $ToolRoot
            $result = Invoke-Pester -Configuration $settings
        } finally { $env:WORKFLOW_TEST_TOOLS = $priorTools }
        $report.tests = $result.TotalCount
        $report.cases = @($result.Tests | Select-Object ExpandedName, Result, @{ Name = 'durationMs'; Expression = { $_.Duration.TotalMilliseconds } })
        if ($result.Result -ne 'Passed' -or !$result.TotalCount -or $result.PassedCount -ne $result.TotalCount) { throw 'Unit suite incomplete or failed.' }
    } else {
        Import-Module (Join-Path $ToolRoot 'PSScriptAnalyzer.1.24.0/PSScriptAnalyzer.psd1') -RequiredVersion 1.24.0 -Force
        $report.tool = 'PSScriptAnalyzer 1.24.0'
        $config = if ($Check -eq 'Format') { 'Formatting.psd1' } else { 'Analysis.psd1' }
        $path = Join-Path $PSScriptRoot $config
        $rules = Import-PowerShellDataFile -LiteralPath $path
        $report.configurationHash = (Get-FileHash -LiteralPath $path).Hash
        $known = (Get-ScriptAnalyzerRule).RuleName
        if (!$rules.IncludeRules.Count) { throw 'No rules configured.' }
        foreach ($name in $rules.IncludeRules) {
            if ($name -notin $known) { throw "Unknown rule $name" }
        }
        $files = @(Get-ChildItem -LiteralPath $PSScriptRoot, (Join-Path $root 'tests') -Recurse -File |
            Where-Object { $_.Extension -in '.ps1', '.psm1', '.psd1' })
        if (!$files.Count) { throw 'Empty quality scope.' }
        foreach ($file in $files) {
            $name = $file.FullName.Substring($root.Length + 1)
            $report.files += $name
            if ($Check -eq 'Analyze') {
                $report.diagnostics += @(Invoke-ScriptAnalyzer -Path $file.FullName -Settings $rules |
                    Select-Object ScriptName, RuleName, Line, Message, Severity)
            } else {
                $original = [IO.File]::ReadAllText($file.FullName)
                $formatted = Invoke-Formatter -ScriptDefinition $original -Settings $rules
                if ($original -cne $formatted) {
                    if ($Fix) { [IO.File]::WriteAllText($file.FullName, $formatted) }
                    else { $report.diagnostics += $name }
                }
            }
        }
        if ($report.diagnostics.Count) { $report.diagnostics | Format-Table; throw "$Check failed." }
    }
    $report.passed = $true
} catch {
    $report.issue = $_.Exception.Message
    throw
} finally {
    [IO.File]::WriteAllText($target, ($report | ConvertTo-Json -Depth 6))
    Write-Output "Evidence $target"
}
