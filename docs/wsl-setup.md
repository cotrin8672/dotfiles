# Ubuntu on WSL

The chezmoi source manages the Neovim and Nushell settings, the mise tools and
tasks, and a setup hook for Ubuntu on WSL. Run these commands as your regular
Ubuntu user. The hook uses sudo when system packages need installing.

On a fresh Ubuntu instance, install the tools needed to fetch the checkout.

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl git
mkdir -p "$HOME/.local/bin" "$HOME/.local/share"
export PATH="$HOME/.local/bin:$PATH"
curl -fsLS https://get.chezmoi.io | sh -s -- -b "$HOME/.local/bin"
curl -fsSL https://mise.run | sh
mise exec ghq@latest -- ghq get https://github.com/cotrin8672/dotfiles.git
ln -s "$(mise exec ghq@latest -- ghq list -p -e dotfiles)" "$HOME/.local/share/chezmoi"
chezmoi init --apply
```

If chezmoi already has a source checkout, update it and run `chezmoi apply`.
The setup hook installs the Ubuntu CLI packages and the mise tools, including
retex. It also installs the official Texres package when Texres is absent,
only for `texres fmt`.
Open a new Bash session to pick up the managed PATH settings.

Opening a TeX file in Neovim starts `retex --watch` in the nearest directory
with a `main.tex`; it stops when Neovim exits (`vim.g.tex_watch = false`
disables it). TeX buffers save when leaving Insert or Replace mode, Conform
formats before writing, and retex rebuilds the PDF (LuaLaTeX-compatible). Build
errors appear as diagnostics. Inside a Git repository, Neovim also commits
changes every minute (`TEX_AUTOSYNC_INTERVAL` seconds) and pushes them once
an upstream is set.

The home `.texresfmt.toml` allows the `ltjsarticle` class. A nearer
`.texresfmt.toml` takes precedence, so keep project-specific formatter settings
with the thesis.

In LazTTY, Snacks can preview figures inline from explicit paths such as
`\includegraphics{figs/plot.pdf}`. Neovim converts the PDF preview to an image
and sends its data directly over the Kitty Graphics Protocol. The LaTeX build
still uses the original PDF.
