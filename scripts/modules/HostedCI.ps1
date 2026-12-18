function Get-HostedRepository([string]$Remote) {
    if ($Remote -cnotmatch '^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$') { throw 'Invalid remote name.' }
    $url = & git remote get-url --push $Remote
    if ($LASTEXITCODE -or $url -cnotmatch '^https://github\.com/([a-zA-Z0-9_-]+/[a-zA-Z0-9_.-]+?)(?:\.git)?$') { return }
    return $Matches[1]
}

function New-HostedClient([string]$Repository) {
    if ($Repository -cnotmatch '^[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+$') { throw 'Invalid repository.' }
    Add-Type -AssemblyName System.Net.Http
    $token = $env:GH_TOKEN
    if (!$token) {
        $env:GIT_TERMINAL_PROMPT = '0'
        $env:GCM_INTERACTIVE = 'Never'
        $answer = "url=https://github.com/$Repository.git`n`n" | & git credential fill 2>$null
        if ($LASTEXITCODE) { throw 'GitHub read access unavailable.' }
        foreach ($line in $answer) {
            if ($line.StartsWith('password=')) { $token = $line.Substring(9) }
        }
    }
    if (!$token) { throw 'No GitHub authentication available.' }
    $handler = [Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect = $false
    $client = [Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromSeconds(30)
    $client.BaseAddress = [Uri]"https://api.github.com/repos/$Repository/"
    $client.DefaultRequestHeaders.UserAgent.ParseAdd('software-workflow/1.0')
    $client.DefaultRequestHeaders.Authorization = [Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $token)
    return $client
}

function Get-HostedRuns($Client, [string]$Workflow, [string]$Revision, [string]$Branch) {
    $ref = [Uri]::EscapeDataString($Branch)
    $path = "actions/workflows/$Workflow/runs?event=push&head_sha=$Revision&branch=$ref&per_page=5"
    $response = $Client.GetAsync($path).GetAwaiter().GetResult()
    try {
        if (!$response.IsSuccessStatusCode) { throw "Cannot read workflow $Workflow ($([int]$response.StatusCode))." }
        $json = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
        foreach ($item in $json.workflow_runs) {
            if ($item.head_branch -ceq $Branch -and $item.head_sha -ceq $Revision -and $item.event -ceq 'push') {
                [pscustomobject]@{ databaseId = $item.id; headSha = $item.head_sha; status = $item.status; conclusion = $item.conclusion; url = $item.html_url; attempt = $item.run_attempt }
            }
        }
    } finally { $response.Dispose() }
}
