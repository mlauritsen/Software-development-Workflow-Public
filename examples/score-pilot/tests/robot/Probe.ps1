foreach ($value in $args) {
    [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($value))
}
