-- Exercise every glyph profile of the status module.

local prefix = arg[0]:match("^(.-)%.github/checks/") or ""
local root = prefix == "" and "." or prefix:gsub("/$", "")
package.path = root .. "/tmux/?.lua;" .. package.path

local status = require("status")

local function set(...)
  return table.concat({ ... }, " ")
end

local rendered = {}
for _, profile in ipairs({ "nerd", "unicode", "ascii" }) do
  local output = status(set, profile)
  assert(output:find("window%-status%-format", 1), profile .. ": missing window format")
  assert(output:find("status%-left", 1), profile .. ": missing status-left")
  assert(output:find("status%-right", 1), profile .. ": missing status-right")
  rendered[profile] = output
end

assert(rendered.nerd:find("\u{F09DE}", 1, true), "nerd profile lost the medium circle")
assert(not rendered.unicode:find("\u{F09DE}", 1, true), "unicode profile must not use the nerd glyph")
assert(not rendered.ascii:find("[\128-\255]"), "ascii profile contains non-ASCII bytes")

print("tmux glyph profile checks passed.")
