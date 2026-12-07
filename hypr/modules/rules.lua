-- rules.lua
-- Window, layer and workspace rules.

local theme = require("modules.theme")

-- Ignore maximize requests from all apps.
hl.window_rule({
    name = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Fix dragging issues with XWayland windows.
hl.window_rule({
    name = "fix-xwayland-drags",
    match = {
        class = "^$",
        title = "^$",
        xwayland = true,
        float = true,
        fullscreen = false,
        pin = false,
    },
    no_focus = true,
})

-- Per-application opacity (active/inactive).
hl.window_rule({ name = "foot-opacity", match = { class = "^(foot)$" }, opacity = theme.opacity.terminal })
hl.window_rule({ name = "dolphin-opacity", match = { class = "^(dolphin)$" }, opacity = theme.opacity.fileManager })
hl.window_rule({ name = "spotify-opacity", match = { class = "^(Spotify)$" }, opacity = theme.opacity.spotify })

local braveOpacity = hl.window_rule({
    name = "brave-opacity",
    match = { class = "^(brave-hnpfjngllnobngcgfapefoaidbinmjnm-Default)$" },
    opacity = theme.opacity.brave,
})

-- Blur the waybar layer.
hl.layer_rule({
    name = "waybar-blur",
    match = { namespace = "waybar" },
    blur = true,
})

-- "Smart gaps" / no gaps when there is only one window.
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]", gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({ name = "no-gaps-wtv1", match = { float = false, workspace = "w[tv1]" }, border_size = 0, rounding = 0 })
-- hl.window_rule({ name = "no-gaps-f1", match = { float = false, workspace = "f[1]" }, border_size = 0, rounding = 0 })

return {
    brave_opacity = braveOpacity,
}
