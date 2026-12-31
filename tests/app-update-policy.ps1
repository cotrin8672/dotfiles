#Requires -Version 7.0
$ErrorActionPreference = 'Stop'
$policy = Join-Path $PSScriptRoot '../scripts/app-update-policy.ps1'
$root = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$base = "$root/apps/zotero"
$current = "$base/current"
$path = "$current/distribution/policies.json"
try {
    New-Item -ItemType Directory -Path "$base/v1" -Force | Out-Null
    New-Item -ItemType Junction -Path $current -Target "$base/v1" | Out-Null
    & $policy -ScoopRoot $root -DryRun
    if (Test-Path $path) { throw 'Dry run wrote policy' }
    & $policy -ScoopRoot $root
    if (!(Get-Content $path -Raw | ConvertFrom-Json).policies.DisableAppUpdate) { throw 'Missing policy' }
    '{"policies":{"DisableAppUpdate":false,"Other":42}}' | Set-Content $path
    & $policy -ScoopRoot $root
    $p = (Get-Content $path -Raw | ConvertFrom-Json).policies
    if (!$p.DisableAppUpdate -or $p.Other -ne 42) { throw 'Incorrect merge' }
    $stamp = (Get-Item $path).LastWriteTimeUtc
    & $policy -ScoopRoot $root
    if ((Get-Item $path).LastWriteTimeUtc -ne $stamp) { throw 'Rewrote unchanged policy' }
    Write-Host 'Update policy OK'
} finally {
    if (Test-Path $current) { [IO.Directory]::Delete($current) }
    [IO.File]::Delete("$base/v1/distribution/policies.json")
    foreach ($dir in "$base/v1/distribution","$base/v1",$base,"$root/apps",$root) {
        if (Test-Path $dir) { [IO.Directory]::Delete($dir) }
    }
}
