-- options.lua
-- Core Hyprland settings: layout, decoration, input and misc.

local theme = require("modules.theme")

hl.config({
    general = {
        gaps_in = theme.gaps.inner,
        gaps_out = theme.gaps.outer,

        border_size = theme.border.size,

        col = {
            active_border = { colors = theme.border.active, angle = theme.border.angle },
            inactive_border = theme.border.inactive,
        },

        resize_on_border = false,
        allow_tearing = false,
        layout = "dwindle",
    },

    decoration = {
        rounding = theme.rounding,
        rounding_power = 2,

        active_opacity = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled = true,
            range = 4,
            render_power = 3,
            color = "rgba(1a1a1aee)",
        },

        blur = {
            enabled = true,
            size = 3,
            passes = 1,
            vibrancy = 0.1696,
        },
    },

    misc = {
        force_default_wallpaper = 1, -- 0 or 1 disables the anime mascot wallpapers
        disable_hyprland_logo = true,
    },

    dwindle = {
        pseudotile = true,
        preserve_split = true,
    },

    master = {
        new_status = "master",
    },

    input = {
        kb_layout = "us",
        kb_variant = "",
        kb_model = "",
        kb_options = "",
        kb_rules = "",

        follow_mouse = 1,
        sensitivity = 0,

        touchpad = {
            natural_scroll = false,
        },
    },
})
