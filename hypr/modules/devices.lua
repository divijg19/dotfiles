-- devices.lua
-- Monitors, input devices and touchpad gestures.

local machine = require("modules.machine")

hl.monitor({
    output = machine.monitor,
    mode = "1920x1080@60.00100",
    position = "0x0",
    scale = 1,
})

-- Catch-all for monitors without an explicit rule (docked/external displays).
hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = "auto",
})

hl.device({
    name = "synps/2-synaptics-touchpad",
    sensitivity = 0.3,
    natural_scroll = false,
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace",
})
