-- machine.lua
-- Host-specific settings. This is the only file most users need to edit.

return {
    monitor = "eDP-1",
    mainMod = "SUPER",

    wallpapers = {
        primary = "~/Pictures/Wallpapers", -- file or directory
        fallback = "~/Pictures/Wallpapers/fallback.jpg",
        fit_mode = "cover",
        timeout = 300, -- seconds per image when primary is a directory
        order = "random",
    },

    screenshots = "~/Pictures/Screenshots",
}
