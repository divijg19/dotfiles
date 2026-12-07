# `dotfiles`

Shell, editor, and terminal configs, plus interactive installers for [my tools](https://github.com/divijg19?tab=repositories).

## Bootstrap Linux configs

Requires Git. Deploys Fish, Neovim, Zed, Starship, Atuin, tmux, and Yazi configs.

```bash
curl -fsSL https://raw.githubusercontent.com/divijg19/dotfiles/main/bootstrap.sh | bash
```
*<sub>View [bootstrap.sh](bootstrap.sh) to inspect.</sub>*

## Install binaries

**Linux / macOS** · Bash 4+, `curl`, `jq`, and `fzf`. On macOS, `brew install bash jq fzf` first.

```bash
curl -fsSL https://raw.githubusercontent.com/divijg19/dotfiles/main/install.sh | bash
```
*<sub>View [install.sh](install.sh) to inspect.</sub>*

**Windows** · Windows PowerShell 5.1 or PowerShell 7.

```powershell
irm https://raw.githubusercontent.com/divijg19/dotfiles/main/install.ps1 | iex
```
*<sub>View [install.ps1](install.ps1) to inspect.</sub>*

[Usage and configuration](USAGE.md) · [Maintainer checks and publishing](MAINTAINERS.md)
