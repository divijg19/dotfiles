test -d "$HOME/.bun"; or return

set -gx BUN_INSTALL "$HOME/.bun"
fish_add_path --path "$BUN_INSTALL/bin"
