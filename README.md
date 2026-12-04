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
Installs the Go binaries (`Helm`, `Keen`, `Peony`, `Pulse`, `Sage`) with pre-compiled release downloads and Go/Custom-URL fallbacks.

***Linux/macOS***
```bash
curl -fsSL https://raw.githubusercontent.com/divijg19/dotfiles/main/install.sh | bash
```
> <sup>View [install.sh](install.sh) to inspect</sup>

***Windows***
```powershell
irm https://raw.githubusercontent.com/divijg19/dotfiles/main/install.ps1 | iex
```
> <sup>View [install.ps1](install.ps1) to inspect</sup>
