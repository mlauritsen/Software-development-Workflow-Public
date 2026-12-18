$ErrorActionPreference = 'Stop'
$revision = 'a' * 40
$monitor = Join-Path $PSScriptRoot '../scripts/Watch-ProjectCI.ps1'
$fixture = @{ retries = 0 }
function gh {
    $global:LASTEXITCODE = 0
    if ($args[1] -eq 'rerun') {
        if ($args[2] -ne '123' -or $args[3] -ne '--failed') { throw 'Unexpected rerun' }
        $fixture.retries++
        return
    }
    if ($args -notcontains $revision) { throw 'Missing SHA' }
    if ($fixture.delayed -and $args -contains 'devsecops.yml') {
        $fixture.polls++
        $state = if ($fixture.polls -eq 1) { 'in_progress' } else { 'completed' }
        return (@{ databaseId = 456; headSha = $revision; status = $state; conclusion = $(if ($state -eq 'completed') { 'success' }); attempt = 2 } | ConvertTo-Json)
    }
    $result = if ($fixture.retries) { 'success' } else { 'failure' }
    @{ databaseId = 123; headSha = $fixture.sha; status = 'completed'; conclusion = $result; attempt = 1 } | ConvertTo-Json
}
$fixture.sha = 'b' * 40
$row = & $monitor -Revision $revision -Workflows devsecops.yml -Attempts 1 -RetryLimit 1 | ConvertFrom-Json
if ($LASTEXITCODE -ne 1 -or $row.state -ne 'waiting' -or $fixture.retries) { throw 'Stale run accepted' }
$fixture.sha = $revision
$row = & $monitor -Revision $revision -Workflows workflow-checks.yml -Attempts 1 | ConvertFrom-Json
if ($LASTEXITCODE -ne 1 -or $row.owner -ne 'software-engineer') { throw "Routing failed $LASTEXITCODE $($row | ConvertTo-Json)" }
$row = & $monitor -Revision $revision -Workflows devsecops.yml -Attempts 2 -IntervalSeconds 1 -RetryLimit 1 | ConvertFrom-Json
if ($LASTEXITCODE -or $row.state -ne 'passed' -or $fixture.retries -ne 1) { throw 'Retry failed' }

# Hosted reads must reject even the same SHA pushed to a different branch.
. (Join-Path $PSScriptRoot '../scripts/modules/HostedCI.ps1')
Add-Type -AssemblyName System.Net.Http
$client = New-Object PSObject
$client | Add-Member ScriptMethod GetAsync {
    param($Path)
    if ($Path -notlike '*branch=review%2Fone*') { throw 'Missing branch filter' }
    $response = [Net.Http.HttpResponseMessage]::new([Net.HttpStatusCode]::OK)
    $body = @{ workflow_runs = @(
        @{ id = 1; event = 'push'; head_branch = 'other'; head_sha = $revision; status = 'completed'; conclusion = 'success' }
        @{ id = 2; event = 'push'; head_branch = 'review/one'; head_sha = $revision; status = 'completed'; conclusion = 'failure' }
    ) }
    $response.Content = [Net.Http.StringContent]::new(($body | ConvertTo-Json -Depth 5))
    return [Threading.Tasks.Task]::FromResult($response)
}
$row = & $monitor -Revision $revision -Workflows devsecops.yml -Client $client -Branch 'review/one' -Attempts 1 | ConvertFrom-Json
if ($row.runId -ne 2 -or $row.state -ne 'blocked') { throw 'Wrong branch accepted' }

$fixture.retries = 0
$fixture.delayed = $true
foreach ($limit in 1, 3) {
    $fixture.polls = 0
    $rows = & $monitor -Revision $revision -Attempts $limit -IntervalSeconds 1 | ConvertFrom-Json
    if ($LASTEXITCODE -ne 1 -or $rows[1].state -ne 'blocked') { throw 'Sibling failure lost' }
    if ($limit -eq 1) {
        if ($rows[0].state -ne 'waiting' -or $fixture.polls -ne 1) { throw 'Exceeded poll limit' }
    } elseif ($fixture.polls -ne 2 -or $rows[0].state -ne 'passed' -or $rows[0].runId -ne 456 -or $rows[0].attempt -ne 2) {
        throw 'Delayed security result lost'
    }
}
