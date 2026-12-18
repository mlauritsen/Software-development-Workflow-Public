BeforeAll {
    . (Join-Path $PSScriptRoot '../../scripts/modules/Commits.ps1')
}

Describe 'WI-016 commit ownership' {
    It 'extracts a canonical ID from a conventional subject' {
        (Read-WorkItemMessage 'feat(WI-016): Enforce commit ownership').Id | Should -BeExactly 'WI-016'
    }
    It 'rejects <message>' -ForEach @(
        @{ message = 'no scope' }
        @{ message = 'fix(wi-016): lowercase' }
        @{ message = 'fix(WI-16): too short' }
        @{ message = 'fix(WI-016):  ' }
        @{ message = 'fix(WI-016): WI-016-017 combined' }
        @{ message = 'Merge branch pretending to be a merge' }
    ) {
        { Read-WorkItemMessage $message } | Should -Throw
    }
    It 'collects body and renamed record owners without counting repetitions' {
        $info = Read-WorkItemMessage "docs(WI-016): Document WI-016`n`nAlso WI-017" @('records/WI-018/notes.md')
        $info.Ids.Count | Should -Be 3
    }
}
