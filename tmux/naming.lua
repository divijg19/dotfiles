-- tmux owns the active-pane context and stops auto-renaming explicitly named windows.
return function(set, quote)
  local function basename(path)
    return "#{?#{==:#{" .. path .. "},#{HOME}},~,"
      .. "#{?#{==:#{" .. path .. "},/},/,#{b:" .. path .. "}}}"
  end
  local path = "#{?pane_current_path,#{pane_current_path},#{pane_start_path}}"
  local cached = "#{&&:#{!=:#{@moonline-repo-name},},#{==:#{@moonline-repo-path}," .. path .. "}}"
  local directory = "#{?pane_current_path," .. basename("pane_current_path")
    .. ",#{?pane_start_path," .. basename("pane_start_path") .. ",workspace}}"
  local project = "#{?" .. cached .. ",#{@moonline-repo-name}," .. directory .. "}"
  local app = "#{pane_current_command}"
  local ignored = "#{m/r:" .. require("processes").ignored .. "," .. app .. "}"
  -- Show the foreground process while it runs, except ignored interactive
  -- apps; the prompt itself always falls back to the project name.
  local format = "#{?pane_command_running,#{?" .. ignored .. "," .. project .. "," .. app .. "}," .. project .. "}"

  -- tmux has no Git/path-existence format. Update a per-pane cache when the
  -- path changes. A generation counter lets the newest lookup win: stale jobs
  -- exit without writing, so rapid directory changes are never dropped.
  -- Ignored apps keep the project label, so skip their lookups entirely.
  local needs_repo = "#{&&:#{automatic-rename}," .. path .. ","
    .. "#{!=:" .. path .. ",#{@moonline-repo-path}},#{!:" .. ignored .. "}}"
  local lookup = [[
pane=#{pane_id}
gen=#{@moonline-repo-gen}
cwd=#{q:@moonline-repo-path}
root=$(unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR; git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || root=
name=
if [ -n "$root" ]; then name=$(basename -- "$root"); fi
case "$name" in *';') name="${name%;}\;";; esac
# Drop the result if a newer request superseded this one.
[ "$(tmux show-options -pqv -t "$pane" @moonline-repo-gen)" = "$gen" ] || exit 0
# Apply the computed name now instead of waiting for tmux's rename timer;
# automatic naming resumes for later command-driven changes.
tmux set-option -pq -t "$pane" @moonline-repo-name "$name"
label=$(tmux display-message -p -t "$pane" '##{E:automatic-rename-format}') || exit 0
if [ -n "$label" ]; then
  tmux rename-window -t "$pane" "$label" ';' set-window-option -t "$pane" automatic-rename on
else
  tmux set-window-option -t "$pane" automatic-rename on
fi
exit 0
]]
  local hook_body = 'if-shell -F "' .. needs_repo .. '" {\n'
    .. '    set-option -pF @moonline-repo-path "' .. path .. '"\n'
    .. '    set-option -pF @moonline-repo-gen "#{e|+:#{@moonline-repo-gen},1}"\n'
    .. "    run-shell -b " .. quote(lookup) .. "\n  }"
  local hook = ' {\n  ' .. hook_body .. '\n}'
  return table.concat({
    "# Automatic names: foreground app, Git worktree, then directory.",
    set("-g", "automatic-rename-format", format),
    "set-hook -g pane-activity[100]" .. hook,
    -- Prompt return is the timely signal; -q keeps older tmux silent.
    set("-gq", "pane-command-finished[100]", hook_body),
    "set-hook -g pane-focus-in[100]" .. hook,
  }, "\n")
end
