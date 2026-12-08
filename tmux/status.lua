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
  nerd = { workspace = "◆", start = "", finish = "", active = "›", dot = "·", trim = "…", light = "\u{F09DE}" },
  unicode = { workspace = "◆", active = "›", dot = "·", trim = "…", light = "•" },
  ascii = { workspace = "@", active = ">", dot = "/", trim = "~", light = "o" },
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
  -- Mirror the modal state of the right indicators on the workspace label.
  local state = "#{?client_prefix," .. moon.attention
    .. ",#{?#{==:#{pane_mode},copy-mode}," .. moon.copy
    .. ",#{?window_zoomed_flag," .. moon.context
    .. ",#{?pane_synchronized," .. moon.activity
    .. ",#{?client_readonly," .. moon.attention .. "," .. moon.focus .. "}}}}}"
  local function stateful(text)
    -- No paint() here: it would escape the conditional's own commas.
    return "#[fg=" .. state .. ",bg=" .. moon.recessed .. ",none,bold]" .. text
  end
  local left = pad .. shaped(moon.recessed,
    stateful(pad .. glyph.workspace .. " ") .. stateful(session .. " ")) .. "#[default] "

  local window = when(wide(100), name("window_name", 16),
    when(roomy, name("window_name", 10), name("window_name", 6)))
  local index = "#{window_index}"
  -- Native OSC 133 state from the shell: blue while running, then the last
  -- exit code as green success, red failure or yellow interruption.
  -- Interactive apps stay open indefinitely; hide the light rather than
  -- showing a running dot (or a stale result from the previous command).
  local ignored = "#{m/r:" .. require("processes").ignored .. ",#{pane_current_command}}"
  local interactive = "#{!:" .. ignored .. "}"
  local function light(bg)
    -- The finished state reads the acknowledged marker: inactive windows keep
    -- it until visited, the active window clears it on entry.
    local status = "#{@moonline-exit}"
    -- Keep the numeric code only when the client has room; unknown width
    -- (headless servers, tests) counts as roomy.
    local code = when("#{e|>=:#{?#{client_width},#{client_width},999},80}", status)
    local running = paint(moon.focus, bg, " " .. glyph.light)
      .. when("#{e|>=:#{pane_command_duration},10}", paint(moon.muted, bg, " #{pane_command_duration}s"))
    local finished = when("#{==:" .. status .. ",0}", paint(moon.success, bg, " " .. glyph.light),
      when("#{e|>=:" .. status .. ",128}", paint(moon.attention, bg, " " .. glyph.light .. code),
        paint(moon.error, bg, " " .. glyph.light .. code)))
    -- tmux tests "0" as false, so success compares the string explicitly.
    return when(ignored, "",
      when("pane_command_running", running, when("#{!=:" .. status .. ",}", finished)))
  end
  local function alerts(bg)
    -- A bell asks for attention; a mark is independent.
    return when("window_bell_flag", paint(moon.attention, bg, " !", "bold"))
      .. when("window_marked_flag", paint(moon.attention, bg, " *"))
  end
  local idle = paint(moon.muted, moon.foundation, pad)
    .. when("window_last_flag", paint(moon.muted, moon.foundation, index, "underscore"),
      paint(moon.muted, moon.foundation, index))
    .. paint(moon.muted, moon.foundation, " " .. window) .. light(moon.foundation)
    .. alerts(moon.foundation)
  local selected = glyph.start and when(roomy, "", glyph.active) or glyph.active
  -- The current window shows the running timer only; dots are for the list,
  -- and the same ignored processes suppress the timer here.
  local timer = when(interactive,
    when("pane_command_running",
      when("#{e|>=:#{pane_command_duration},10}", paint(moon.muted, moon.elevated, " #{pane_command_duration}s"))))
  local active = shaped(moon.elevated,
    paint(moon.focus, moon.elevated, pad .. selected .. index, "bold")
    .. paint(moon.text, moon.elevated, " " .. window, "bold") .. timer
    .. alerts(moon.elevated) .. paint(moon.text, moon.elevated, pad))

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
    set("-g", "monitor-activity", "off"),
    set("-g", "activity-action", "none"),
    set("-g", "status-interval", "1"),
    -- Redraw the status line as soon as a command starts or finishes. Older
    -- tmux versions lack these hooks; -q keeps the load silent there.
    set("-gq", "pane-command-started[50]", "refresh-client -S"),
    set("-gq", "pane-command-finished[50]", "refresh-client -S"),
    -- Keep a result for inactive windows until they are visited, then clear it.
    set("-gq", "pane-command-finished[60]",
      [[if-shell -F '#{!:#{window_active}}' 'set -wF @moonline-exit "#{pane_command_status}"']]),
    set("-gq", "session-window-changed[60]", "set -wu @moonline-exit"),
    -- A client hook has no stable window context; the current window is the
    -- newly active one, so clear it without a nested -t target.
    set("-gq", "client-session-changed[60]", "set -wu @moonline-exit"),
  }, "\n")
end
