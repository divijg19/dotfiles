# hypr

Hyprland configuration written in the native Lua config format.

## Layout

| Path | Purpose |
| --- | --- |
| `hyprland.lua` | Entry point; requires every module |
| `modules/machine.lua` | **Edit this first**: monitor, main modifier, wallpaper and screenshot paths |
| `modules/apps.lua` | Programs used by binds and autostart |
| `modules/theme.lua` | Shared colors, gaps, borders and opacity |
| `modules/options.lua` | Core settings (general, decoration, input, layouts) |
| `modules/animations.lua` | Bezier curves and animation leaves |
| `modules/devices.lua` | Monitors, input devices and gestures |
| `modules/binds.lua` | Keybinds, mouse binds and media keys |
| `modules/rules.lua` | Window, layer and workspace rules |
| `modules/autostart.lua` | Environment, permissions and startup commands |
| `modules/layouts/spiral.lua` | Optional custom Lua layout |

Modules are loaded with `require("modules.<name>")`; Hyprland resolves these relative to this directory.

## Custom layout

`modules/layouts/spiral.lua` registers a `spiral` layout:

- `SUPER + ALT + L` switches between `dwindle` and `spiral`
- `SUPER + ALT + R`, `SUPER + ALT + =`, `SUPER + ALT + -` send `rotate`, `grow`, `shrink` while spiral is active

Layout messages can also be sent manually with `hyprctl dispatch layoutmsg "<message>"` (`rotate`, `ratio <0.1..0.9>`, `grow`, `shrink`).

## hyprpaper

hyprpaper does not support Lua configuration, so `paper.lua` is the source of truth and `hyprpaper.conf` is generated. Wallpaper paths are set in `modules/machine.lua`:

```sh
lua hypr/generate.lua          # rewrite hyprpaper.conf
lua hypr/generate.lua --check  # fail if hyprpaper.conf is out of date
```

The legacy `.conf` files are kept for reference and are excluded from GitHub language statistics via `.gitattributes`.

## Tooling

- `stylua.toml`: formatting (4 spaces, 120 columns)
- `.luarc.json` + `types/hl.lua`: LuaLS definitions for the `hl` API subset in use

Validate locally:

```sh
find hypr -name '*.lua' -print0 | xargs -0 -n1 luac -p
stylua --check hypr
lua hypr/generate.lua --check
```
