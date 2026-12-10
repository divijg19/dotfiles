-- Headless checks:
--   nvim --headless -u NONE --cmd 'set rtp+=nvim' +'lua dofile("nvim/tests/headless.lua")' +qa!

local function expect(actual, wanted, label)
  assert(actual == wanted, string.format("%s: expected %s, got %s", label, vim.inspect(wanted), vim.inspect(actual)))
end

local function fixture(files)
  local root = vim.fn.tempname()
  vim.fn.mkdir(root .. "/src", "p")
  vim.fn.writefile({ "x" }, root .. "/src/x.lua")
  for path, content in pairs(files) do
    vim.fn.mkdir(vim.fs.dirname(root .. "/" .. path), "p")
    vim.fn.writefile(content, root .. "/" .. path)
  end
  return root
end

-- Adapters describe a command for every supported language.
local languages = require("config.languages")
expect(languages.c.run({ file = "/tmp/x.c" }).phases[1].argv[1], "gcc", "C run")
expect(languages.cpp.build({ file = "/tmp/x.cpp", root = "/tmp" }).phases[1].argv[1], "g++", "C++ build")
local build_root = fixture({})
local built = languages.c.build({ file = build_root .. "/src/sample.c", root = build_root })
expect(built.phases[1].argv[4], build_root .. "/src/sample", "C build binary")
expect(built.phases[2].argv[1], "sh", "C build notice")
local project_root = fixture({ ["Makefile"] = { "all:", "\ttrue" } })
expect(
  languages.c.build({ file = project_root .. "/src/x.c", root = project_root }).phases[1].argv[1],
  "make",
  "C project build"
)
expect(languages.rust.test({ file = "/tmp/x.rs", root = "/tmp" }).cwd, "/tmp", "Rust test cwd")
expect(languages.go.test({ file = "/tmp/x.go", root = "/tmp" }).phases[1].argv[3], "./...", "Go test")
expect(languages.fish.run({ file = "/tmp/x.fish" }).phases[1].argv[1], "fish", "Fish run")

-- Go runs the package when a module is present.
local module = fixture({ ["go.mod"] = { "module example.com/x" }, ["pkg/y.go"] = { "package main" } })
expect(
  languages.go.run({ file = module .. "/pkg/y.go", dir = module .. "/pkg" }).phases[1].argv[3],
  ".",
  "Go module run"
)

-- Custom keys never shadow the LSP under `c`.
require("config.keymaps")
for _, key in ipairs({ "<leader>ca", "<leader>cr", "<leader>co", "<leader>cR", "<leader>cA", "<leader>cl" }) do
  expect(vim.fn.maparg(key, "n"), "", "shadowed LSP key " .. key)
end

-- Unsupported filetypes do not write the buffer.
local target = vim.fn.tempname() .. ".txt"
vim.fn.writefile({ "original" }, target)
vim.cmd("edit " .. vim.fn.fnameescape(target))
vim.bo.filetype = "unsupported"
vim.api.nvim_buf_set_lines(0, -1, -1, false, { "changed" })
vim.fn.maparg("<leader>cx", "n", false, true).callback()
vim.wait(200)
expect(vim.bo.modified, true, "unsupported run wrote the buffer")
expect(table.concat(vim.fn.readfile(target), ","), "original", "unsupported run changed the file")
vim.cmd("enew!")

-- Project targets are ordered, and only a unique CMake binary is primary.
local project = require("config.project")
local root = fixture({
  ["main.lua"] = { "function love.draw() end" },
  ["Cargo.toml"] = { "[package]" },
  ["go.mod"] = { "module example.com/x" },
  ["Makefile"] = { "run:", "\techo hi" },
  ["CMakeLists.txt"] = { "project(x)" },
  ["build/app"] = { "#!/bin/sh" },
})
vim.uv.fs_chmod(root .. "/build/app", 493)
vim.cmd("edit " .. vim.fn.fnameescape(root .. "/src/x.lua"))
local targets = project.detect()
local labels = {}
for _, item in ipairs(targets) do
  labels[#labels + 1] = item.label
end
expect(table.concat(labels, ","), "Love2D,Cargo,Go,Make,CMake: app", "project detection")
expect(targets[#targets].primary, true, "unique CMake binary")
vim.fn.writefile({ "#!/bin/sh" }, root .. "/build/app2")
vim.uv.fs_chmod(root .. "/build/app2", 493)
expect(#project.detect(), 6, "second CMake binary")
vim.fn.mkdir(root .. "/build/CMakeFiles/hidden", "p")
vim.fn.writefile({ "#!/bin/sh" }, root .. "/build/CMakeFiles/hidden/helper")
vim.uv.fs_chmod(root .. "/build/CMakeFiles/hidden/helper", 493)
expect(#project.detect(), 6, "CMakeFiles executable leaked")
for _, item in ipairs(project.detect()) do
  if item.label:match("^CMake:") then
    expect(item.primary, false, "ambiguous CMake binary " .. item.label)
  end
end

-- A main.lua without Love markers is not a Love project.
local plain = fixture({ ["main.lua"] = { "return {}" } })
vim.cmd("edit " .. vim.fn.fnameescape(plain .. "/src/x.lua"))
for _, item in ipairs(project.detect()) do
  assert(item.label ~= "Love2D", "plain main.lua detected as Love2D")
end

-- The menu offers the follow-ups, and ambiguity defers to it.
project.last = { label = "last", cmd = "true", cwd = "/tmp" }
local choices
vim.ui.select = function(items)
  choices = items
end
project.menu()
expect(#choices, 3, "menu entries")
assert(choices[1].name:match("Run last"), choices[1].name)

project.last = nil
local ambiguous = fixture({
  ["CMakeLists.txt"] = { "project(x)" },
  ["build/a"] = { "#!/bin/sh" },
  ["build/b"] = { "#!/bin/sh" },
})
vim.uv.fs_chmod(ambiguous .. "/build/a", 493)
vim.uv.fs_chmod(ambiguous .. "/build/b", 493)
vim.cmd("edit " .. vim.fn.fnameescape(ambiguous .. "/src/x.lua"))
local opened = false
vim.ui.select = function()
  opened = true
end
project.smart()
expect(opened, true, "smart guessed among ambiguous targets")

-- Language roots follow their own markers, not the Git root.
local nested = fixture({
  ["outer/go.mod"] = { "module a" },
  ["inner/go.mod"] = { "module b" },
  ["inner/x.go"] = { "package main" },
  ["inner/Cargo.toml"] = { "[package]", 'name = "inner-bin"' },
  ["inner/src/y.rs"] = { "fn main() {}" },
})
expect(languages.go.test({ file = nested .. "/inner/x.go", root = nested }).cwd, nested .. "/inner", "Go module root")
expect(
  languages.rust.build({ file = nested .. "/inner/src/y.rs", root = nested }).cwd,
  nested .. "/inner",
  "Cargo root"
)

-- Terminal runs reuse one split and starting another confirms first.
local runner = require("util.runner")
-- Clean up jobs left behind by an aborted run.
vim.fn.system("pkill -f '[s]leep 987'")
runner.confirm = function()
  return true
end
local windows = #vim.api.nvim_list_wins()
runner.terminal({ phases = { { argv = { "sleep", "5" } } } }, { label = "term one", cwd = "/tmp" })
runner.terminal({ phases = { { argv = { "sleep", "5" } } } }, { label = "term two", cwd = "/tmp" })
expect(#vim.api.nvim_list_wins(), windows + 1, "terminal splits stacked")
runner.stop()

-- Keeping the running job aborts the new one.
runner.confirm = function()
  return false
end
runner.job({ { argv = { "sleep", "987" } } }, "long", "/tmp")
vim.wait(200)
local kept = vim.fn.tempname()
runner.job({ { argv = { "sh", "-c", "echo ran > " .. kept } } }, "kept", "/tmp")
vim.wait(400)
expect(vim.fn.filereadable(kept), 0, "second job ran after Keep")
assert(vim.trim(vim.fn.system("pgrep -f '[s]leep 987'")) ~= "", "running job vanished before stop")
runner.stop()
vim.wait(500)
expect(vim.trim(vim.fn.system("pgrep -f '[s]leep 987'")), "", "job survived stop")

-- Confirming replaces the running job.
runner.confirm = function()
  return true
end
runner.job({ { argv = { "sleep", "987" } } }, "first", "/tmp")
vim.wait(200)
local replaced = vim.fn.tempname()
runner.job({ { argv = { "sh", "-c", "echo ran > " .. replaced } } }, "second", "/tmp")
vim.wait(2000, function()
  return vim.fn.filereadable(replaced) == 1
end, 20)
expect(vim.fn.filereadable(replaced), 1, "second job did not run")
vim.wait(300)
expect(vim.trim(vim.fn.system("pgrep -f '[s]leep 987'")), "", "first job survived replacement")

-- Multi-phase jobs stop at the first failure and keep running from the last.
local log = vim.fn.tempname()
runner.job({
  { argv = { "sh", "-c", "echo one >> " .. log } },
  { argv = { "sh", "-c", "exit 3" } },
  { argv = { "sh", "-c", "echo three >> " .. log } },
}, "headless phases", "/tmp")
vim.wait(3000, function()
  return vim.fn.filereadable(log) == 1
end, 20)
vim.wait(300)
expect(table.concat(vim.fn.readfile(log), ","), "one", "phases did not stop")

-- Toggling the main terminal clears a hidden buffer instead of orphaning it.
local function terminals()
  return vim.tbl_filter(function(buf)
    return vim.bo[buf].buftype == "terminal"
  end, vim.api.nvim_list_bufs())
end
local known = {}
for _, buf in ipairs(terminals()) do
  known[buf] = true
end
local terminal_map = vim.fn.maparg("<C-/>", "n", false, true)
terminal_map.callback()
local hidden
vim.wait(1000, function()
  for _, buf in ipairs(terminals()) do
    if not known[buf] then
      hidden = buf
      return true
    end
  end
  return false
end, 50)
assert(hidden, "main terminal was not created")
for _, win in ipairs(vim.api.nvim_list_wins()) do
  if vim.api.nvim_win_get_buf(win) == hidden then
    vim.api.nvim_win_close(win, true)
  end
end
terminal_map.callback()
vim.wait(1000, function()
  return not vim.api.nvim_buf_is_valid(hidden)
end, 50)
expect(vim.api.nvim_buf_is_valid(hidden), false, "hidden terminal orphaned")
for _, win in ipairs(vim.api.nvim_list_wins()) do
  if vim.bo[vim.api.nvim_win_get_buf(win)].buftype == "terminal" then
    vim.api.nvim_win_close(win, true)
  end
end

print("nvim headless checks passed.")
