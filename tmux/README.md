# tmux

Tokyo Night Moon status line, native window list, shell-integration status
lights, and Git-aware window names.

## Layout

| File | Role |
|---|---|
| `tmux.conf` | Generated output; the only file deployed by `bootstrap.sh`. |
| `generate.lua` | Entry point: writes `tmux.conf` (`lua tmux/generate.lua`). |
| `init.lua` | Preferences and assembly of the generated config. |
| `theme.lua` | Tokyo Night Moon palette. |
| `status.lua` | Status line: workspace label, window list, lights, timers. |
| `naming.lua` | Automatic window names and the Git worktree cache. |
| `processes.lua` | Ignored interactive processes (single source of truth). |
| `ui.lua` | Panes, overlays, prompts, menus, copy-mode styles. |
| `bindings.lua` | Key bindings kept from tmux defaults. |

Regenerate after any Lua change; CI enforces it:

```sh
lua tmux/generate.lua
lua tmux/generate.lua --check
```

## Window labels

The project name is the Git worktree name when the cached path matches, else
the current directory. While a command runs, the foreground process name is
shown instead -- except for quiet apps.

`processes.lua` classifies foreground processes:

- `interactive`: editors, pagers, htop, lazygit -- always quiet;
- `launchers`: yazi, opencode, nested tmux -- quiet, but their newest child is
  resolved into `@moonline-fg` for context;
- `shells`: a nested shell (ssh, sudo, docker, another shell) is quiet only
  while it has no running child, so a waiting shell is not a task.

Every window carries a light after its name:

- blue while a command runs (after 1s; elapsed seconds after 10s),
- green on success, red on failure, yellow on signal exits (`>= 128`),
- the numeric exit code for failures only, when the client is at least 80 columns.

Successful results in the current window are not stored (the list keeps them
for background windows), so only actionable dots remain where you work.

Results are stored per pane in `@moonline-exit` and aggregated into the
window label, one dot per pane. `@moonline-exit-id` records the producing pane
and end time for future delayed clears; nothing consumes it yet.
Finished dots are cached per window in pane-index order
(`@moonline-badges*`), with the live pane loop as fallback. Running dots come
from that live loop and are appended after the sorted results, so they are not
index-ordered; with one running pane this is invisible. Failures survive
visits and clear on real input: Enter, the next command, a mode change, a
mouse press in the pane or on its label, or `send-keys`. Success also clears
for every pane when its window is activated, since seeing it is enough.
tmux cannot observe plain typing, so a bare letter press does not
acknowledge.

A window renamed by hand keeps its name: the refresh job leaves
`automatic-rename off` alone and restores the local option state after its
own renames. `<prefix> ,` recasts the existing window-rename command into 
a multiple choice menu for renaming options.

Unknown client width counts as compact for layout, but as wide for the numeric
exit code, so headless checks still see the code.

## State and hooks

Per pane: `@moonline-repo-path`, `@moonline-repo-name`, `@moonline-repo-gen`,
`@moonline-fg`, `@moonline-idle-shell`, `@moonline-fg-gen`, `@moonline-fg-time`,
`@moonline-exit`, `@moonline-exit-id`.
Per window: `@moonline-badges`, `@moonline-badges-short`,
`@moonline-badges-active`, `@moonline-badges-active-short`,
`@moonline-badges-ready`, `@moonline-cache-gen`.

- One refresh job runs on `pane-focus-in`, `pane-activity`,
  `pane-command-started` and `pane-command-finished`: it resolves the project
  name when the path changed and the foreground context, then renames once.
  The two parts keep separate generations, so activity can't starve a pending
  repo lookup.
- `pane-command-started`, `pane-mode-changed`, `after-send-keys` and mouse
  presses acknowledge results; `pane-command-started`/`pane-command-finished`
  also redraw the status line.
- Finished-result badges rebuild on command start/finish, mode changes and
  send-keys, and are invalidated on layout changes or acknowledgment.

Notes: `@moonline-exit-id` is reserved for a future delayed clear; nothing
consumes it yet. Monitor hooks (`set-hook -B`) are not used: they did not fire
reliably on tmux 3.8/3.8a in testing.

## Compatibility

Status lights and prompt hooks need tmux 3.8+ with a shell that emits OSC 133
(Fish does by default). Older tmux versions load the config silently via
`set -gq`, keep directory-based names, and show no lights. Glyph profiles
(`nerd`, `unicode`, `ascii`) are selected in `init.lua`.

## Checks

`.github/checks/tmux.py` exercises the generated config on a scratch server;
`.github/checks/fish.py` covers the Fish side.
