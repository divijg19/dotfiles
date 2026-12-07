-- binds.lua
-- Keybinds, mouse binds and media keys.

local apps = require("modules.apps")
local machine = require("modules.machine")
local rules = require("modules.rules")

local mainMod = machine.mainMod

---@param path string
---@return string
local function expand(path)
    local home = os.getenv("HOME") or ""
    return (path:gsub("^~", function()
        return home
    end))
end

-- Run a dispatcher only when the active layout supports it.
---@param bind_table table<string, HLDispatcher>
---@return fun()
local function layout_bind(bind_table)
    return function()
        local workspace = hl.get_active_special_workspace() or hl.get_active_workspace()
        if not workspace then
            return
        end

        local layout = workspace.tiled_layout
        if bind_table[layout] then
            hl.dispatch(bind_table[layout])
        end
    end
end

-- Send a layout message only while the spiral layout is active.
---@param message string
---@return fun()
local function spiral_bind(message)
    return function()
        local workspace = hl.get_active_special_workspace() or hl.get_active_workspace()
        if workspace and workspace.tiled_layout == "spiral" then
            hl.dispatch(hl.dsp.layout(message))
        end
    end
end

-- Core binds
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(apps.terminal))
hl.bind(mainMod .. " + W", hl.dsp.window.close())
hl.bind(mainMod .. " + M", hl.dsp.exit())
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(apps.fileManager))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(apps.menu))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())

-- Toggle split only on layouts that implement it.
hl.bind(mainMod .. " + J", layout_bind({ dwindle = hl.dsp.layout("togglesplit") }))

-- Window state
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.window.pin())

-- Window groups
hl.bind(mainMod .. " + G", hl.dsp.group.toggle())
hl.bind(mainMod .. " + ALT + right", hl.dsp.group.next())
hl.bind(mainMod .. " + ALT + left", hl.dsp.group.prev())
hl.bind(mainMod .. " + ALT + SHIFT + right", hl.dsp.group.move_window({ forward = true }))
hl.bind(mainMod .. " + ALT + SHIFT + left", hl.dsp.group.move_window({ forward = false }))

-- Resize mode: enter with mainMod + SHIFT + R, leave with Escape/Return.
hl.define_submap("resize", "reset", function()
    local step = 20

    hl.bind("right", hl.dsp.window.resize({ x = step, y = 0, relative = true }), { repeating = true })
    hl.bind("left", hl.dsp.window.resize({ x = -step, y = 0, relative = true }), { repeating = true })
    hl.bind("up", hl.dsp.window.resize({ x = 0, y = -step, relative = true }), { repeating = true })
    hl.bind("down", hl.dsp.window.resize({ x = 0, y = step, relative = true }), { repeating = true })

    hl.bind("Escape", hl.dsp.submap("reset"))
    hl.bind("RETURN", hl.dsp.submap("reset"))
end)
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.submap("resize"))

-- Applications
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd(apps.browser))
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd(apps.chat))
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd(apps.editor))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("hyprlock"))
hl.bind("PRINT", hl.dsp.exec_cmd(("flameshot gui -c -p %q"):format(expand(machine.screenshots))))

-- Toggle the brave opacity rule at runtime.
hl.bind(mainMod .. " + SHIFT + B", function()
    rules.brave_opacity:set_enabled(not rules.brave_opacity:is_enabled())
end)

-- Focus
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + H", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + K", hl.dsp.focus({ direction = "up" }))

-- Workspaces: switch with mainMod + [0-9], move windows with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Special workspace (scratchpad)
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Scroll through workspaces
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Spiral layout messages (ignored unless spiral is active) and layout switch
hl.bind(mainMod .. " + ALT + R", spiral_bind("rotate"))
hl.bind(mainMod .. " + ALT + equal", spiral_bind("grow"))
hl.bind(mainMod .. " + ALT + minus", spiral_bind("shrink"))

hl.bind(mainMod .. " + ALT + L", function()
    local current = hl.get_config("general.layout")
    hl.config({ general = { layout = current == "spiral" and "dwindle" or "spiral" } })
end)

-- Volume and brightness
hl.bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioMicMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true, repeating = true }
)
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })

-- Media playback (requires playerctl)
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

-- Lock when the lid closes
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("hyprlock --immediate"), { locked = true })
