local ui = require("ui")
local bindings = require("bindings")
local status = require("status")
local refresh = require("refresh")
local badges = require("badges")

local preferences = {
  glyphs = "nerd", -- "unicode" or "ascii" for terminals without Powerline caps
  panes = {
    indicators = "both", -- Colour the active edge and point towards the active pane.
    labels = "off", -- Or opt in per window: set -w pane-border-status top
  },
}

-- Assembles the generated tmux.conf from the modules above.
return function(set, quote)
  return table.concat({
    [[# Generated from the Lua sources in tmux/. Regenerate with: lua tmux/generate.lua]],
    [[# Terminal capabilities: fixed slots preserve built-in entries on reload.
set -g default-terminal "tmux-256color"
set -s terminal-overrides[100] "*:RGB"
set -s terminal-features[100] "*:extkeys"
set -s extended-keys on
set -sq extended-keys-format csi-u
set -g xterm-keys on
set -s escape-time 0
set -g focus-events on
set -s set-clipboard on]],
    [[# Session and editor behavior.
set -g mouse on
set -g history-limit 100000
set -g base-index 1
set -g pane-base-index 1
set -g renumber-windows on
set -g repeat-time 1000
set -g allow-rename off
set -g mode-keys vi]],
    refresh(set, quote),
    badges(set, quote, preferences.glyphs),
    status(set, preferences.glyphs),
    ui(set, preferences.panes),
    bindings .. "\n",
  }, "\n\n")
end
