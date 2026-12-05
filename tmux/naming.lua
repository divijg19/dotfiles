-- tmux owns the active-pane context and stops auto-renaming explicitly named windows.
return function(set, quote)
  local app = "#{pane_current_command}"
  local meaningful = "#{m/r:^(nvim|vim|vi|lazygit|htop|btop|top|ssh)$," .. app .. "}"
  local function basename(path)
    return "#{?#{==:#{" .. path .. "},#{HOME}},~,"
      .. "#{?#{==:#{" .. path .. "},/},/,#{b:" .. path .. "}}}"
  end
  local path = "#{?pane_current_path,#{pane_current_path},#{pane_start_path}}"
  local cached = "#{&&:#{!=:#{@moonline-repo-name},},#{==:#{@moonline-repo-path}," .. path .. "}}"
  local directory = "#{?pane_current_path," .. basename("pane_current_path")
    .. ",#{?pane_start_path," .. basename("pane_start_path") .. ",workspace}}"
  local project = "#{?" .. cached .. ",#{@moonline-repo-name}," .. directory .. "}"
  local format = "#{?" .. meaningful .. "," .. app .. "," .. project .. "}"

  -- tmux has no Git/path-existence format. Update a per-pane cache on activity
  -- only when the path changes. One job per pane prevents out-of-order writes.
  local needs_repo = "#{&&:#{automatic-rename}," .. path .. ","
    .. "#{!=:" .. path .. ",#{@moonline-repo-path}},#{!:#{@moonline-repo-busy}}}"
  local lookup = [[
pane=#{pane_id}
cwd=#{q:@moonline-repo-path}
root=$(unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR; git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || root=
name=
if [ -n "$root" ]; then name=$(basename -- "$root"); fi
case "$name" in *';') name="${name%;}\;";; esac
# Reapply the same global value to request a native rename pass. Local overrides survive.
rename=$(tmux show-options -gv automatic-rename) || exit
tmux set-option -pq -t "$pane" @moonline-repo-name "$name" ';' \
  set-option -pqu -t "$pane" @moonline-repo-busy ';' \
  set-option -g automatic-rename "$rename" ';' \
  set-hook -Et "$pane" @moonline-refresh-repo
]]
  local hook = ' {\n  if-shell -F "' .. needs_repo .. '" {\n'
    .. '    set-option -p @moonline-repo-busy 1\n'
    .. '    set-option -pu @moonline-repo-name\n'
    .. '    set-option -pF @moonline-repo-path "' .. path .. '"\n'
    .. "    run-shell -b " .. quote(lookup) .. "\n  }\n}"
  return table.concat({
    "# Automatic names: foreground app, Git worktree, then directory.",
    set("-g", "automatic-rename-format", format),
    "set-hook -g @moonline-refresh-repo" .. hook,
    "set-hook -g pane-activity[100]" .. hook,
    "set-hook -g pane-focus-in[100]" .. hook,
  }, "\n")
end
