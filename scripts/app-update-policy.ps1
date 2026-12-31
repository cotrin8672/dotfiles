#Requires -Version 7.0
param(
    [Parameter(Mandatory)][string]$ScoopRoot,
    [ValidateSet('zen-browser','zotero')][string[]]$Apps = @('zen-browser','zotero'),
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
foreach ($app in $Apps) {
    $current = Join-Path $ScoopRoot "apps/$app/current"
    if (!(Test-Path -LiteralPath $current -PathType Container)) { continue }
    if (!(Get-Item -LiteralPath $current -Force).LinkType) { continue }
    $dir = Join-Path $current 'distribution'
    $path = Join-Path $dir 'policies.json'
    $config = if (Test-Path -LiteralPath $path) {
        Get-Content -LiteralPath $path -Raw | ConvertFrom-Json -AsHashtable
    } else { @{} }
    if ($config -isnot [Collections.IDictionary]) { throw "Invalid policy file: $path" }
    if (!$config.Contains('policies')) { $config.policies = @{} }
    if ($config.policies -isnot [Collections.IDictionary]) { throw "Invalid policies: $path" }
    if ($config.policies.DisableAppUpdate -is [bool] -and $config.policies.DisableAppUpdate) { continue }
    Write-Host "DisableAppUpdate: $path"
    if ($DryRun) { continue }
    [IO.Directory]::CreateDirectory($dir) | Out-Null
    $config.policies.DisableAppUpdate = $true
    $json = $config | ConvertTo-Json -Depth 100 -WarningAction Stop
    $temp = Join-Path $dir ([IO.Path]::GetRandomFileName())
    [IO.File]::WriteAllText($temp, $json)
    [IO.File]::Move($temp, $path, $true)
}
