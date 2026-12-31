#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position=0)]
    [ValidateSet('main','home','lab')]
    [string]$ProfileName,
    [switch]$DryRun,
    [switch]$Update
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$modules = switch ($ProfileName) {
    main { 'common,home,lab' }
    home { 'common,home' }
    lab  { 'common,lab' }
}

# Run in this checkout without replacing the current user's mise config.
$before = @{}
$vars = @{ MISE_CONFIG_DIR = $PSScriptRoot; MISE_ENV = $modules }
foreach ($key in $vars.Keys) {
    $before[$key] = [Environment]::GetEnvironmentVariable($key)
}
Push-Location $PSScriptRoot
try {
    foreach ($key in $vars.Keys) {
        [Environment]::SetEnvironmentVariable($key, $vars[$key], 'Process')
    }
    foreach ($cmd in 'git','scoop','winget','mise') {
        Get-Command $cmd -ErrorAction Stop | Out-Null
    }
    $preview = @()
    if ($DryRun) { $preview += '--dry-run' }
    $buckets = @{
        laztty = 'https://github.com/cotrin8672/laztty'
        personal = 'git@github.com:cotrin8672/dotfiles.git'
    }
    $scoopRoot = if ($env:SCOOP) { $env:SCOOP } else { Join-Path $HOME 'scoop' }
    foreach ($name in $buckets.Keys) {
        $dir = Join-Path $scoopRoot "buckets/$name"
        $url = $buckets[$name]
        if (Test-Path -LiteralPath $dir) {
            $origin = git -C $dir remote get-url origin
            $repo = ($url -split 'github.com[:/]')[-1] -replace '\.git$', ''
            if ($origin -notmatch ('github\.com[:/]' + [regex]::Escape($repo) + '(\.git)?/?$')) {
                throw "Scoop bucket '$name' belongs to another repository: $origin"
            }
        } elseif ($DryRun) {
            Write-Host "Would register Scoop bucket $name from $url"
        } else {
            scoop bucket add $name $url
            if ($LASTEXITCODE -ne 0) { throw "Cannot register bucket $name" }
        }
    }
    # Mozilla-style self-updates can replace Scoop's current junction with a
    # live directory. A normal package apply would try to repair it in place.
    $protected = foreach ($app in 'zen-browser','zotero') {
        $current = Join-Path $scoopRoot "apps/$app/current"
        if ((Test-Path -LiteralPath $current -PathType Container) -and
            !(Get-Item -LiteralPath $current -Force).LinkType) {
            "extras/$app"
        }
    }
    $targets = @()
    if ($protected) {
        $status = mise bootstrap packages status --json | ConvertFrom-Json
        if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect packages' }
        foreach ($manager in 'winget','scoop') {
            if (!$status.$manager.available) { throw "$manager unavailable" }
            foreach ($entry in $status.$manager.packages) {
                if ($entry.package -in $protected) {
                    Write-Warning "Skipping self-managed $($entry.package) (non-junction current)"
                } else {
                    $targets += "${manager}:$($entry.package)"
                }
            }
        }
        if (!$targets.Count) { throw 'No eligible packages' }
    }
    $operation = if ($Update) { 'upgrade' } else { 'apply' }
    try {
        mise bootstrap packages $operation @targets @preview
        if ($LASTEXITCODE -ne 0) { throw "Package $operation failed" }
    } finally {
        # Reapply after replacing a version directory, even on partial failure.
        $apps = @('zen-browser')
        if ($ProfileName -ne 'home') { $apps += 'zotero' }
        & "$PSScriptRoot/scripts/app-update-policy.ps1" -ScoopRoot $scoopRoot -Apps $apps -DryRun:$DryRun
    }
    if ($Update) { mise upgrade @preview }
    else { mise bootstrap --only tools @preview }
    if ($LASTEXITCODE -ne 0) { throw 'mise failed' }
} finally {
    foreach ($key in $vars.Keys) {
        [Environment]::SetEnvironmentVariable($key, $before[$key], 'Process')
    }
    Pop-Location
}
