-- spiral.lua
-- Custom Lua layout, adapted from the Hyprland example layouts.
-- Enable it with: hyprctl keyword general:layout spiral
-- Layout messages: hyprctl dispatch layoutmsg "rotate" (also: ratio <0.1..0.9>, grow, shrink)

local state = {
    ratio = 0.58,
    offset = 0,
}

local sides = { "left", "top", "right", "bottom" }
local opposite = {
    left = "right",
    right = "left",
    top = "bottom",
    bottom = "top",
}

---@param x number
---@param minimum number
---@param maximum number
---@return number
local function clamp(x, minimum, maximum)
    return math.max(minimum, math.min(maximum, x))
end

hl.layout.register("spiral", {
    ---@param ctx HLLayoutContext
    recalculate = function(ctx)
        local count = #ctx.targets
        if count == 0 then
            return
        end

        local area = ctx.area

        for i, target in ipairs(ctx.targets) do
            if i == count then
                target:place(area)
            else
                local side = sides[((i - 1 + state.offset) % #sides) + 1]
                target:place(ctx:split(area, side, state.ratio))
                area = ctx:split(area, opposite[side], 1.0 - state.ratio)
            end
        end
    end,

    ---@param _ctx HLLayoutContext
    ---@param msg string
    ---@return string|boolean|nil
    layout_msg = function(_ctx, msg)
        local command, argument = msg:match("^(%S+)%s*(.*)$")

        if command == "ratio" then
            state.ratio = clamp(tonumber(argument) or state.ratio, 0.1, 0.9)
        elseif command == "grow" then
            state.ratio = clamp(state.ratio + 0.05, 0.1, 0.9)
        elseif command == "shrink" then
            state.ratio = clamp(state.ratio - 0.05, 0.1, 0.9)
        elseif command == "rotate" then
            state.offset = (state.offset + 1) % #sides
        else
            return "spiral: expected ratio <0.1..0.9>, grow, shrink, or rotate"
        end

        return true
    end,
})
