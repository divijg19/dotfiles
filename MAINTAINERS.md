# Setup and maintenance

## Configuration

The Linux bootstrap deploys to `${XDG_CONFIG_HOME:-$HOME/.config}`. The piped command clones into `$DOTFILES_DIR`, defaulting to `${XDG_DATA_HOME:-$HOME/.local/share}/dotfiles`, and reuses that checkout without updating it. Run `bash bootstrap.sh` from an existing checkout. Set `DOTFILES_DRY_RUN=1` in the bootstrap's environment to preview changes. Existing whole-directory links to the checkout are preserved.

Install system packages separately with `dnf` on Fedora or `pacman` on Arch/CachyOS. Use NixOS or Home Manager configuration on NixOS. VSCode, Ghostty, Foot, Hyprland, Waybar, and Wofi are excluded from bootstrap; personal Git and GitHub CLI setup is manual.

After deploying Yazi's config, run `ya pkg install` to fetch the configured theme flavor. For SSH signature verification, set `gpg.ssh.allowedSignersFile` in `~/.gitconfig-local` to the path of your own allowed-signers file.

Fish, Git, and the Hyprland editor shortcut prefer Neovim, then Vim, then vi. Fish preserves an existing `EDITOR` or `VISUAL` preference. Git's `core.editor` takes precedence over both; override it with `GIT_EDITOR` or set `core.editor` in `~/.gitconfig-local`.

## Binary installers

Use Tab in the Bash picker to select multiple repositories. PowerShell uses a checklist. Both installers try releases first, then offer fallbacks. Source builds shallow-clone the selected repository; Bash supports Go and Cargo, and PowerShell supports Go. The default destination is `~/.local/bin`. Fish adds it to `PATH` when present; configure it separately for other shells or agents.

On macOS, install `bash`, `jq`, and `fzf` with Homebrew. If `bash` still resolves to the system copy, invoke Homebrew Bash explicitly:

```bash
curl -fsSL https://raw.githubusercontent.com/divijg19/dotfiles/main/install.sh | "$(brew --prefix bash)/bin/bash"
```

## CI and publishing

**Validate dotfiles** runs on pull requests and pushes to `main`. For work on `configs`, open a pull request or run the workflow manually. Enable `live` to check the published entry points and raw index without executing the downloaded scripts.

Run the isolated smoke checks locally:

```sh
python3 .github/checks/installer.py
```

```powershell
./.github/checks/installer.ps1
```

Both installers read the same [public repository index](https://raw.githubusercontent.com/divijg19/dotfiles/repository-index/repositories.json). The [publisher workflow](.github/workflows/repository-index.yml) refreshes it on a six-hour schedule and can be run manually on `main`. An invalid or failed refresh leaves the last good index in place.
