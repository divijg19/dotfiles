-- Project-level runners for <leader>r: detect the best target, else offer a
-- menu (run last, select, custom). File-level runs stay under <leader>c.

local M = {}

M.last = nil

-- Prefer the Snacks picker (matches the rest of the UI); fall back to the
-- built-in select when it is not loaded.
local function select(items, opts, on_choice)
  local ok, snacks = pcall(require, "snacks")
  if ok and snacks.picker and snacks.picker.select then
    return snacks.picker.select(items, opts, on_choice)
  end
  return vim.ui.select(items, opts, on_choice)
end

local function has(root, name)
  return root ~= nil and vim.fn.filereadable(root .. "/" .. name) == 1
end

local function root_for(name)
  local cwd = vim.fn.getcwd(0)
  return vim.fs.root(0, name) or (has(cwd, name) and cwd or nil)
end

local function love_project(root)
  if not root then
    return false
  end
  if has(root, "conf.lua") then
    return true
  end
  local ok, lines = pcall(vim.fn.readfile, root .. "/main.lua")
  if not ok then
    return false
  end
  for _, line in ipairs(lines) do
    if line:find("love%.", 1) or line:find("love:", 1) then
      return true
    end
  end
  return false
end

local function make_run(root)
  local ok, lines = pcall(vim.fn.readfile, root .. "/Makefile")
  if not ok then
    return false
  end
  for _, line in ipairs(lines) do
    if line:match("^run%s*:") then
      return true
    end
  end
  return false
end

local function cmake_binaries(root)
  local build = root .. "/build"
  if vim.fn.isdirectory(build) ~= 1 then
    return {}
  end

  -- Walk the tree while pruning CMake's internals instead of filtering later.
  local paths = {}
  local function collect(dir)
    if vim.fn.isdirectory(dir) ~= 1 then
      return
    end
    for name, kind in vim.fs.dir(dir) do
      local path = dir .. "/" .. name
      if kind == "directory" then
        if name ~= "CMakeFiles" and name ~= ".git" then
          collect(path)
        end
      elseif kind == "file" and vim.fn.executable(path) == 1 then
        paths[#paths + 1] = path
      end
    end
  end
  collect(build)

  local binaries = {}
  for _, path in ipairs(paths) do
    if not path:match("%.cmake$") and not path:match("%.so$") then
      binaries[#binaries + 1] = path
    end
  end
  table.sort(binaries, function(a, b)
    return vim.fn.getftime(a) > vim.fn.getftime(b)
  end)
  return binaries
end

--- Targets for the current buffer, best first.
--- Detection order is priority order: the first target is what <leader>r runs.
function M.detect()
  local targets = {}

  local love = root_for("main.lua")
  if love_project(love) then
    targets[#targets + 1] = { label = "Love2D", cmd = "love .", cwd = love }
  end

  local cargo = root_for("Cargo.toml")
  if cargo then
    targets[#targets + 1] = { label = "Cargo", cmd = "cargo run", cwd = cargo }
  end

  local go = root_for("go.mod")
  if go then
    targets[#targets + 1] = { label = "Go", cmd = "go run .", cwd = go }
  end

  local make = root_for("Makefile")
  if make and make_run(make) then
    targets[#targets + 1] = { label = "Make", cmd = "make run", cwd = make }
  end

  local cmake = root_for("CMakeLists.txt")
  if cmake then
    local binaries = cmake_binaries(cmake)
    for _, binary in ipairs(binaries) do
      targets[#targets + 1] = {
        label = "CMake: " .. vim.fs.basename(binary),
        cmd = "cmake --build " .. vim.fn.shellescape(cmake .. "/build") .. " && " .. vim.fn.shellescape(binary),
        cwd = cmake,
        -- With several executables, don't guess: leave the choice to the picker.
        primary = #binaries == 1,
      }
    end
  end

  return targets
end

function M.run(target)
  M.last = target
  require("snacks").terminal.toggle(target.cmd, { cwd = target.cwd, win = { position = "bottom" } })
end

function M.pick()
  local targets = M.detect()
  if #targets == 0 then
    vim.notify("No project targets found", vim.log.levels.WARN)
    return
  end
  select(targets, {
    prompt = "Run target:",
    format_item = function(target)
      return target.label
    end,
  }, function(target)
    if target then
      M.run(target)
    end
  end)
end

function M.custom()
  local cwd = vim.fs.root(0, { ".git" }) or vim.fn.getcwd(0)
  vim.ui.input({ prompt = "Command: " }, function(input)
    if input and input ~= "" then
      M.run({ label = input, cmd = input, cwd = cwd })
    end
  end)
end

function M.menu()
  local choices = {}
  if M.last then
    choices[#choices + 1] = {
      name = "Run last (" .. M.last.label .. ")",
      action = function()
        M.run(M.last)
      end,
    }
  end
  choices[#choices + 1] = { name = "Select target", action = M.pick }
  choices[#choices + 1] = { name = "Custom command", action = M.custom }

  select(choices, {
    prompt = "Run:",
    format_item = function(choice)
      return choice.name
    end,
  }, function(choice)
    if choice then
      choice.action()
    end
  end)
end

--- Run the best target, or fall back to the menu.
function M.smart()
  local targets = M.detect()
  for _, target in ipairs(targets) do
    if target.primary ~= false then
      M.run(target)
      return
    end
  end
  M.menu()
end

return M
