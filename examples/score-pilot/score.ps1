function Test-Score {
    param([string[]]$Values)
    if ($Values.Count -ne 1) { return $false }

    # Absolute anchors reject even a final newline. Explicit ranges exclude Unicode digits.
    return $Values[0] -cmatch '\A(?:0|[1-9][0-9]?|100)\z'
}

if ($MyInvocation.InvocationName -ne '.') {
    if (Test-Score -Values $args) {
        'VALID'
        exit 0
    }
    'INVALID'
    exit 1
}
