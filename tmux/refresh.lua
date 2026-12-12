-- One refresh job per pane event: resolves the project name and the real
-- foreground context, then renames once. Each part keeps its own generation,
-- so a burst of foreground activity cannot starve a pending repo lookup.

return function(set, quote)
  local processes = require("processes")
  local app = "#{pane_current_command}"
  local path = "#{?pane_current_path,#{pane_current_path},#{pane_start_path}}"
  local function basename(value)
    return "#{?#{==:#{" .. value .. "},#{HOME}},~,"
      .. "#{?#{==:#{" .. value .. "},/},/,#{b:" .. value .. "}}}"
  end
  local cached = "#{&&:#{!=:#{@moonline-repo-name},},#{==:#{@moonline-repo-path}," .. path .. "}}"
  local directory = "#{?pane_current_path," .. basename("pane_current_path")
    .. ",#{?pane_start_path," .. basename("pane_start_path") .. ",workspace}}"
  local project = "#{?" .. cached .. ",#{@moonline-repo-name}," .. directory .. "}"
  -- Foreground app while a command runs, unless it is quiet; shells are never
  -- useful as names, so they keep the project name too.
  local shell = "#{m/r:" .. processes.shells .. ",#{pane_current_command}}"
  local running_name = "#{?" .. processes.quiet() .. "," .. project
    .. ",#{?" .. shell .. "," .. project .. "," .. app .. "}}"
  local format = "#{?pane_command_running," .. running_name .. "," .. project .. "}"
  local interesting = "#{||:#{m/r:" .. processes.launchers .. "," .. app .. "},"
    .. "#{&&:#{pane_command_running},#{m/r:" .. processes.shells .. "," .. app .. "}}}"
  local want_repo = "#{&&:#{automatic-rename},#{!=:" .. path .. ",#{@moonline-repo-path}},#{!:" .. processes.static_app() .. "}}"
  -- One hook serves both parts; the script decides which part still has work.
  local need = "#{||:" .. want_repo .. "," .. interesting .. "}"

  local lookup = [[
pane=#{pane_id}
active=#{pane_active}
repo_gen=#{@moonline-repo-gen}
fg_gen=#{@moonline-fg-gen}
key=#{pane_current_command}:#{pane_command_running}
# Sentinel-prefixed fields keep empty values from collapsing in `set --`.
state=$(tmux display-message -p -t "$pane" 'r#{@moonline-repo-gen} f#{@moonline-fg-gen} k#{@moonline-fg-key} t#{@moonline-fg-time}') || exit 0
set -- $state
saved_repo=${1#r}
saved_fg=${2#f}
saved_key=${3#k}
saved_time=${4#t}
repo_ok=0
[ "$saved_repo" = "$repo_gen" ] && repo_ok=1
fg_ok=0
[ "$saved_fg" = "$fg_gen" ] && fg_ok=1
# A part writes only if no newer request superseded it.
if [ "$repo_ok" = 0 ] && [ "$fg_ok" = 0 ]; then exit 0; fi
changed=0
if [ "$repo_ok" = 1 ]; then
  path=#{q:@moonline-repo-path}
  root=$(unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR; git -C "$path" rev-parse --show-toplevel 2>/dev/null) || root=
  name=
  if [ -n "$root" ]; then name=$(basename -- "$root"); fi
  case "$name" in *';') name="${name%;}\;";; esac
  if [ "$(tmux show-options -pqv -t "$pane" @moonline-repo-gen)" = "$repo_gen" ]; then
    tmux set-option -pq -t "$pane" @moonline-repo-name "$name"
    changed=1
  fi
fi
if [ "$fg_ok" = 1 ]; then
  now=$(date +%s)
  # Repo work is never throttled; repeated foreground walks are once a second.
  if [ "$saved_key" != "$key" ] || [ "$saved_time" != "$now" ]; then
    tmux set-option -pq -t "$pane" @moonline-fg-key "$key" ';' set-option -pq -t "$pane" @moonline-fg-time "$now"
    best=
    best_pid=
    queue=#{pane_pid}
    visited=0
    while [ -n "$queue" ] && [ "$visited" -lt 200 ]; do
      next=
      for p in $queue; do
        visited=$((visited + 1))
        for task in /proc/$p/task/*; do
          kids=
          read -r kids < "$task/children" 2>/dev/null
          for child in $kids; do
            next="$next $child"
            comm=
            read -r comm < /proc/$child/comm 2>/dev/null
            [ -n "$comm" ] || continue
            case "$comm" in
              ]] .. processes.target_glob .. [[)
                # Deeper wins; the queue is walked level by level.
                best=$comm
                best_pid=$child
                ;;
            esac
          done
        done
      done
      queue=$next
    done
    idle=0
    if [ -n "$best_pid" ]; then
      idle=1
      for task in /proc/$best_pid/task/*; do
        kids=
        read -r kids < "$task/children" 2>/dev/null
        [ -z "$kids" ] || idle=0
      done
    fi
    # A shell that is executing something is not the context; the real
    # foreground command already has a name. Only an idle shell wins.
    case "$best" in
      ]] .. processes.shell_glob .. [[) [ "$idle" = 1 ] || best= ;;
    esac
    if [ "$(tmux show-options -pqv -t "$pane" @moonline-fg-gen)" = "$fg_gen" ]; then
      tmux set-option -pq -t "$pane" @moonline-fg "$best" ';' set-option -pq -t "$pane" @moonline-idle-shell "$idle"
      changed=1
    fi
  fi
fi
if [ "$changed" = 1 ] && [ "$active" = 1 ]; then
  # Never override a name the user set by hand, and restore the local option
  # state afterwards instead of forcing automatic naming back on.
  if [ "$(tmux show-options -wAv -t "$pane" automatic-rename)" = on ]; then
    local_line=$(tmux show-options -w -t "$pane" automatic-rename 2>/dev/null)
    label=$(tmux display-message -p -t "$pane" '##{E:automatic-rename-format}') || label=
    if [ -n "$label" ]; then
      case "$local_line" in
        *" on") tmux rename-window -t "$pane" "$label" ';' set-window-option -t "$pane" automatic-rename on ;;
        *) tmux rename-window -t "$pane" "$label" ';' set-window-option -t "$pane" -u automatic-rename ;;
      esac
    fi
  fi
fi
exit 0
]]

  local bump_repo = 'set-option -pF @moonline-repo-gen "#{e|+:#{@moonline-repo-gen},1}"'
  local bump_fg = 'set-option -pF @moonline-fg-gen "#{e|+:#{@moonline-fg-gen},1}"'
  local hook_body = 'if-shell -F "' .. need .. '" {\n'
    .. '    if-shell -F "' .. want_repo .. '" {\n'
    .. '      set-option -pF @moonline-repo-path "' .. path .. '"\n'
    .. "      " .. bump_repo .. "\n"
    .. "    }\n"
    .. '    if-shell -F "' .. interesting .. '" {\n'
    .. "      " .. bump_fg .. "\n"
    .. "    }\n"
    .. "    run-shell -b " .. quote(lookup) .. "\n"
    .. "  } {\n"
    .. "    " .. bump_fg .. "\n"
    .. "    set-option -pu @moonline-fg\n"
    .. "    set-option -pu @moonline-idle-shell\n"
    .. "  }"

  return table.concat({
    "# Project name and foreground context refresh together, then rename once.",
    set("-g", "automatic-rename-format", format),
    set("-gq", "pane-focus-in[70]", hook_body),
    set("-gq", "pane-activity[70]", hook_body),
    set("-gq", "pane-command-started[70]", hook_body),
    set("-gq", "pane-command-finished[70]", hook_body),
  }, "\n")
end
