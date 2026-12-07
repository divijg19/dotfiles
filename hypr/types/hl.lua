-- hl.lua
-- LuaLS definitions for the Hyprland `hl` API used by this config.
-- Hyprland generates the full stubs at build time; this is the subset we use.

---@meta

---@class HLDispatcher
local HLDispatcher = {}

---@class HLKeybind
---@field set_enabled fun(self: HLKeybind, enabled: boolean)
---@field is_enabled fun(self: HLKeybind): boolean
---@field remove fun(self: HLKeybind)
---@field unbind fun(self: HLKeybind)
local HLKeybind = {}

---@class HLRule
---@field set_enabled fun(self: HLRule, enabled: boolean)
---@field is_enabled fun(self: HLRule): boolean
local HLRule = {}

---@class HLSubscription
---@field set_enabled fun(self: HLSubscription, enabled: boolean)
---@field is_enabled fun(self: HLSubscription): boolean
local HLSubscription = {}

---@class HLWorkspace
---@field id integer
---@field name string
---@field tiled_layout string
---@field is_empty boolean
---@field monitor HLMonitor
local HLWorkspace = {}

---@class HLMonitor
---@field name string
---@field active_workspace HLWorkspace
---@field special_workspace HLWorkspace
local HLMonitor = {}

---@class HLWindow
---@field class string
---@field title string
---@field workspace HLWorkspace
local HLWindow = {}

---@class HLLayoutTarget
---@field place fun(self: HLLayoutTarget, area: table)
local HLLayoutTarget = {}

---@class HLLayoutContext
---@field targets HLLayoutTarget[]
---@field area table
---@field split fun(self: HLLayoutContext, area: table, side: string, ratio: number): table
---@field grid_cell fun(self: HLLayoutContext, index: integer, columns: integer): table
local HLLayoutContext = {}

---@class HLLayoutProvider
---@field recalculate fun(ctx: HLLayoutContext)
---@field layout_msg? fun(ctx: HLLayoutContext, msg: string): string|boolean|nil
local HLLayoutProvider = {}

---@class HLLayout
---@field register fun(name: string, provider: HLLayoutProvider)
local HLLayout = {}

---@class HLWindowDispatchers
---@field close fun(): HLDispatcher
---@field kill fun(args?: table): HLDispatcher
---@field float fun(args?: table): HLDispatcher
---@field fullscreen fun(args?: table): HLDispatcher
---@field pseudo fun(): HLDispatcher
---@field pin fun(args?: table): HLDispatcher
---@field drag fun(): HLDispatcher
---@field resize fun(args?: table): HLDispatcher
---@field move fun(args: table): HLDispatcher
local HLWindowDispatchers = {}

---@class HLGroupDispatchers
---@field toggle fun(): HLDispatcher
---@field next fun(): HLDispatcher
---@field prev fun(): HLDispatcher
---@field move_window fun(args?: table): HLDispatcher
local HLGroupDispatchers = {}

---@class HLWorkspaceDispatchers
---@field toggle_special fun(name?: string): HLDispatcher
---@field rename fun(args: table): HLDispatcher
---@field move fun(args: table): HLDispatcher
---@field show fun(args: table): HLDispatcher
local HLWorkspaceDispatchers = {}

---@class HLDispatchers
---@field exec_cmd fun(command: string): HLDispatcher
---@field exit fun(): HLDispatcher
---@field layout fun(message: string): HLDispatcher
---@field focus fun(args: table): HLDispatcher
---@field submap fun(name: string): HLDispatcher
---@field window HLWindowDispatchers
---@field workspace HLWorkspaceDispatchers
---@field group HLGroupDispatchers
local HLDispatchers = {}

---@class HL
---@field config fun(config: table)
---@field get_config fun(path: string): any
---@field curve fun(name: string, curve: table)
---@field animation fun(animation: table)
---@field bind fun(keys: string, dispatcher: HLDispatcher|fun(), options?: table): HLKeybind
---@field window_rule fun(rule: table): HLRule
---@field layer_rule fun(rule: table): HLRule
---@field workspace_rule fun(rule: table): HLRule
---@field monitor fun(monitor: table)
---@field device fun(device: table)
---@field gesture fun(gesture: table)
---@field env fun(name: string, value: string)
---@field exec_cmd fun(command: string)
---@field on fun(event: string, callback: fun(...)): HLSubscription
---@field define_submap fun(name: string, reset: string?, fn: fun())
---@field dispatch fun(dispatcher: HLDispatcher)
---@field permission fun(path: string, permission: string, mode: string)
---@field get_active_workspace fun(): HLWorkspace?
---@field get_active_special_workspace fun(): HLWorkspace?
---@field get_active_monitor fun(): HLMonitor?
---@field get_active_window fun(): HLWindow?
---@field dsp HLDispatchers
---@field layout HLLayout
hl = {}
