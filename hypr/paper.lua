-- paper.lua
-- hyprpaper settings. Regenerate hyprpaper.conf with: lua hypr/generate.lua
-- hyprpaper itself is hyprlang-only, so Lua is used as the source of truth here.

local machine = require("modules.machine")

return {
    wallpapers = {
        {
            monitor = machine.monitor,
            path = machine.wallpapers.primary,
            fit_mode = machine.wallpapers.fit_mode,
            timeout = machine.wallpapers.timeout,
            order = machine.wallpapers.order,
        },
        {
            monitor = "", -- fallback for monitors without a wallpaper
            path = machine.wallpapers.fallback,
            fit_mode = machine.wallpapers.fit_mode,
        },
    },

    splash = false,
    ipc = true,
}
