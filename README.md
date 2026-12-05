# dotfiles

Shell, editor, and terminal configs, plus interactive installers for [my tools](https://github.com/divijg19?tab=repositories).

## Bootstrap Linux configs

Requires Git. Deploys Fish, Neovim, Zed, Starship, Atuin, tmux, and Yazi configs.

```bash
curl -fsSL https://raw.githubusercontent.com/divijg19/dotfiles/main/bootstrap.sh | bash
```

## Install binaries

**Linux / macOS** · Bash 4+, `curl`, `jq`, and `fzf`. On macOS, `brew install bash jq fzf` first.

```bash
curl -fsSL https://raw.githubusercontent.com/divijg19/dotfiles/main/install.sh | bash
```

**Windows** · Windows PowerShell 5.1 or PowerShell 7.

```powershell
irm https://raw.githubusercontent.com/divijg19/dotfiles/main/install.ps1 | iex
```

[Setup options, macOS invocation, and maintainer checks](MAINTAINERS.md)
