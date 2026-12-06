-- hyprpaper.lua
-- Modern Lua configuration for Hyprland 0.55+
-- Translated from the legacy hyprpaper.conf (hyprlang format).
-- Wallpaper settings can also be placed inline in hyprland.lua using hl.config().
-- Reference: https://wiki.hypr.land/hypr-ecosystem/user/hyprpaper/

-- Wallpaper configuration blocks (mapped from hyprpaper.conf wallpaper { ... } sections)
-- Each table entry represents a wallpaper section that hyprpaper will load.
--
-- Syntax from original conf (hyprlang):
-- wallpaper { monitor = DP-3 path = ~/wallpaper.jpg fit_mode = cover }
-- Modern Lua equivalent:
--
-- hl.config({
--     wallpaper = {
--         { monitor = "DP-3", path = "~/wallpaper.jpg", fit_mode = "cover" },
--     },
-- })

-- Or as individual hl.wallpaper() calls if using the newer API pattern:
--
-- hl.wallpaper({ monitor = "DP-3", path = "~/wallpaper.jpg", fit_mode = "cover" })

-- Global hyprpaper options (set via hl.config or command-line)
--
-- From original conf options:
-- splash = true/false
-- splash_offset = float (default 20)
-- splash_opacity = float (default 0.8)
-- ipc = true/false (enable IPC)

-- Default settings matching the original config intent
--
-- The original hyprpaper.conf typically contained:
-- preload = (optional list of images to preload)
-- wallpaper = { monitor = eDP-1, path = ~/Wallpapers/..., fit_mode = cover }
-- splash = true
--
-- Modern Lua approach: configure via hl.config() at startup.

hl.config({
    wallpaper = {
        -- Primary wallpaper (mapped from original $wallpaper or similar)
        -- Monitor eDP-1 with fallback path structure
        {
            monitor = "eDP-1",
            -- Path relative to HOME; adjust as needed for your system
            path = string.format("%s/.config/hypr/wallpapers/%s", os.getenv("HOME") or "", "theme-nightmoon"),
            fit_mode = "cover",
        },

        -- Fallback wallpaper if primary is unavailable
        {
            monitor = "",
            path = string.format("%s/.config/hypr/wallpapers/fallback.jpg", os.getenv("HOME") or ""),
            fit_mode = "cover",
        },
    },

    -- Splash screen options (mirroring original hyprpaper.conf splash settings)
    splash = true,
    splash_offset = 20,
    splash_opacity = 0.8,

    -- IPC enabled for remote control via hyprctl hyprpaper
    ipc = true,
})

-- Autostart: hyprpaper is typically added to the hyprland.start event
-- The original conf had: exec-once = waybar & hyprpaper & $browser
-- Modern Lua (in hyprland.lua):
--
-- hl.on("hyprland.start", function()
--     hl.exec_cmd("hyprpaper")
-- end)

-- To source or include this file from hyprland.lua:
-- require("hyprpaper.lua")
