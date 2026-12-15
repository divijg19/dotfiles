#!/usr/bin/env bash

set -e

if ((BASH_VERSINFO[0] < 4)); then
  echo "The binary installer requires Bash 4 or newer." >&2
  exit 1
fi

DEFAULT_INSTALL_DIR="${HOME}/.local/bin"
GITHUB_OWNER="divijg19"
REPOSITORY_INDEX_URL="https://raw.githubusercontent.com/$GITHUB_OWNER/dotfiles/repository-index/repositories.json"
# Repository names are not always valid CLI invocation names. Pulse ships the
# lowercase `pulse` executable, so install it under that name.
project_binary_name() {
  case "$1" in
    Pulse) printf '%s' pulse ;;
    *) printf '%s' "$1" ;;
  esac
}

browse_public_repositories() {
  local response
  response="$(curl -fsSL --max-time 30 "$REPOSITORY_INDEX_URL")" || return 1
  jq -r '
    if type != "array" then error("expected a repository list") else .[] end
    | if (.name | test("^[a-zA-Z0-9_.-]+\\z")) and .name != "." and .name != ".."
         and (.archived | type) == "boolean" and (.fork | type) == "boolean"
      then [.name, (if .archived then " [archived]" else "" end),
                   (if .fork then " [fork]" else "" end)] | join("")
      else error("invalid repository index entry") end
  ' <<< "$response"
}

# Copy into the destination filesystem first; only rename a complete executable.
publish_binary() {
  local source="$1" dest="$2"
  [[ -f $source && ! -L $source && -s $source && ! -d $dest ]] || return 1
  pending="$(mktemp "${dest%/*}/.dotfiles-install.XXXXXXXX")" || return 1
  if cp -- "$source" "$pending" && chmod 0755 "$pending" && mv -f -- "$pending" "$dest"; then
    pending=""
    installed_path=$dest
    return 0
  fi
  rm -f -- "$pending"
  pending=""
  return 1
}

# Resolve and install pre-compiled release binary using GitHub release redirects and candidate probing
resolve_and_install_release() {
  local proj="$1"
  local proj_lower="${proj,,}"
  local binary_name
  binary_name="$(project_binary_name "$proj")"
  local install_path="$INSTALL_DIR/$binary_name"
  release_fail_reason=""

  # 1. Resolve latest tag via GitHub redirect (HEAD request)
  local headers_file
  headers_file="$work/headers"
  local http_code
  if ! http_code=$(curl -sSI --max-time 30 -D "$headers_file" -o /dev/null -w "%{http_code}" "https://github.com/${project_repos[$proj]}/releases/latest" 2>/dev/null); then
    rm -f "$headers_file"
    release_fail_reason="Release lookup failed for $proj due to a network or transport error."
    return 1
  fi

  local location_line
  location_line=$(awk 'tolower($1) == "location:" {print $2}' "$headers_file" | tr -d '\r')
  rm -f "$headers_file"

  case "$http_code" in
    403|429)
      release_fail_reason="GitHub denied the release lookup for $proj (HTTP $http_code)."
      return 1
      ;;
    404)
      release_fail_reason="No published GitHub release for $proj."
      return 1
      ;;
    301|302|303|307|308) ;;
    *)
      release_fail_reason="Unexpected response looking up the latest release for $proj (HTTP $http_code)."
      return 1
      ;;
  esac

  local tag
  tag=$(echo "$location_line" | sed -n 's|.*/tag/\([^/?#]*\).*|\1|p')

  if [ -z "$tag" ]; then
    release_fail_reason="Could not resolve latest GitHub release for $proj."
    return 1
  fi

  # 2. Construct release asset candidates based on OS and ARCH
  local os_variants=("$OS")
  if [ "$OS" = "darwin" ]; then
    os_variants=("darwin" "mac")
  fi

  local arch_variants=("$ARCH")
  if [ "$ARCH" = "amd64" ]; then
    arch_variants=("amd64" "x86_64")
  elif [ "$ARCH" = "arm64" ]; then
    arch_variants=("arm64" "aarch64")
  fi

  local candidates=()
  for os_v in "${os_variants[@]}"; do
    for arch_v in "${arch_variants[@]}"; do
      candidates+=("${proj_lower}-${tag}-${os_v}-${arch_v}")
      candidates+=("${proj_lower}_${tag}_${os_v}_${arch_v}")
      candidates+=("${proj_lower}_${tag}_${os_v}_${arch_v}.tar.gz")
      candidates+=("${proj_lower}-${tag}-${os_v}-${arch_v}.tar.gz")
    done
  done

  local matched_url="" probe_issue=""
  for candidate in "${candidates[@]}"; do
    local candidate_url="https://github.com/${project_repos[$proj]}/releases/download/$tag/$candidate"
    local check_code
    if check_code=$(curl -sSIL --max-time 20 -o /dev/null -w "%{http_code}" "$candidate_url" 2>/dev/null); then
      case "$check_code" in
        200) matched_url="$candidate_url"; break ;;
        404|410) ;;
        *) probe_issue="HTTP $check_code" ;;
      esac
    else
      probe_issue="network or transport error"
    fi
  done

  if [ -z "$matched_url" ]; then
    if [[ -n $probe_issue ]]; then
      release_fail_reason="Could not verify release assets for $proj ($probe_issue)."
    else
      release_fail_reason="No compatible pre-compiled artifact found for $proj ($OS/$ARCH)."
    fi
    return 1
  fi

  echo "    Downloading $proj $tag (${matched_url##*/})..."
  local payload="$work/release"
  if ! curl -fsSL --connect-timeout 15 --max-time 300 -o "$payload" -- "$matched_url" || [[ ! -s $payload ]]; then
    release_fail_reason="Failed to download a non-empty release asset for $proj."
    return 1
  fi
  if [[ $matched_url == *.tar.gz ]]; then
    if ! mkdir "$work/extracted" || ! tar -xzf "$payload" -C "$work/extracted"; then
      release_fail_reason="Failed to extract release archive for $proj."
      return 1
    fi
    payload="$(find "$work/extracted" -type f -name "$proj_lower" -print -quit)"
    if [[ -z $payload ]]; then
      release_fail_reason="Release archive for $proj did not contain '$proj_lower'."
      return 1
    fi
  fi
  if publish_binary "$payload" "$install_path"; then
    return 0
  fi

  release_fail_reason="Could not install the release asset at $install_path."
  return 1
}

choose_destination() {
  local override
  read -r -p "    Override install directory [Default: $INSTALL_DIR]: " override <&3 || return 1
  override="${override:-$INSTALL_DIR}"
  mkdir -p -- "$override" && proj_install_dir="$(cd -- "$override" && pwd -P)"
}

build_from_source() {
  local src="$work/source" target reply package cmd_dir binary_name
  binary_name="$(project_binary_name "$proj")"
  local -a toolchains=() go_targets=()
  if ! command -v git >/dev/null; then
    fallback_reason="Git is needed to fetch source."
    return 1
  fi
  printf '    Fetching source from %s...\n' "${project_repos[$proj]}"
  if ! git clone --depth 1 -- "https://github.com/${project_repos[$proj]}.git" "$src"; then
    fallback_reason="Could not clone source."
    return 1
  fi

  [[ ! -f "$src/go.mod" ]] || toolchains+=(go)
  [[ ! -f "$src/Cargo.toml" ]] || toolchains+=(cargo)
  if ((${#toolchains[@]} == 0)); then
    fallback_reason="No supported build manifest found (go.mod or Cargo.toml)."
    return 1
  fi
  for target in "${toolchains[@]}"; do
    if command -v "$target" >/dev/null; then
      printf '    Detected %s (available).\n' "$target"
    else
      printf '    Detected %s (missing).\n' "$target"
    fi
  done
  target=${toolchains[0]}
  if ((${#toolchains[@]} > 1)); then
    read -r -p '    Choose toolchain (go/cargo): ' target <&3 || return 1
  fi
  if ! command -v "$target" >/dev/null; then
    fallback_reason="Toolchain '$target' is unavailable."
    return 1
  fi

  case "$target" in
    go)
      package=.
      for cmd_dir in "$src"/cmd/*/; do
        [[ -d $cmd_dir ]] && go_targets+=("./${cmd_dir#"$src/"}")
      done
      case ${#go_targets[@]} in
        1) package=${go_targets[0]%/} ;;
        0) ;;
        *) printf '    Command directories:\n'; printf '      %s\n' "${go_targets[@]}" ;;
      esac
      read -r -p "    Go build target [Default: $package]: " reply <&3 || return 1
      package=${reply:-$package}
      if [[ $package == -* || $(cd "$src" && go list -f '{{.Name}}' "$package") != main ]]; then
        fallback_reason="Go target '$package' must resolve to one main package."
        return 1
      fi
      if ! (cd "$src" && go build -o "$work/built" "$package"); then
        fallback_reason="go build failed for '$package'."
        return 1
      fi
      publish_binary "$work/built" "$proj_install_dir/$binary_name"
      ;;
    cargo)
      read -r -p "    Cargo binary target [Default: $proj]: " reply <&3 || return 1
      package=${reply:-$proj}
      if [[ ! $package =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]]; then
        fallback_reason="Invalid Cargo binary target."
        return 1
      fi
      if ! (cd "$src" && cargo build --release --target-dir "$work/cargo" --bin "$package"); then
        fallback_reason="Cargo build failed for '$package'. Specify the binary target defined by the project."
        return 1
      fi
      publish_binary "$work/cargo/release/$package" "$proj_install_dir/$binary_name"
      ;;
    *) fallback_reason="Invalid toolchain choice."; return 1 ;;
  esac
}

install_go_module() {
  local module file binary_name
  binary_name="$(project_binary_name "$proj")"
  local -a built=()
  if ! command -v go >/dev/null; then
    fallback_reason="Go is unavailable."
    return 1
  fi
  printf '    Module example: github.com/%s@latest\n' "${project_repos[$proj]}"
  read -r -p '    Go command package with version: ' module <&3 || return 1
  if [[ ! $module =~ ^[a-zA-Z0-9][a-zA-Z0-9._/-]*@[a-zA-Z0-9][a-zA-Z0-9._/+~-]*$ || $module == *...* ]]; then
    fallback_reason="Enter one versioned Go command package."
    return 1
  fi
  if ! mkdir "$work/gobin" || ! GOBIN="$work/gobin" go install "$module"; then
    fallback_reason="go install failed for '$module'."
    return 1
  fi
  for file in "$work"/gobin/*; do
    [[ -f $file && -x $file ]] && built+=("$file")
  done
  if ((${#built[@]} != 1)); then
    fallback_reason="go install did not produce exactly one executable."
    return 1
  fi
  publish_binary "${built[0]}" "$proj_install_dir/$binary_name"
}

install_custom_url() {
  local url binary_name
  binary_name="$(project_binary_name "$proj")"
  read -r -p "    Enter direct binary download URL for $proj: " url <&3 || return 1
  if [[ $url != https://* && $url != http://* ]]; then
    fallback_reason="Enter an HTTP or HTTPS download URL."
    return 1
  fi
  if ! curl -gfsSL --proto '=http,https' --proto-redir '=http,https' \
    --connect-timeout 15 --max-time 300 -o "$work/custom" -- "$url" || [[ ! -s "$work/custom" ]]; then
    fallback_reason="Custom URL did not return a non-empty download."
    return 1
  fi
  publish_binary "$work/custom" "$proj_install_dir/$binary_name"
}

echo "=========================================="
echo "          Dotfiles Binary Installer       "
echo "=========================================="

# Detect OS and Architecture robustly
OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64|amd64) ARCH="amd64" ;;
  aarch64|arm64) ARCH="arm64" ;;
  i386|i686) ARCH="386" ;;
  armv7l) ARCH="armv7" ;;
esac

echo "Detected OS: $OS, Architecture: $ARCH"
echo

for tool in curl jq fzf; do
  if ! command -v "$tool" >/dev/null; then
    printf 'Error: %s is required to fetch and select repositories.\n' "$tool" >&2
    exit 1
  fi
done

if ! { true </dev/tty; } 2>/dev/null; then
  echo "Error: the installer needs an interactive terminal." >&2
  exit 1
fi
exec 3<>/dev/tty

echo "Fetching public repositories for $GITHUB_OWNER..."
if ! public_repos="$(browse_public_repositories)"; then
  printf 'Error: could not load the public repository index at %s.\n' "$REPOSITORY_INDEX_URL" >&2
  exit 1
fi
if [[ -z $public_repos ]]; then
  echo "Error: no public repositories found for $GITHUB_OWNER." >&2
  exit 1
fi

declare -a projects=() labels=()
declare -A selected=() project_repos=()
while IFS= read -r label; do
  proj=${label%% *}
  [[ ! ${project_repos[$proj]:-} ]] || continue
  projects+=("$proj")
  labels+=("$label")
  project_repos[$proj]="$GITHUB_OWNER/$proj"
done <<< "$public_repos"

if fzf_output=$(printf '%s\n' "${labels[@]}" | fzf --multi --height=60% --reverse \
  --header='Type to filter | Tab to select | Enter to confirm | Esc to cancel' \
  --prompt='Select repositories > '); then
  while IFS= read -r label; do
    proj=${label%% *}
    [[ -n $proj && ${project_repos[$proj]:-} ]] || continue
    selected[$proj]=1
  done <<< "$fzf_output"
else
  picker_status=$?
  if [[ $picker_status != 1 && $picker_status != 130 ]]; then
    echo "Error: fzf failed (exit $picker_status)." >&2
    exit 1
  fi
fi

if [ ${#selected[@]} -eq 0 ]; then
  echo "No projects selected. Exiting."
  exit 0
fi

echo
read -r -p "Enter installation directory [Default: $DEFAULT_INSTALL_DIR]: " custom_install_dir <&3 || exit 0
INSTALL_DIR="${custom_install_dir:-$DEFAULT_INSTALL_DIR}"
mkdir -p -- "$INSTALL_DIR"
INSTALL_DIR="$(cd -- "$INSTALL_DIR" && pwd -P)"
scratch="$(mktemp -d)" || exit 1
pending=""
trap 'if [[ -n $pending ]]; then rm -f -- "$pending"; fi; rm -rf -- "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

echo
echo "------------------------------------------"
echo "Installing selected projects..."
echo "------------------------------------------"

installed_count=0
skipped_count=0
failed_count=0
installed_projects=()
skipped_projects=()
failed_projects=()

for proj in "${projects[@]}"; do
  [[ ${selected[$proj]:-} ]] || continue
  outcome=""
  installed_path=""
  fallback_reason=""
  method="release"
  work="$scratch/$proj"

  echo "--> Processing $proj..."

  if ! mkdir -- "$work"; then
    outcome="failed"
    release_fail_reason="Could not prepare a temporary workspace."
  else
    echo "    Resolving latest release for $proj..."
    if resolve_and_install_release "$proj"; then
      outcome="installed"
    fi
  fi

  if [ -z "$outcome" ]; then
    echo "    $release_fail_reason"
    echo "    Choose a fallback method:"
    echo "      1) Build from source (detect Go or Cargo)"
    echo "      2) go install (versioned Go command package)"
    echo "      3) Custom URL (direct binary download)"
    echo "      4) Skip this project"
    fallback_reason="Could not install the fallback output."
    if read -r -p "    Enter choice [1-4] (default 1): " fallback_choice <&3; then
      fallback_choice="${fallback_choice:-1}"
    else
      fallback_choice=""
    fi

    case "$fallback_choice" in
      1|2|3)
        if choose_destination; then
          case "$fallback_choice" in
            1) method="source build"; build_from_source && outcome="installed" ;;
            2) method="go install"; install_go_module && outcome="installed" ;;
            3) method="custom URL"; install_custom_url && outcome="installed" ;;
          esac
        else
          fallback_reason="Could not prepare the fallback installation directory."
        fi
        if [[ -z $outcome ]]; then echo "    $fallback_reason" >&2; fi
        ;;
      4)
        echo "    Skipping $proj."
        outcome="skipped"
        ;;
      "") fallback_reason="No fallback choice was read."; echo "    $fallback_reason" >&2 ;;
      *)
        fallback_reason="Invalid fallback choice '$fallback_choice' (expected 1–4)."
        echo "    $fallback_reason" >&2
        ;;
    esac
  fi

  case "$outcome" in
    installed)
      echo "    Installed $proj via $method to $installed_path."
      installed_count=$((installed_count + 1))
      installed_projects+=("$proj → $installed_path ($method)${release_fail_reason:+ — $release_fail_reason}")
      ;;
    skipped)
      skipped_count=$((skipped_count + 1))
      skipped_projects+=("$proj — $release_fail_reason")
      ;;
    *)
      failed_count=$((failed_count + 1))
      failed_projects+=("$proj — $release_fail_reason${fallback_reason:+ Fallback: $fallback_reason}")
      ;;
  esac
  echo
done

echo "=========================================="
echo "Installation Summary"
echo "=========================================="
echo
echo "Installed: $installed_count"
if [ "${#installed_projects[@]}" -gt 0 ]; then
  printf '  %s\n' "${installed_projects[@]}"
fi
echo "Skipped:   $skipped_count"
if [ "${#skipped_projects[@]}" -gt 0 ]; then
  printf '  %s\n' "${skipped_projects[@]}"
fi
echo "Failed:    $failed_count"
if [ "${#failed_projects[@]}" -gt 0 ]; then
  printf '  %s\n' "${failed_projects[@]}"
fi
echo
echo "Installation directory:"
echo "  $INSTALL_DIR"
echo
if [ "$failed_count" -eq 0 ]; then
  echo "Installation completed successfully."
else
  echo "Installation completed with issues."
fi
echo "Make sure $INSTALL_DIR is in your PATH."

exit $((failed_count > 0 ? 1 : 0))
