# dotfiles

## Core Configuration Bootstrap
Deploys core configs (`fish`, `nvim`, `zed`, `starship`, `atuin`, `tmux`, `yazi`) on Linux into `$XDG_CONFIG_HOME` (default `~/.config`). Requires Git.

```bash
curl -fsSL https://raw.githubusercontent.com/divijg19/dotfiles/main/bootstrap.sh | bash
```
> *<sub>View [bootstrap.sh](bootstrap.sh) to inspect.</sub>*

The piped command clones once into `$DOTFILES_DIR` (default `${XDG_DATA_HOME:-$HOME/.local/share}/dotfiles`) and reuses that checkout without updating it. From an existing checkout, run `bash bootstrap.sh`. Set `DOTFILES_DRY_RUN=1` in the bootstrap's environment to preview operations without writing anything.

Install packages separately with `dnf` on Fedora or `pacman` on Arch/CachyOS. Use NixOS or Home Manager configuration on NixOS. VSCode, Ghostty, Foot, Hyprland, Waybar, and Wofi are excluded; personal Git and GitHub CLI configuration is manual. Fish adds `~/.local/bin` when present; add it to `PATH` separately for other shells or agents.

## Interactive Binary Installer
Lists public repositories for `divijg19` and installs selected tools from releases, source, or a custom URL.
Source builds can reuse a checkout at `bin/<project>`; otherwise the installer shallow-clones the project when needed.

***Linux/macOS***
Requires Bash 4+, `curl`, `jq`, and `fzf`. The installer opens directly in a fuzzy picker; use Tab to select multiple repositories. Source builds detect Go or Cargo.

The picker reads a [generated index](https://raw.githubusercontent.com/divijg19/dotfiles/repository-index/repositories.json) from raw GitHub. The [index workflow](.github/workflows/repository-index.yml) must publish it once before use and refreshes it every six hours. Bash runs do not use the GitHub API for discovery.

```bash
curl -fsSL https://raw.githubusercontent.com/divijg19/dotfiles/main/install.sh | bash
```
> <sup>View [install.sh](install.sh) to inspect</sup>

***Windows***
Uses an interactive PowerShell checklist for the live repository list.
```powershell
irm https://raw.githubusercontent.com/divijg19/dotfiles/main/install.ps1 | iex
```
> <sup>View [install.ps1](install.ps1) to inspect</sup>
