return [=[# Keep tmux's default key tables and the XDG-aware reload shortcut.
bind r source-file -F "#{?XDG_CONFIG_HOME,#{XDG_CONFIG_HOME},#{HOME}/.config}/tmux/tmux.conf" \; display-message "tmux.conf reloaded"

# Window name menu: the first item flips between naming by hand and by tmux.
bind , display-menu -T "Window #{window_index}: #{window_name}#{?automatic-rename, · auto, · manual}" -x W -y W \
  "#{?automatic-rename,Rename…,Reset to automatic}" n { if-shell -F '#{automatic-rename}' { command-prompt -I "#W" { rename-window -- "%%" } } { rename-window "#{E:automatic-rename-format}" ; set-window-option automatic-rename on } } \
  "Clear name" c { rename-window "" } \
  "" \
  "Rename session…" s { command-prompt -I "#S" { rename-session -- "%%" } }

# Status clicks select in place. The default switch-client redraws the whole
# client on every click, even when the window is already current.
bind -n MouseDown1Status select-window -t = \; set -pu @moonline-exit \; set -pu @moonline-exit-id \; set -wF @moonline-cache-gen "#{e|+:#{@moonline-cache-gen},1}" \; set -wqu @moonline-badges-ready

# A mouse press acknowledges the last result, then keeps the default behavior.
bind -n MouseDown1Pane select-pane -t = \; set -pu @moonline-exit \; set -pu @moonline-exit-id \; set -wF @moonline-cache-gen "#{e|+:#{@moonline-cache-gen},1}" \; set -wqu @moonline-badges-ready \; send-keys -M

# Enter is the natural acknowledgment even when no command starts (empty
# prompt) or the key goes to a full-screen app. Clear, then forward it.
bind -n Enter set -pu @moonline-exit \; set -pu @moonline-exit-id \; set -wF @moonline-cache-gen "#{e|+:#{@moonline-cache-gen},1}" \; set -wqu @moonline-badges-ready \; send-keys Enter]=]
