BeforeAll {
    . "$PSScriptRoot/../../score.ps1"
}

Describe 'Canonical scores' -Tag 'REQ-001' {
    It 'accepts <_>' -ForEach (0..100) {
        Test-Score -Values @([string]$_) | Should -BeExactly $true
    }
}

Describe 'Invalid argument vectors' -Tag 'REQ-002' {
    It 'rejects missing scores' {
        Test-Score -Values @() | Should -BeExactly $false
    }

    It 'rejects two scores' {
        Test-Score -Values @('5', '6') | Should -BeExactly $false
    }

    It 'rejects malformed or out-of-range <_>' -ForEach @(
        '', '00', '01', '+1', '-1', '-Flag', '101', ('9' * 1000),
        '3.0', 'x', [string][char]0xff19, ' 9', '9 ', "9`n", '5;SYNTHETIC_MARKER'
    ) {
        Test-Score -Values @($_) | Should -BeExactly $false
    }
}
