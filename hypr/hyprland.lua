-- hyprland.lua
-- Modern Lua configuration for Hyprland 0.55+
-- Translated from the legacy hyprland.conf (hyprlang format).
-- Requires Hyprland >= 0.55 (Lua scripting enabled).
-- Uses the official Hyprland Lua API (hl.config, hl.bind, hl.on, hl.env, etc.).
--
-- Reference: https://raw.githubusercontent.com/hyprwm/Hyprland/main/example/hyprland.lua

-- Module setup
local mainMod = "SUPER"

----------------------------------------------------------------------------------
-- CONFIGURATION BLOCK
----------------------------------------------------------------------------------
-- All top-level settings are wrapped in hl.config() so Hyprland can parse them.
-- The old hyprlang format (general { ... }, decoration { ... }) is still supported,
-- but the hl.config() pattern is the modern, explicit way.
----------------------------------------------------------------------------------
hl.config({
    general = {
        gaps_in = 3,
        gaps_out = 8,

        border_size = 2,

        col = {
            active_border = "rgba(b8e6ffff) rgba(1e3a5fff) 45deg",
            inactive_border = "rgba(595959aa)",
        },

        resize_on_border = false,
        allow_tearing = false,
        layout = "dwindle",
    },

    decoration = {
        rounding = 10,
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

    animations = {
        enabled = true,
    },

    misc = {
        force_default_wallpaper = 1,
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

    device = {
        {
            name = "synps/2-synaptics-touchpad",
            sensitivity = 0.3,
            natural_scroll = false,
        },
    },

    monitor = {
        {
            name = "eDP-1",
            mode = "1920x1080@60.00100",
            pos = "0x0",
            scale = 1,
        },
    },

    windowrules = {
        windowrulev2 = {
            suppress_maximize = "yes",
            class = "*",
            title = "*",
            xwayland = "1",
            floating = "1",
            fullscreen = "0",
            pinned = "0",
        },
        dwindle = {
            pseudotile = "true",
            preserve_split = "true",
        },
    },
})

----------------------------------------------------------------------------------
-- KEYBINDINGS
----------------------------------------------------------------------------------
-- All keybindings use hl.bind(keys, dispatcher) with the SUPER modifier.
-- The original hyprland.conf used $mainMod = SUPER with binds like:
--   bind = $mainMod, RETURN, exec, $terminal
--   bind = $mainMod, W, killactive,
--   etc.
--
-- Modern API equivalents:
--   hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))
--   hl.bind(mainMod .. " + W", hl.dsp.killactive)
--   hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
--   hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
--   hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
--   hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
--   hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
--   Arrow focus keys use hl.dsp.focus({ direction = "left" }) etc.
--   Workspace switching loops use the pattern from the official example.
--   Multimedia keys use hl.dsp.exec_cmd with locked/repeating options.

local terminal = "foot"
local fileManager = "dolphin"
local menu = "wofi --show drun"
local browser = "brave-browser --new-window https://www.google.com/"
local editor = "fish -c v"

-- Core binds
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + W", hl.dsp.killactive)
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())

-- Arrow focus
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- Workspace switching (mainMod + [0-9]) and moving windows between workspaces
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Special workspace (scratchpad)
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Scroll through workspaces with mouse
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mouse (mouse:272 = BUTTON_LEFT, mouse:273 = BUTTON_RIGHT typically)
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys (volume/brightness)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })

-- Playerctl (requires playerctl)
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

-- Lid switch / lock screen
hl.bind("", hl.dsp.exec_cmd("hyprlock --immediate"), { locked = true, repeating = true })

----------------------------------------------------------------------------------
-- AUTOSTART
----------------------------------------------------------------------------------
-- On hyprland startup, run the autostart commands via hl.on("hyprland.start", fn).
-- The original conf used exec-once = $terminal, exec-once = nm-applet & blueman-applet,
-- exec-once = waybar & hyprpaper & $browser
--
-- Modern approach: listen for the hyprland.start event and exec commands.
--
hl.on("hyprland.start", function()
    hl.exec_cmd(terminal)
    hl.exec_cmd("nm-applet & blueman-applet")
    hl.exec_cmd("waybar & hyprpaper & " .. browser)
end)

----------------------------------------------------------------------------------
-- ENVIRONMENT VARIABLES
----------------------------------------------------------------------------------
-- The original conf had: env = XCURSOR_SIZE,24 and env = HYPRCURSOR_SIZE,24
-- Modern API: hl.env("KEY", "VALUE")
--
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

----------------------------------------------------------------------------------
-- WINDOW RULES
----------------------------------------------------------------------------------
-- Window rules from the original conf:
-- windowrulev2 = suppressevent maximize, class:.*
-- windowrulev2 = nofocus,class:^$,title:^$,xwayland:1,floating:1,fullscreen:0,pinned:0
--
-- Modern API equivalents using hl.window_rule():
--
-- Suppress maximize events for all windows
local suppressMaximizeRule = hl.window_rule({
    name = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Fix XWayland dragging issues
hl.window_rule({
    name = "fix-xwayland-drags",
    match = {
        class = "^$",
        title = "^$",
        xwayland = true,
        float = true,
        fullscreen = false,
        pinned = false,
    },
    no_focus = true,
})
