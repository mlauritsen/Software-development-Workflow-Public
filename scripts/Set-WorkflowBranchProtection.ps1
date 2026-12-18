[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9-]*/[a-zA-Z0-9_][a-zA-Z0-9._-]*$')][string]$Repository,
    [ValidateSet('Plan', 'Verify', 'Apply')][string]$Action = 'Verify',
    [string[]]$AdditionalChecks = @()
)
$ErrorActionPreference = 'Stop'
$checks = @('security', 'workflow-status', 'work-item-commits', 'workflow-integrity')
foreach ($suite in 'automation', 'robot') {
    foreach ($platform in 'windows-latest, powershell', 'windows-latest, pwsh', 'ubuntu-latest, pwsh') {
        $checks += "$suite ($platform)"
    }
}
foreach ($check in 'Analyze', 'Format', 'Unit') { $checks += "quality ($check)" }
foreach ($check in $AdditionalChecks) {
    if ([string]::IsNullOrWhiteSpace($check)) { throw 'Empty required check.' }
    if ($checks -cnotcontains $check) { $checks += $check }
}
$policy = [ordered]@{
    name = 'Software workflow - main'
    target = 'branch'
    enforcement = 'active'
    bypass_actors = @()
    conditions = @{ ref_name = @{ include = @('refs/heads/main'); exclude = @() } }
    rules = @(
        @{ type = 'deletion' }
        @{ type = 'non_fast_forward' }
        @{ type = 'pull_request'; parameters = @{
            required_approving_review_count = 1
            dismiss_stale_reviews_on_push = $true
            require_code_owner_review = $false
            require_last_push_approval = ($Repository -ine 'mlauritsen/Software-development-Workflow-Public')
            required_review_thread_resolution = $true
        } }
        @{ type = 'required_status_checks'; parameters = @{
            strict_required_status_checks_policy = $true
            do_not_enforce_on_create = $false
            required_status_checks = @($checks | ForEach-Object { @{ context = $_; integration_id = 15368 } })
        } }
    )
}
$payload = $policy | ConvertTo-Json -Depth 12
if ($Action -eq 'Plan') { return $payload }

function Invoke-ProtectionApi([string]$Path, [string]$Body) {
    if ($Body) { $data = $Body | & gh api --hostname github.com --method POST $Path --input - }
    else { $data = & gh api --hostname github.com $Path }
    if ($LASTEXITCODE -or !$data) { throw "Cannot verify GitHub protection at $Path. Check plan, authentication and repository administration access." }
    $json = ($data -join "`n").Trim()
    if ($Path -like '*includes_parents*') {
        if (!$json.StartsWith('[')) { throw 'Expected a ruleset list.' }
        if ($json -match '^\[\s*\]$') { return }
    }
    $response = $json | ConvertFrom-Json
    if ($null -eq $response) { throw 'Invalid GitHub response.' }
    return $response
}

function Assert-ActiveProtection($Ruleset) {
    $refs = $Ruleset.conditions.ref_name
    $review = @($Ruleset.rules | Where-Object type -CEQ 'pull_request')
    $status = @($Ruleset.rules | Where-Object type -CEQ 'required_status_checks')
    if ($Ruleset.id -ne $id -or $Ruleset.name -cne $policy.name -or $Ruleset.target -cne 'branch' -or
        $Ruleset.enforcement -cne 'active' -or $Ruleset.bypass_actors -isnot [array] -or $Ruleset.bypass_actors.Count -or
        $refs.include -cnotcontains 'refs/heads/main' -or $refs.exclude -isnot [array] -or $refs.exclude.Count -or
        $Ruleset.rules.type -cnotcontains 'deletion' -or $Ruleset.rules.type -cnotcontains 'non_fast_forward' -or
        $review.Count -ne 1 -or $status.Count -ne 1) { throw 'Missing or inactive main protection, scope conflict or bypass detected.' }
    $pr = $review[0].parameters
    $ci = $status[0].parameters
    if ($pr.required_approving_review_count -isnot [int] -and $pr.required_approving_review_count -isnot [long]) {
        throw 'Invalid review count.'
    }
    foreach ($flag in $pr.dismiss_stale_reviews_on_push, $pr.require_last_push_approval, $pr.required_review_thread_resolution,
        $ci.strict_required_status_checks_policy, $ci.do_not_enforce_on_create) {
        if ($flag -isnot [bool]) { throw 'Unverified review or CI setting.' }
    }
    if ($pr.required_approving_review_count -lt 1 -or $true -ne $pr.dismiss_stale_reviews_on_push -or
        ($policy.rules[2].parameters.require_last_push_approval -and !$pr.require_last_push_approval) -or $true -ne $pr.required_review_thread_resolution -or
        $true -ne $ci.strict_required_status_checks_policy -or $ci.do_not_enforce_on_create) {
        throw 'Fresh review or strict CI requirements missing.'
    }
    foreach ($check in $checks) {
        if (!@($ci.required_status_checks | Where-Object { $_.context -ceq $check -and $_.integration_id -eq 15368 }).Count) {
            throw "Missing required GitHub Actions check $check."
        }
    }
}

$repo = Invoke-ProtectionApi "repos/$Repository"
if ($repo.full_name -ine $Repository -or $repo.default_branch -cne 'main') { throw 'Expected the specified repository with main as default.' }
$endpoint = "repos/$Repository/rulesets"
$matchesByName = @()
for ($page = 1; $page -le 100; $page++) {
    $rows = @(Invoke-ProtectionApi "${endpoint}?includes_parents=false&per_page=100&page=$page")
    if (@($rows | Where-Object { !$_.name -or !$_.id }).Count) { throw 'Incomplete ruleset listing.' }
    $matchesByName += @($rows | Where-Object name -EQ $policy.name)
    if ($rows.Count -lt 100) { break }
}
if ($page -gt 100 -or $matchesByName.Count -gt 1) { throw 'Incomplete or ambiguous ruleset listing.' }
if ($matchesByName.Count) { $id = $matchesByName[0].id }
else {
    if ($Action -ne 'Apply') { throw 'Required main ruleset missing.' }
    if (!$PSCmdlet.ShouldProcess("$Repository/main", 'Create active pull request and CI ruleset')) { return }
    $id = (Invoke-ProtectionApi $endpoint $payload).id
}
if ($id -notmatch '^[1-9][0-9]*$') { throw 'Invalid ruleset identifier.' }
Assert-ActiveProtection (Invoke-ProtectionApi "$endpoint/$id")
Write-Output "Verified ruleset $id on $Repository/main with $($checks.Count) required checks."
