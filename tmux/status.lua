local moon = require("theme")

local function when(condition, yes, no)
  return "#{?" .. condition .. "," .. yes .. "," .. (no or "") .. "}"
end

local function wide(columns)
  return "#{e|>=:#{client_width}," .. columns .. "}"
end

local function paint(fg, bg, text, emphasis)
  -- Quote the style's commas so it can also appear inside a native conditional.
  return "#[" .. moon.style(fg, bg, emphasis):gsub(",", "#,") .. "]" .. text
end

local glyphs = {
  nerd = { workspace = "◆", start = "", finish = "", active = "›", activity = "•", dot = "·", trim = "…" },
  unicode = { workspace = "◆", active = "›", activity = "•", dot = "·", trim = "…" },
  ascii = { workspace = "@", active = ">", activity = "+", dot = "/", trim = "~" },
}

return function(set, profile)
  local glyph = assert(glyphs[profile], "glyph profile must be nerd, unicode or ascii")
  local roomy = wide(60)
  local pad = when(roomy, " ")
  local function name(value, cells)
    -- Quote dynamic style markup before applying a terminal-cell limit.
    return "#{=/" .. cells .. "/" .. glyph.trim .. ";q/h:" .. value .. "}"
  end
  local function shaped(bg, body)
    if not glyph.start then
      return body
    end
    local left = paint(bg, moon.foundation, glyph.start)
    local right = paint(bg, moon.foundation, glyph.finish)
    return when(roomy, left) .. body .. when(roomy, right)
  end

  local session = when(wide(80), name("session_name", 13), name("session_name", 6))
  local left = pad .. shaped(moon.recessed,
    paint(moon.focus, moon.recessed, pad .. glyph.workspace .. " ", "bold")
    .. paint(moon.text, moon.recessed, session .. " ", "bold")) .. "#[default] "

  local window = when(wide(100), name("window_name", 16),
    when(roomy, name("window_name", 10), name("window_name", 6)))
  local index = "#{window_index}"
  local function alerts(bg)
    -- A bell supersedes ordinary activity; a mark is independent.
    return when("window_bell_flag", paint(moon.error, bg, " !", "bold"),
        when("window_activity_flag", paint(moon.activity, bg, " " .. glyph.activity)))
      .. when("window_marked_flag", paint(moon.attention, bg, " *"))
  end
  local idle = paint(moon.muted, moon.foundation, pad)
    .. when("window_last_flag", paint(moon.muted, moon.foundation, index, "underscore"),
      paint(moon.muted, moon.foundation, index))
    .. paint(moon.muted, moon.foundation, " " .. window) .. alerts(moon.foundation)
  local selected = glyph.start and when(roomy, "", glyph.active) or glyph.active
  local active = shaped(moon.elevated,
    paint(moon.focus, moon.elevated, pad .. selected .. index, "bold")
    .. paint(moon.text, moon.elevated, " " .. window, "bold") .. alerts(moon.elevated)
    .. paint(moon.text, moon.elevated, pad))

  -- Reserve the prefix cell(s) on both sides of the toggle. The anchor,
  -- scroll offset, and mouse ranges stay put even when the list overflows.
  local prefix = when("client_prefix",
    paint(moon.attention, moon.recessed, when(roomy, " PREFIX", " ^"), "bold"),
    paint(moon.muted, moon.foundation, when(roomy, "       ", "  ")))
  local copy = when("#{==:#{pane_mode},copy-mode}", paint(moon.copy, moon.recessed, " COPY", "bold"))
  local zoom = when("window_zoomed_flag", paint(moon.context, moon.recessed, " ZOOM", "bold"))
  local readonly = when("client_readonly", paint(moon.attention, moon.recessed, " RO", "bold"))

  -- Decide optional pane context independently of modal state to avoid reflow
  -- on prefix. Budget for the list and the worst case of simultaneous modes.
  local spare = "#{e|-:#{client_width},#{e|*:#{session_windows},11}}"
  local pane_room = "#{&&:" .. wide(80) .. ",#{e|>=:" .. spare .. ",30},#{e|>:#{window_panes},1}}"
  local panes = when(pane_room, paint(moon.context, moon.foundation, "  p#{pane_index}")
    .. paint(moon.text, moon.foundation, " " .. glyph.dot .. " #{window_panes} panes"))
  local right = prefix .. copy .. zoom .. readonly .. panes .. "#[default] "

  return table.concat({
    "# Moonline: tmux owns the native window list, scroll focus and mouse ranges.",
    set("-g", "status", "on"),
    set("-g", "status-position", "bottom"),
    set("-g", "status-justify", "left"),
    set("-g", "status-style", moon.style(moon.muted, moon.foundation)),
    set("-g", "status-left-length", "22"),
    set("-g", "status-left-style", "default"),
    set("-g", "status-left", left),
    set("-g", "status-right-length", "64"),
    set("-g", "status-right-style", "default"),
    set("-g", "status-right", right),
    set("-g", "window-status-format", idle),
    set("-g", "window-status-current-format", active),
    set("-g", "window-status-separator", " "),
    set("-g", "window-status-style", "default"),
    set("-g", "window-status-current-style", "default"),
    set("-g", "window-status-last-style", "default"),
    set("-g", "window-status-activity-style", "default"),
    set("-g", "window-status-bell-style", "default"),
    set("-g", "monitor-activity", "on"),
    set("-g", "activity-action", "none"),
  }, "\n")
end
