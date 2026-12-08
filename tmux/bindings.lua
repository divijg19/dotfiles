return [=[# Keep tmux's default key tables and the XDG-aware reload shortcut.
bind r source-file -F "#{?XDG_CONFIG_HOME,#{XDG_CONFIG_HOME},#{HOME}/.config}/tmux/tmux.conf" \; display-message "tmux.conf reloaded"

# Status clicks select in place. The default switch-client redraws the whole
# client on every click, even when the window is already current.
bind -n MouseDown1Status select-window -t =]=]
