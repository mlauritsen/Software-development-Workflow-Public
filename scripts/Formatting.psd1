@{
    IncludeRules = @('PSUseConsistentWhitespace', 'PSAvoidTrailingWhitespace')
    Rules = @{
        PSUseConsistentWhitespace = @{
            Enable = $true
            CheckOperator = $true
            CheckSeparator = $true
            CheckOpenBrace = $true
            CheckOpenParen = $true
        }
    }
}
