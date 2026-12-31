#Requires -Version 7.0
# Exercise the actual selector and package filtering without mutating the PC.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$realMise = (Get-Command mise.exe).Source
$oldScoop = $env:SCOOP
$oldEnv = $env:MISE_ENV
$oldConfig = $env:MISE_CONFIG_DIR
$env:SCOOP = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())

function mise {
    $global:LASTEXITCODE = 0
    if ($args -join ' ' -eq 'bootstrap packages status --json') {
        return '{"winget":{"available":true,"packages":[{"package":"Tailscale.Tailscale"}]},"scoop":{"available":true,"packages":[{"package":"extras/zen-browser"},{"package":"extras/zotero"},{"package":"gh"}]}}'
    }
    if ('--dry-run' -notin $args) { throw 'Unexpected live command' }
    if ('packages' -in $args) {
        if ('scoop:extras/zen-browser' -in $args -or 'scoop:extras/zotero' -in $args -or
            'scoop:gh' -notin $args -or 'winget:Tailscale.Tailscale' -notin $args) {
            throw "Incorrect package selection: $args"
        }
        $checks.Packages = $true
    }
    if ('tools' -in $args) {
        $files = (& $realMise config ls --json | ConvertFrom-Json).path | Split-Path -Leaf
        $expected = @('config.toml','config.common.toml')
        if ($case -ne 'home') { $expected += 'config.lab.toml' }
        if ($case -ne 'lab') { $expected += 'config.home.toml' }
        if (Compare-Object $files $expected) { throw "Wrong modules for $case - $files" }
        if ((& $realMise settings get activate_shims) -ne 'false') { throw 'Unexpected shims' }
        $checks.Tools = $true
    }
    $global:LASTEXITCODE = 0
}

try {
    foreach ($app in 'zen-browser','zotero') {
        New-Item -ItemType Directory -Path "$env:SCOOP/apps/$app/current" -Force | Out-Null
    }
    foreach ($case in 'home','lab','main') {
        $checks = @{}
        & "$root/bootstrap.ps1" $case -DryRun
        if (!$checks.Packages -or !$checks.Tools -or [string]$env:MISE_ENV -ne [string]$oldEnv -or [string]$env:MISE_CONFIG_DIR -ne [string]$oldConfig) {
            throw "Failed isolation check for $case"
        }
        Write-Host "$case OK"
    }
} finally {
    foreach ($app in 'zen-browser','zotero') {
        [IO.Directory]::Delete("$env:SCOOP/apps/$app/current")
        [IO.Directory]::Delete("$env:SCOOP/apps/$app")
    }
    [IO.Directory]::Delete("$env:SCOOP/apps")
    [IO.Directory]::Delete($env:SCOOP)
    $env:SCOOP = $oldScoop
}
