-- generate.lua
-- Renders hyprpaper.conf from paper.lua.
-- Usage: lua hypr/generate.lua [--check]

local directory = arg[0]:match("^(.*[/])") or "./"
package.path = directory .. "?.lua;" .. package.path

local paper = require("paper")

local WALLPAPER_KEYS = { "timeout", "order", "recursive" }
local GLOBAL_KEYS = { "splash", "splash_offset", "splash_opacity", "ipc" }

local function render()
    local lines = { "# Generated from hypr/paper.lua. Regenerate with: lua hypr/generate.lua" }

    for _, wallpaper in ipairs(paper.wallpapers or {}) do
        lines[#lines + 1] = ""
        lines[#lines + 1] = "wallpaper {"

        if wallpaper.monitor ~= nil then
            lines[#lines + 1] = wallpaper.monitor == "" and "    monitor =" or ("    monitor = " .. wallpaper.monitor)
        end
        if wallpaper.path ~= nil then
            lines[#lines + 1] = "    path = " .. wallpaper.path
        end
        if wallpaper.fit_mode ~= nil then
            lines[#lines + 1] = "    fit_mode = " .. wallpaper.fit_mode
        end
        for _, key in ipairs(WALLPAPER_KEYS) do
            if wallpaper[key] ~= nil then
                lines[#lines + 1] = ("    %s = %s"):format(key, tostring(wallpaper[key]))
            end
        end

        lines[#lines + 1] = "}"
    end

    for _, key in ipairs(GLOBAL_KEYS) do
        if paper[key] ~= nil then
            lines[#lines + 1] = ""
            lines[#lines + 1] = ("%s = %s"):format(key, tostring(paper[key]))
        end
    end

    return table.concat(lines, "\n") .. "\n"
end

local path = directory .. "hyprpaper.conf"
local config = render()

if arg[1] == "--check" and #arg == 1 then
    local file = io.open(path, "rb")
    if file then
        local current = assert(file:read("*a"))
        assert(file:close())
        if current == config then
            os.exit(0)
        end
    end
    io.stderr:write(path .. " is out of date; run lua hypr/generate.lua\n")
    os.exit(1)
elseif #arg ~= 0 then
    io.stderr:write("Usage: lua hypr/generate.lua [--check]\n")
    os.exit(1)
end

local file = assert(io.open(path, "wb"))
assert(file:write(config))
assert(file:close())
