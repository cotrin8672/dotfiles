# env.nu
#
# Installed by:
# version = "0.106.1"
#
# Previously, environment variables were typically configured in `env.nu`.
# In general, most configuration can and should be performed in `config.nu`
# or one of the autoload directories.
#
# This file is generated for backwards compatibility for now.
# It is loaded before config.nu and login.nu
#
# See https://www.nushell.sh/book/configuration.html
#
# Also see `help config env` for more options.
#
# You can remove these comments if you want or leave
# them for future reference.
$env.PYTHONUTF8 = "1"
# pi does not detect laztty's Kitty graphics support on its own.
$env.PI_IMAGE_PROTOCOL = "kitty"
if $nu.os-info.name == "windows" {
    $env.MATLABROOT = "C:/Program Files/MATLAB/R2024a"
}

if $nu.os-info.name == "windows" and ("SSH_AUTH_SOCK" in $env) {
    hide-env SSH_AUTH_SOCK
}

$env.XDG_CONFIG_HOME = ($nu.home-dir | path join ".config")

def --env add-mason-bin-to-path [] {
    let mason_bin = if $nu.os-info.name == "windows" {
        let local_app_data = if ("LOCALAPPDATA" in $env) {
            $env.LOCALAPPDATA
        } else {
            $nu.home-dir | path join "AppData" "Local"
        }
        $local_app_data | path join "nvim-data" "mason" "bin"
    } else {
        let xdg_data_home = if ("XDG_DATA_HOME" in $env) {
            $env.XDG_DATA_HOME
        } else {
            $nu.home-dir | path join ".local" "share"
        }
        $xdg_data_home | path join "nvim" "mason" "bin"
    }

    if ($mason_bin | path exists) {
        let current_path = if ("PATH" in $env) {
            if (($env.PATH | describe) | str starts-with "list") {
                $env.PATH
            } else {
                $env.PATH | split row (char esep)
            }
        } else if ("Path" in $env) {
            $env.Path | split row (char esep)
        } else {
            []
        }

        let updated_path = (
            $current_path
            | where { |p| $p != "" and $p != $mason_bin }
            | prepend $mason_bin
        )
        if $nu.os-info.name == "windows" {
            $env.Path = ($updated_path | str join (char esep))
        }
        $env.PATH = $updated_path
    }
}
add-mason-bin-to-path

def nvim [...args] {
    let nvim = if $nu.os-info.name == "windows" {
        $nu.home-dir | path join "scoop" "apps" "neovim" "current" "bin" "nvim.exe"
    } else {
        "nvim"
    }
    with-env { LANG: "C" } {
        if "NVIM" in $env {
            ^$nvim --headless --server $env.NVIM --remote ...$args
        } else {
            ^$nvim ...$args
        }
    }
}
