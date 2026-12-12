-- Process classes for window labels and the status light.
--
-- interactive: owns the screen; no running dot, project name stays.
-- launchers:   its children matter more than the app (yazi, opencode, tmux).
-- shells:      a waiting shell is not a task; the resolver decides idleness.
local M = {}

local interactive = { "nvim", "vim", "vi", "lazygit", "htop", "btop", "top", "less", "more", "man" }
local launchers = { "yazi", "opencode", "tmux" }
local shells = { "fish", "bash", "zsh", "sh", "dash", "ksh", "nu", "ssh", "sudo", "su", "docker", "podman" }

local function pattern(names)
  return "^(" .. table.concat(names, "|") .. ")$"
end

M.interactive = pattern(interactive)
M.launchers = pattern(launchers)
M.shells = pattern(shells)
-- Glob alternation for the resolver's shell `case`.
M.shell_glob = table.concat(shells, "|")
local targets = {}
for _, list in ipairs({ interactive, launchers, shells }) do
  for _, name in ipairs(list) do
    targets[name] = true
  end
end
local names = {}
for name in pairs(targets) do
  names[#names + 1] = name
end
table.sort(names)
M.target_glob = table.concat(names, "|")

--- Effective foreground app: a resolved child wins over the pane's own name.
function M.app()
  return "#{?@moonline-fg,#{@moonline-fg},#{pane_current_command}}"
end

--- Format that is true when the app owns its cwd (editors, launchers).
function M.static_app()
  local app = M.app()
  return "#{||:#{m/r:" .. M.interactive .. "," .. app .. "},#{m/r:" .. M.launchers .. "," .. app .. "}}"
end

--- Format that is true when the pane should stay quiet (no dot, no timer).
--- Reads the resolved app and the resolver's idle-shell flag; tmux treats "0"
--- as false, so the flag is compared explicitly.
function M.quiet()
  local app = M.app()
  return "#{||:#{m/r:" .. M.interactive .. "," .. app .. "},"
    .. "#{||:#{m/r:" .. M.launchers .. "," .. app .. "},"
    .. "#{&&:#{pane_command_running},#{==:#{@moonline-idle-shell},1}}}}"
end

return M
