[CmdletBinding()]
param(
    [string]$Directory = (Join-Path ([IO.Path]::GetTempPath()) 'wf-tools-05'),
    [ValidateSet('All', 'Analyze', 'Format', 'Unit')][string]$Check = 'All'
)

$ErrorActionPreference = 'Stop'
$packages = @{
    'PSScriptAnalyzer.1.24.0' = 'E86C97D44BB1BC8A1DE35E753B85EA1D938F6F9F881639A181507E079BCA4556'
    'Pester.5.7.1' = '4A27904C6814A5FBE4758F8E49861F6A1994AEE77B71165A5C43C0371BA6C580'
}
$null = New-Item -ItemType Directory -Path $Directory -Force
foreach ($name in $packages.Keys) {
    if ($Check -in 'Analyze', 'Format' -and $name -like 'Pester.*') { continue }
    $archive = Join-Path $Directory "$name.zip"
    if (!(Test-Path -LiteralPath $archive)) {
        $url = 'https://cdn.powershellgallery.com/packages/' + $name.ToLowerInvariant() + '.nupkg'
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $archive
    }
    if ((Get-FileHash -LiteralPath $archive).Hash -cne $packages[$name]) { throw "Wrong package hash for $name." }
    Expand-Archive -LiteralPath $archive -DestinationPath (Join-Path $Directory $name) -Force
}
