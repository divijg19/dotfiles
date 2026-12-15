-- Cache finished-result dots per window, ordered by pane index. The cache is
-- advisory: status.lua falls back to the live pane loop when it is not ready.
-- Its generation is window-scoped and re-checked before every write, so a
-- superseded rebuild can never mark stale content ready.

return function(set, quote, profile)
  local moon = require("theme")
  local glyph = assert(require("glyphs")[profile], "unknown glyph profile").light

  local template = [[
pane=#{pane_id}
gen=#{@moonline-cache-gen}
[ "$(tmux show-options -wqv -t "$pane" @moonline-cache-gen)" = "$gen" ] || exit 0
all_wide=
all_short=
fail_wide=
fail_short=
# sort -n is the ordering guarantee the P: loop cannot give.
for entry in $(tmux list-panes -t "$pane" -F '##{pane_index}:##{pane_id}:##{@moonline-exit}' | sort -n); do
  status=${entry#*:*:}
  [ -n "$status" ] || continue
  case "$status" in
    0) style="fg=@SUCCESS@" ;;
    *) if [ "$status" -ge 128 ]; then style="fg=@ATTENTION@"; else style="fg=@ERROR@"; fi ;;
  esac
  code=
  [ "$status" = 0 ] || code=$status
  all_wide="$all_wide #[${style}]@GLYPH@${code}"
  all_short="$all_short #[${style}]@GLYPH@"
  if [ "$status" != 0 ]; then
    fail_wide="$fail_wide #[${style}]@GLYPH@${status}"
    fail_short="$fail_short #[${style}]@GLYPH@"
  fi
done
# A newer request may have superseded this one while we walked the panes.
[ "$(tmux show-options -wqv -t "$pane" @moonline-cache-gen)" = "$gen" ] || exit 0
tmux set-option -wq -t "$pane" @moonline-badges "$all_wide" ';' \
  set-option -wq -t "$pane" @moonline-badges-short "$all_short" ';' \
  set-option -wq -t "$pane" @moonline-badges-active "$fail_wide" ';' \
  set-option -wq -t "$pane" @moonline-badges-active-short "$fail_short" ';' \
  set-option -wq -t "$pane" @moonline-badges-ready 1
exit 0
]]
  local lookup = template
    :gsub("@SUCCESS@", moon.success)
    :gsub("@ATTENTION@", moon.attention)
    :gsub("@ERROR@", moon.error)
    :gsub("@GLYPH@", glyph)

  local visited = [[
pane=#{pane_id}
# Success is acknowledged by sight; failures still need input. Bump the
# generation first so an in-flight rebuild cannot resurrect the old dots.
tmux set-option -wF -t "$pane" @moonline-cache-gen "#{e|+:#{@moonline-cache-gen},1}"
tmux list-panes -t "$pane" -F '##{pane_id} ##{@moonline-exit}' | while read -r id status; do
  [ "$status" = 0 ] || continue
  tmux set-option -pu -t "$id" @moonline-exit
  tmux set-option -pu -t "$id" @moonline-exit-id
done
tmux set-option -wqu -t "$pane" @moonline-badges-ready
exit 0
]]

  local hook_body = 'set-option -wF @moonline-cache-gen "#{e|+:#{@moonline-cache-gen},1}" ; run-shell -b '
    .. quote(lookup)

  return table.concat({
    "# Finished-result badges are cached per window, ordered by pane index.",
    -- Seeing a success acknowledges it, for every pane of the window.
    set("-gq", "session-window-changed[65]", "run-shell -b " .. quote(visited)),
    set("-gq", "window-pane-changed[65]", "run-shell -b " .. quote(visited)),
    set("-gq", "pane-command-finished[80]", hook_body),
    set("-gq", "pane-command-started[80]", hook_body),
    set("-gq", "pane-mode-changed[80]", hook_body),
    set("-gq", "after-send-keys[80]", hook_body),
    -- Layout changes can reorder panes; fall back until the next rebuild.
    set("-gq", "window-layout-changed[80]", "set -wqu @moonline-badges-ready"),
    set("-gq", "pane-exited[80]", "set -wqu @moonline-badges-ready"),
  }, "\n")
end
