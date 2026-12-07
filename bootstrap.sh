#!/usr/bin/env bash

set -e

REPO_URL=https://github.com/divijg19/dotfiles.git
DRY_RUN="${DOTFILES_DRY_RUN:-0}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"

die() {
  printf 'bootstrap: %s\n' "$*" >&2
  exit 1
}

[[ $(uname -s) == Linux ]] || die "Core provisioning currently supports Linux."
ID=
if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
fi
[[ $ID != nixos ]] || die "NixOS provisioning belongs in your NixOS or Home Manager configuration."
command -v git >/dev/null || die "Git is required. Install it with your system package manager."
[[ $DRY_RUN == 0 || $DRY_RUN == 1 ]] || die "DOTFILES_DRY_RUN must be 0 or 1."
[[ $CONFIG_HOME == /* && $DATA_HOME == /* ]] || die "XDG base directories must be absolute paths."
CONFIG_HOME="$(realpath -m -- "$CONFIG_HOME")"

check_checkout_location() {
  case "$1/" in
    "$CONFIG_HOME/"*) die "Keep the dotfiles checkout outside $CONFIG_HOME." ;;
  esac
  case "$CONFIG_HOME/" in
    "$1/"*) die "Keep the configuration directory outside the dotfiles checkout." ;;
  esac
}

collect_sources() {
  local root="$1" tracked rel
  [[ $(git -C "$root" rev-parse --show-toplevel 2>/dev/null) == "$root" ]] ||
    die "Not a Git checkout root: $root"
  [[ -f "$root/bootstrap.sh" && -f "$root/install.sh" ]] ||
    die "Missing dotfiles checkout markers in $root."
  [[ -f "$root/fish/config.fish" && -f "$root/nvim/init.lua" ]] ||
    die "Missing Fish or Neovim entry point in $root."

  SOURCE_DIRS=(nvim)
  SOURCE_FILES=(atuin/config.toml starship/starship.toml tmux/tmux.conf
    sh/gn.sh yazi/package.toml yazi/theme.toml zed/keymap.json zed/settings.json)

  # Only deploy tracked Fish files. Private functions and Fish state stay local.
  tracked="$(git -C "$root" ls-files -- fish/config.fish \
    ':(glob)fish/conf.d/*.fish' ':(glob)fish/functions/*.fish' \
    ':(glob)fish/completions/*.fish')"
  [[ -n $tracked ]] || die "No tracked Fish configuration found in $root."
  while IFS= read -r rel; do
    SOURCE_FILES+=("$rel")
  done <<< "$tracked"

  for rel in "${SOURCE_DIRS[@]}"; do
    [[ -d "$root/$rel" && ! -L "$root/$rel" ]] || die "Missing or invalid source: $root/$rel"
  done
  for rel in "${SOURCE_FILES[@]}"; do
    [[ -f "$root/$rel" && $(realpath -e -- "$root/$rel") == "$root/$rel" ]] ||
      die "Missing or invalid source: $root/$rel"
  done
}

script="${BASH_SOURCE[0]:-}"
if [[ -n $script && -f $script ]]; then
  DOTFILES="$(dirname "$(realpath -e -- "$script")")"
  check_checkout_location "$DOTFILES"
  collect_sources "$DOTFILES"
else
  checkout="${DOTFILES_DIR:-$DATA_HOME/dotfiles}"
  [[ $checkout == /* && ! -L $checkout ]] || die "Use a real, absolute checkout path for DOTFILES_DIR."
  DOTFILES="$(realpath -m -- "$checkout")"
  check_checkout_location "$DOTFILES"

  if [[ -e $DOTFILES ]]; then
    origin="$(git -C "$DOTFILES" config --local --get remote.origin.url 2>/dev/null)" ||
      die "Existing path has no Git origin: $DOTFILES"
    case "$origin" in
      "$REPO_URL"|"${REPO_URL%.git}") ;;
      *) die "Existing checkout has a different origin: $DOTFILES" ;;
    esac
    collect_sources "$DOTFILES"
  elif [[ $DRY_RUN == 1 ]]; then
    printf 'Would clone %s into %s and deploy core configs to %s.\n' "$REPO_URL" "$DOTFILES" "$CONFIG_HOME"
    printf 'Source and link checks require the checkout.\n'
    exit 0
  else
    mkdir -p -- "$(dirname "$DOTFILES")"
    staging="$(mktemp -d -- "$DOTFILES.clone.XXXXXXXX")"
    trap 'rm -rf -- "$staging"' EXIT
    git clone --depth 1 --no-recurse-submodules -- "$REPO_URL" "$staging/checkout"
    collect_sources "$staging/checkout"
    mv -Tn -- "$staging/checkout" "$DOTFILES"
    [[ ! -e "$staging/checkout" ]] || die "Checkout destination appeared during clone: $DOTFILES"
  fi
fi

# Fresh deployments use real directories for file-based configs, keeping app
# state out of the checkout. Existing links to the checkout are kept below.
declare -A planned_dirs=()
place() {
  local dest="$1" source="${2:-}" saved="" backup_dir
  if [[ ! ${planned_dirs["${dest%/*}"]:-} ]]; then
    if [[ -n $source ]]; then
      if [[ -L $dest && $(readlink -- "$dest") == "$source" ]]; then
        return
      fi
    elif [[ -d $dest && ! -L $dest ]]; then
      return
    fi

    if [[ -e $dest || -L $dest ]]; then
      if [[ $DRY_RUN == 1 ]]; then
        printf 'Would back up %s\n' "$dest"
      else
        backup_dir="$(mktemp -d -- "$dest.backup.XXXXXXXX")"
        saved="$backup_dir/$(basename "$dest")"
        mv -T -- "$dest" "$saved"
        printf 'Backed up %s to %s\n' "$dest" "$saved"
      fi
    fi
  fi

  if [[ $DRY_RUN == 1 ]]; then
    if [[ -n $source ]]; then
      printf 'Would link %s -> %s\n' "$dest" "$source"
    else
      planned_dirs["$dest"]=1
      printf 'Would create directory %s\n' "$dest"
    fi
  elif [[ -n $source ]] && ln -sT -- "$source" "$dest"; then
    printf 'Linked %s -> %s\n' "$dest" "$source"
  elif [[ -z $source ]] && mkdir -- "$dest"; then
    return
  else
    if [[ -n $saved && ! -e $dest && ! -L $dest ]]; then
      mv -T -- "$saved" "$dest"
    fi
    die "Could not deploy $dest."
  fi
}

if [[ $DRY_RUN == 0 ]]; then
  mkdir -p -- "$CONFIG_HOME"
fi
declare -A preserved_dirs=()

for dir in fish fish/completions fish/conf.d fish/functions atuin sh tmux yazi zed; do
  app=${dir%%/*}
  [[ ! ${preserved_dirs[$app]:-} ]] || continue
  if [[ $dir == "$app" && -L "$CONFIG_HOME/$dir" &&
        $(realpath -e -- "$CONFIG_HOME/$dir") == "$DOTFILES/$dir" ]]; then
    preserved_dirs[$app]=1
    if [[ $DRY_RUN == 1 ]]; then
      printf 'Would keep %s -> %s\n' "$CONFIG_HOME/$dir" "$DOTFILES/$dir"
    fi
    continue
  fi
  place "$CONFIG_HOME/$dir"
done
for rel in "${SOURCE_DIRS[@]}" "${SOURCE_FILES[@]}"; do
  [[ ! ${preserved_dirs[${rel%%/*}]:-} ]] || continue
  place "$CONFIG_HOME/${rel#starship/}" "$DOTFILES/$rel"
done

if [[ $DRY_RUN == 0 ]]; then
  printf 'Core configs deployed from %s.\n' "$DOTFILES"
  missing=()
  for tool in fish atuin starship tmux yazi zed fzf zoxide bat fd rg eza; do
    command -v "$tool" >/dev/null || missing+=("$tool")
  done
  if ! command -v nvim >/dev/null && ! command -v vim >/dev/null && ! command -v vi >/dev/null; then
    missing+=('nvim/vim/vi')
  fi
  if ((${#missing[@]})); then
    printf 'Install missing tools as needed with your system package manager: %s\n' "${missing[*]}"
  fi
  printf 'For project binaries, run: bash %q\n' "$DOTFILES/install.sh"
fi
