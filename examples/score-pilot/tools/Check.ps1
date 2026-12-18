param(
    [ValidateSet('Discover', 'Unit', 'Analyze', 'Format')]
    [string]$Check = 'Unit',
    [string]$ToolRoot = "$env:TEMP/wf-tools-05"
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
if ($Check -in 'Analyze', 'Format') {
    Import-Module "$ToolRoot/PSScriptAnalyzer.1.24.0/PSScriptAnalyzer.psd1" -RequiredVersion 1.24.0
    $files = Get-ChildItem -LiteralPath $root -Recurse -File -Force | Where-Object {
        $_.Extension -in '.ps1', '.psm1', '.psd1' -and
        $_.FullName.Substring($root.Length + 1) -notmatch '^(records|vendor|\.git|\.workflow-evidence|\.venv(-robot)?)[\\/]'
    }
    if (!$files) { throw 'No PowerShell files' }
    $issues = foreach ($file in $files) {
        Write-Information "$Check $($file.FullName)" -InformationAction Continue
        if ($Check -eq 'Analyze') {
            Invoke-ScriptAnalyzer -Path $file.FullName -Severity Error, Warning
        }
        else {
            $src = Get-Content -LiteralPath $file.FullName -Raw
            if ($src -cne (Invoke-Formatter -ScriptDefinition $src -Settings CodeFormatting)) {
                "Formatting drift in $($file.FullName)"
            }
        }
    }
    if ($issues) {
        $issues | Out-String -Width 240 | Write-Output
        throw "$Check failed"
    }
    "$Check passed for $(@($files).Count) files"
    return
}

Import-Module "$ToolRoot/Pester.5.7.1/Pester.psd1" -RequiredVersion 5.7.1
$config = New-PesterConfiguration
$config.TestRegistry.Enabled = $false
$config.Run.Path = "$root/tests/unit"
$config.Run.PassThru = $true
$config.Output.Verbosity = 'Detailed'
$config.Run.SkipRun = $Check -eq 'Discover'
$result = Invoke-Pester -Configuration $config
if ($Check -eq 'Discover') {
    if (!$result.Tests.Count -or $result.FailedContainersCount) { throw 'Discovery failed' }
}
elseif (!$result.TotalCount -or $result.Result -ne 'Passed' -or $result.PassedCount -ne $result.TotalCount) {
    throw 'Expected the full unit suite to pass'
}
