-- Language adapters for the <leader>c run/build/test/debug keys.
-- Each action returns command phases plus `cwd`: "root" (Git root), "file"
-- (the buffer's directory), or an absolute path from a module marker.

local M = {}

M.labels = {
  c = "C",
  cpp = "C++",
  go = "Go",
  lua = "Lua",
  rust = "Rust",
  sh = "Shell",
  bash = "Bash",
  fish = "Fish",
  objc = "Objective-C",
  objcpp = "Objective-C++",
}

local function exists(path)
  return vim.fn.filereadable(path) == 1
end

local function cargo_name(root)
  local ok, lines = pcall(vim.fn.readfile, root .. "/Cargo.toml")
  if not ok then
    return nil
  end
  for _, line in ipairs(lines) do
    local name = line:match('^name%s*=%s*"([^"]+)"')
    if name then
      return name
    end
  end
end

-- Rust roots follow the nearest Cargo.toml; binaries come from cargo metadata
-- so workspace members and non-crate-named targets resolve correctly.
local function marker_root(c, markers)
  return vim.fs.root(c.file, markers) or c.root
end

local function cargo_root(c)
  return marker_root(c, "Cargo.toml")
end

-- Resolve the actual binary target for this file (works for workspaces).
local function cargo_binary(root, file)
  local result = vim
    .system({ "cargo", "metadata", "--no-deps", "--format-version", "1" }, { cwd = root, text = true })
    :wait()
  if result.code ~= 0 then
    return nil
  end
  local ok, metadata = pcall(vim.json.decode, result.stdout)
  if not ok then
    return nil
  end
  local dir = vim.fs.dirname(file)
  for _, package in ipairs(metadata.packages or {}) do
    local manifest = vim.fs.dirname(package.manifest_path)
    if dir == manifest or dir:sub(1, #manifest + 1) == manifest .. "/" then
      for _, target in ipairs(package.targets or {}) do
        if vim.tbl_contains(target.kind, "bin") then
          return vim.fs.joinpath(metadata.target_directory, "debug", target.name)
        end
      end
    end
  end
end

-- Prefer a project build over compiling a single file.
local function project_build(root)
  if exists(root .. "/Makefile") then
    return { phases = { { argv = { "make", "-C", root } } }, cwd = "root" }
  end
  if exists(root .. "/CMakeLists.txt") and vim.fn.isdirectory(root .. "/build") == 1 then
    return { phases = { { argv = { "cmake", "--build", root .. "/build" } } }, cwd = "root" }
  end
end

local function compiled(compiler)
  -- C and C++ share project detection; only the compiler differs.
  return {
    run = function(c)
      local binary = vim.fn.tempname()
      return {
        phases = {
          { argv = { compiler, c.file, "-o", binary } },
          { argv = { binary } },
          { argv = { "rm", "-f", binary } },
        },
        cwd = "file",
      }
    end,
    build = function(c)
      local project = project_build(marker_root(c, { "Makefile", "CMakeLists.txt" }))
      if project then
        return project
      end
      -- Single-file builds produce a usable artifact next to the source and
      -- print its path, instead of discarding a temporary binary.
      local binary = c.file:match("^(.+)%.[^.]*$") or (c.file .. ".out")
      return {
        phases = {
          { argv = { compiler, c.file, "-o", binary } },
          { argv = { "sh", "-c", [[printf 'Binary: %s\n' "$1"]], "binary", binary } },
        },
        cwd = "file",
      }
    end,
    debug = function(c)
      local binary = vim.fn.tempname()
      local debugger = vim.fn.executable("gdb") == 1 and { "gdb", "-q", binary } or { "lldb", binary }
      return {
        phases = {
          { argv = { compiler, "-g", c.file, "-o", binary } },
          { argv = debugger },
          { argv = { "rm", "-f", binary } },
        },
        cwd = "file",
      }
    end,
  }
end

M.c = compiled("gcc")
M.cpp = compiled("g++")
if vim.fn.executable("clang") == 1 then
  M.objc = compiled("clang")
end
if vim.fn.executable("clang++") == 1 then
  M.objcpp = compiled("clang++")
end

M.go = {
  run = function(c)
    local in_module = vim.fs.root(c.dir, "go.mod") ~= nil
    return { phases = { { argv = { "go", "run", in_module and "." or c.file } } }, cwd = "file" }
  end,
  build = function(c)
    return { phases = { { argv = { "go", "build" } } }, cwd = marker_root(c, "go.mod") }
  end,
  test = function(c)
    return { phases = { { argv = { "go", "test", "./..." } } }, cwd = marker_root(c, "go.mod") }
  end,
  debug = function(c)
    if vim.fn.executable("dlv") == 0 then
      return nil
    end
    return { phases = { { argv = { "dlv", "debug" } } }, cwd = marker_root(c, "go.mod") }
  end,
}

M.rust = {
  run = function(c)
    return { phases = { { argv = { "cargo", "run" } } }, cwd = cargo_root(c) }
  end,
  build = function(c)
    return { phases = { { argv = { "cargo", "build" } } }, cwd = cargo_root(c) }
  end,
  test = function(c)
    return { phases = { { argv = { "cargo", "test" } } }, cwd = cargo_root(c) }
  end,
  debug = function(c)
    local root = cargo_root(c)
    local binary = cargo_binary(root, c.file)
    if not binary then
      local name = cargo_name(root)
      binary = name and (root .. "/target/debug/" .. name) or nil
    end
    if not binary then
      return nil
    end
    local debugger
    if vim.fn.executable("rust-gdb") == 1 then
      debugger = { "rust-gdb", "-q", binary }
    elseif vim.fn.executable("gdb") == 1 then
      debugger = { "gdb", "-q", binary }
    else
      debugger = { "lldb", binary }
    end
    return {
      phases = { { argv = { "cargo", "build" } }, { argv = debugger } },
      cwd = root,
    }
  end,
}

M.lua = {
  run = function(c)
    return { phases = { { argv = { "lua", c.file } } }, cwd = "file" }
  end,
}

local function script(shell)
  return {
    run = function(c)
      return { phases = { { argv = { shell, c.file } } }, cwd = "file" }
    end,
  }
end

M.sh = script("sh")
M.bash = script("bash")
M.fish = script("fish")

return M
