local moon = require("theme")
local style = moon.style

return function(set, panes)
  local selection = style(moon.text, moon.selection, "bold")
  -- Native overlay titles and box lines share a colour.
  local edge = style(moon.muted, moon.elevated)
  local active_preview = "#{||:#{&&:#{pane_format},#{pane_active}},#{&&:#{window_format},#{window_active}}}"
  -- tmux draws over the status line. Fill its full default width, but leave
  -- copy-mode search and other in-pane prompts on their native surfaces.
  local in_pane = "#{m/r:(^|#,)IS(PANE|MODE)($|#,),#{prompt_flags}}"
  local fill = "#{?" .. in_pane .. ",,#,fill=" .. moon.elevated .. "}"
  local message_style = style(moon.text, moon.elevated) .. fill
  local one_key = "#{m/r:(^|#,)SINGLE($|#,),#{prompt_flags}}"
  local label_fg = "#{?" .. one_key .. "," .. moon.attention .. "," .. moon.focus .. "}"
  -- tmux draws the editable buffer separately using the base message style.
  local message_format = "#[#{?command_prompt,#{E:message-command-style},#{E:message-style}}]"
    .. "#{?prompt_type,#[fg=" .. label_fg .. "#,bold],}"
    .. "#{?" .. in_pane .. ",, }#{message}"
  local pane_label = "#{?#{>:#{window_panes},1},"
    .. "#[fg=#{?pane_active," .. moon.focus .. "," .. moon.muted .. "}]"
    .. " #{pane_index} #{=/16/~;q/h:pane_current_command} #[default],}"

  return table.concat({
    "# Panes: use the native two-pane half-border and directional markers.",
    set("-g", "pane-border-lines", "single"),
    set("-g", "pane-border-indicators", panes.indicators),
    set("-g", "pane-border-status", panes.labels),
    set("-g", "pane-border-format", pane_label),
    set("-g", "pane-border-style", "fg=" .. moon.border),
    set("-g", "pane-active-border-style", "fg=" .. moon.focus),
    set("-g", "display-panes-colour", moon.secondary_border),
    set("-g", "display-panes-active-colour", moon.focus),
    "",
    "# Prompts and native overlays.",
    set("-g", "message-style", message_style),
    set("-g", "message-command-style", message_style),
    set("-gq", "message-format", message_format),
    set("-gq", "prompt-cursor-colour", moon.focus),
    set("-gq", "prompt-command-cursor-colour", moon.context),
    set("-g", "mode-style", selection),
    set("-g", "clock-mode-style", "24"),
    set("-g", "clock-mode-colour", moon.context),
    set("-gq", "menu-style", style(moon.text, moon.elevated)),
    set("-gq", "menu-border-style", edge),
    set("-gq", "menu-selected-style", selection),
    set("-gq", "menu-border-lines", "rounded"),
    set("-gq", "popup-style", style(moon.text, moon.elevated)),
    set("-gq", "popup-border-style", edge),
    set("-gq", "popup-border-lines", "rounded"),
    set("-gq", "tree-mode-border-style", style(moon.muted, moon.recessed)),
    set("-gq", "tree-mode-selection-style", selection),
    set("-gq", "tree-mode-preview-style", "fg=#{?" .. active_preview .. "," .. moon.focus .. "," .. moon.muted .. "}"),
    set("-gq", "tree-mode-preview-format",
      "#{?pane_format,p#{pane_index} #{=/16/~;q/h:pane_current_command},#{window_index} #{=/20/~;q/h:window_name}}"),
    "",
    "# Older tmux versions fall back to mode-style for newer copy-mode options.",
    set("-gq", "copy-mode-selection-style", style(moon.recessed, moon.copy, "bold")),
    set("-gq", "copy-mode-position-style", style(moon.copy, moon.elevated, "bold")),
    set("-gq", "copy-mode-match-style", style(moon.attention, moon.elevated)),
    set("-gq", "copy-mode-current-match-style", style(moon.recessed, moon.attention)),
    set("-gq", "copy-mode-mark-style", style(moon.copy, moon.elevated)),
  }, "\n")
end
