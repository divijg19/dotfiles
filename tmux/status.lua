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

local glyphs = require("glyphs")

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
  local quiet = require("processes").quiet()
  local wide_code = "#{e|>=:#{?#{client_width},#{client_width},999},80}"
  local function running_dot(bg)
    return when("#{e|>=:#{pane_command_duration},1}", paint(moon.focus, bg, " " .. glyph.light))
      .. when("#{e|>=:#{pane_command_duration},10}", paint(moon.muted, bg, " #{pane_command_duration}s"))
  end
  local function live_lights(bg, success)
    -- One dot per pane: running (blue, with timer), or its last result. The
    -- P: loop gives each pane its own user options and state. The active
    -- window omits successful results, so only actionable dots remain.
    local status = "#{@moonline-exit}"
    -- Keep the numeric code only when the client has room; unknown width
    -- (headless servers, tests) counts as roomy.
    local code = when(wide_code, status)
    local finished = when("#{==:" .. status .. ",0}", success and paint(moon.success, bg, " " .. glyph.light) or "",
      when("#{e|>=:" .. status .. ",128}", paint(moon.attention, bg, " " .. glyph.light .. code),
        paint(moon.error, bg, " " .. glyph.light .. code)))
    -- tmux tests "0" as false, so success compares the string explicitly.
    return "#{P:" .. when(quiet, "",
      when("pane_command_running", running_dot(bg), when("#{!=:" .. status .. ",}", finished))) .. "}"
  end
  local function running_lights(bg)
    return "#{P:" .. when(quiet, "", when("pane_command_running", running_dot(bg))) .. "}"
  end
  local function badges(bg, success)
    -- Prefer the window cache (ordered by pane index) for finished results,
    -- then append live running dots. Fall back to the full live loop when the
    -- cache is unavailable or invalidated.
    local cached = success and "#{@moonline-badges}" or "#{@moonline-badges-active}"
    local short = success and "#{@moonline-badges-short}" or "#{@moonline-badges-active-short}"
    return when("@moonline-badges-ready",
      when(wide_code, cached, short) .. running_lights(bg),
      live_lights(bg, success))
  end
  local function alerts(bg)
    -- A bell asks for attention; a mark is independent.
    return when("window_bell_flag", paint(moon.attention, bg, " !", "bold"))
      .. when("window_marked_flag", paint(moon.attention, bg, " *"))
  end
  local idle = paint(moon.muted, moon.foundation, pad)
    .. when("window_last_flag", paint(moon.muted, moon.foundation, index, "underscore"),
      paint(moon.muted, moon.foundation, index))
    .. paint(moon.muted, moon.foundation, " " .. window)
    .. badges(moon.foundation, true) .. alerts(moon.foundation)
  local selected = glyph.start and when(roomy, "", glyph.active) or glyph.active
  local active = shaped(moon.elevated,
    paint(moon.focus, moon.elevated, pad .. selected .. index, "bold")
    .. paint(moon.text, moon.elevated, " " .. window, "bold")
    .. badges(moon.elevated, false) .. alerts(moon.elevated)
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
    set("-g", "monitor-activity", "off"),
    set("-g", "activity-action", "none"),
    set("-g", "status-interval", "1"),
    -- Hook index map: [50] redraw, [60] result acknowledgment, [65] sight
    -- acknowledgment, [70] name/foreground refresh, [80] badge cache.
    -- Redraw the status line as soon as a command starts or finishes. Older
    -- tmux versions lack these hooks; -q keeps the load silent there.
    set("-gq", "pane-command-started[50]", "refresh-client -S"),
    set("-gq", "pane-command-finished[50]", "refresh-client -S"),
    -- Keep the result until real input acknowledges it: a new command, a mode,
    -- a mouse press, or send-keys. Plain typing cannot be observed by tmux.
    -- Markers live per pane; the id is reserved for a future delayed clear.
    set(
      "-gq",
      "pane-command-finished[60]",
      "if-shell -F '#{&&:#{window_active},#{==:#{pane_command_status},0}}' "
        .. "'set -pu @moonline-exit ; set -pu @moonline-exit-id' "
        .. "'set -pF @moonline-exit \"#{pane_command_status}\" ; "
        .. "set -pF @moonline-exit-id \"#{pane_command_end_time}:#{pane_id}\"'"
    ),
    set("-gq", "pane-command-started[60]", "set -pu @moonline-exit ; set -pu @moonline-exit-id"),
    set("-gq", "pane-mode-changed[60]", "set -pu @moonline-exit ; set -pu @moonline-exit-id"),
    set("-gq", "after-send-keys[60]", "set -pu @moonline-exit ; set -pu @moonline-exit-id"),
  }, "\n")
end
