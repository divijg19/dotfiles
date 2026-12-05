return [=[# Keep tmux's default key tables and the XDG-aware reload shortcut.
bind r source-file -F "#{?XDG_CONFIG_HOME,#{XDG_CONFIG_HOME},#{HOME}/.config}/tmux/tmux.conf" \; display-message "tmux.conf reloaded"]=]
