local directory = arg[0]:match("^(.*[/])") or "./"
package.path = directory .. "?.lua;" .. package.path

local function quote(value)
  -- Quote one tmux argument: control characters become octal escapes, and
  -- backslash, quote, dollar and a leading tilde are escaped.
  local escaped = value:gsub('[%c\\"$]', function(char)
    assert(char ~= "\0", "tmux arguments cannot contain NUL")
    if char:match("%c") then
      return ("\\%03o"):format(char:byte())
    end
    return "\\" .. char
  end)
  return '"' .. escaped:gsub("^~", "\\~") .. '"'
end

local function set(flags, option, value)
  return table.concat({ "set", flags, option, quote(value) }, " ")
end

local path = directory .. "tmux.conf"
local config = require("init")(set, quote)

if arg[1] == "--help" or arg[1] == "-h" then
  io.write("Usage: lua tmux/generate.lua [--check]\n\n"
    .. "Write tmux.conf from the Lua sources; --check verifies it is up to date.\n")
  os.exit(0)
elseif arg[1] == "--check" and #arg == 1 then
  local file = io.open(path, "rb")
  if file then
    local current = assert(file:read("*a"))
    assert(file:close())
    if current == config then
      os.exit(0)
    end
  end
  io.stderr:write(path .. " is out of date; run lua tmux/generate.lua\n")
  os.exit(1)
elseif #arg ~= 0 then
  io.stderr:write("Usage: lua tmux/generate.lua [--check]\n")
  os.exit(1)
end

local file = assert(io.open(path, "wb"))
assert(file:write(config))
assert(file:close())
