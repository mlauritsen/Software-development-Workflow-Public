function Save-HostedScan($Client, $Run, [string]$Revision, [string]$Directory, [switch]$IncludeReview) {
    if ($Run.revision -cne $Revision -or $Run.runId -notmatch '^[1-9][0-9]*$' -or $Run.attempt -notmatch '^[1-9][0-9]*$') { throw 'Invalid scan run.' }
    $name = "security-$Revision-$($Run.attempt)"
    $path = "actions/runs/$($Run.runId)/artifacts?name=$name"
    $listing = $Client.GetStringAsync($path).GetAwaiter().GetResult() | ConvertFrom-Json
    $items = @($listing.artifacts | Where-Object { $_.name -ceq $name -and !$_.expired })
    if ($items.Count -ne 1 -or $items[0].id -notmatch '^[1-9][0-9]*$' -or $items[0].size_in_bytes -gt 52428800) { throw 'Expected one bounded security artifact.' }
    $response = $Client.GetAsync("actions/artifacts/$($items[0].id)/zip").GetAwaiter().GetResult()
    $uri = $response.Headers.Location
    $response.Dispose()
    if ($uri.Scheme -ne 'https' -or $uri.Host -notlike '*.blob.core.windows.net') { throw 'Unexpected scan download origin.' }
    # Never forward the API authorization header to the artifact host.
    $handler = [Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect = $false
    $download = [Net.Http.HttpClient]::new($handler)
    $download.MaxResponseContentBufferSize = 52428800
    $download.Timeout = [TimeSpan]::FromSeconds(60)
    try {
        Add-Type -AssemblyName System.IO.Compression
        $bytes = $download.GetByteArrayAsync($uri).GetAwaiter().GetResult()
        $zip = [IO.Compression.ZipArchive]::new([IO.MemoryStream]::new($bytes))
        try {
            $entry = $zip.GetEntry('security-report.json')
            if (!$entry -or $entry.Length -gt 10485760) { throw 'Missing or oversized security report.' }
            $target = Join-Path $Directory 'security-report.json'
            $stream = [IO.File]::Open($target, [IO.FileMode]::CreateNew)
            try { $entry.Open().CopyTo($stream) } finally { $stream.Dispose() }
            if ($IncludeReview) {
                $review = $zip.GetEntry('review.json')
                if ($review) {
                    if ($review.Length -gt 1048576) { throw 'Oversized review.' }
                    $reader = [IO.StreamReader]::new($review.Open())
                    try { $data = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
                    if ($data.revision -cne $Revision -or $data.reportSHA256 -cne (Get-FileHash -LiteralPath $target).Hash -or $data.changes -isnot [array]) { throw 'Review mismatch.' }
                    foreach ($change in $data.changes) {
                        if ($change -isnot [string] -or $change -cnotmatch '^(Registered WI-[0-9]+|WI-[0-9]+ (open|closed))$') { throw 'Invalid change.' }
                    }
                    [IO.File]::WriteAllText((Join-Path $Directory 'review.json'), (ConvertTo-Json -InputObject $data.changes))
                }
            }
            return $target
        } finally { $zip.Dispose() }
    } finally { $download.Dispose() }
}
