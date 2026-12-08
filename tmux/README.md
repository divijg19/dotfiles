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
shown instead -- except for apps in `processes.lua`, which keep the project
name.

Inactive windows carry a light after the name:

- blue while a command runs (elapsed seconds after 10s),
- green on success, red on failure, yellow on signal exits (`>= 128`),
- the numeric exit code only when the client is at least 80 columns.

Results are stored per window in `@moonline-exit` and acknowledged: the marker
is set only when the command finishes in an inactive window and cleared when
that window becomes active. The current window shows only the running timer.

## State and hooks

Per pane: `@moonline-repo-path`, `@moonline-repo-name`, `@moonline-repo-gen`.
Per window: `@moonline-exit`.

- Naming refreshes on `pane-activity`, `pane-focus-in`, and
  `pane-command-finished` (the prompt-return signal).
- `pane-command-started`/`pane-command-finished` redraw the status line.
- `session-window-changed` and `client-session-changed` acknowledge results.

## Compatibility

Status lights and prompt hooks need tmux 3.8+ with a shell that emits OSC 133
(Fish does by default). Older tmux versions load the config silently via
`set -gq`, keep directory-based names, and show no lights. Glyph profiles
(`nerd`, `unicode`, `ascii`) are selected in `init.lua`.

## Checks

`.github/checks/tmux.py` exercises the generated config on a scratch server;
`.github/checks/fish.py` covers the Fish side.
