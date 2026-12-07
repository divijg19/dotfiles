-- hyprland.lua
-- Modular Lua configuration for Hyprland.
-- Requires a Hyprland build with Lua config support (Lua 5.5).
--
-- Layout:
--   modules/machine.lua    host-specific settings (edit this first)
--   modules/apps.lua       programs used by binds and autostart
--   modules/theme.lua      shared colors, gaps and opacity values
--   modules/options.lua    core settings
--   modules/animations.lua curves and animation leaves
--   modules/devices.lua    monitors, devices and gestures
--   modules/binds.lua      keybinds and mouse binds
--   modules/rules.lua      window, layer and workspace rules
--   modules/autostart.lua  environment, permissions and startup
--   modules/layouts/       optional custom Lua layouts

require("modules.options")
require("modules.animations")
require("modules.devices")
require("modules.binds")
require("modules.rules")
require("modules.autostart")
require("modules.layouts.spiral")
