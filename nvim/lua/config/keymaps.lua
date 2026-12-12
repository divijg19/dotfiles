-- Custom keymaps. The `c` namespace stays owned by the LSP: custom keys use
-- only free slots there. The full map is documented in nvim/KEYMAPS.md.

local keymap = vim.keymap.set
local runner = require("util.runner")
local languages = require("config.languages")

local function language_name(filetype)
  return languages.labels[filetype] or (filetype ~= "" and filetype or "buffer")
end

-- Adapters may ask for the Git root, the file's directory, or an absolute path.
local function resolve_cwd(want, c)
  if want == "root" then
    return c.root
  elseif want == nil or want == "file" then
    return c.dir
  end
  return want
end

local function act(kind)
  -- One dispatch for run/build/test/debug: resolve the adapter, then only
  -- write the buffer if there is something to execute.
  local c = runner.context()
  if c.file == "" then
    vim.notify("Save the buffer first", vim.log.levels.WARN)
    return
  end

  local language = languages[c.filetype]
  local action = language and language[kind] and language[kind](c)
  if not action then
    vim.notify("No " .. kind .. " configured for " .. language_name(c.filetype), vim.log.levels.WARN)
    return
  end

  if vim.bo.modified then
    vim.cmd("write")
  end

  local cwd = resolve_cwd(action.cwd, c)
  local label = language_name(c.filetype) .. " " .. kind
  if kind == "run" or kind == "debug" then
    runner.terminal(action, { cwd = cwd, label = label })
  else
    runner.job(action.phases, label, cwd)
  end
end

keymap("n", "<leader>cx", function()
  act("run")
end, { desc = "Run" })
keymap("n", "<leader>cb", function()
  act("build")
end, { desc = "Build" })
keymap("n", "<leader>ct", function()
  act("test")
end, { desc = "Test (Project)" })
keymap("n", "<leader>cD", function()
  act("debug")
end, { desc = "Debug (terminal)" })
keymap("n", "<leader>cX", runner.stop, { desc = "Stop" })
keymap("n", "<leader>cO", runner.recall, { desc = "Recall Output" })
keymap("n", "<leader>cL", function()
  if vim.bo.filetype == "go" then
    require("lint").try_lint({ "golangcilint" })
  else
    require("lint").try_lint()
  end
end, { desc = "Lint" })

-- Project-level run: detects the target, falls back to a menu (see project.lua).
keymap("n", "<leader>r", function()
  require("config.project").smart()
end, { desc = "Run Project" })

-- Main terminal: one reusable split rooted at the current file.
local main_buf
keymap({ "n", "t" }, "<C-/>", function()
  if main_buf and vim.api.nvim_buf_is_valid(main_buf) then
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_get_buf(win) == main_buf then
        vim.api.nvim_win_close(win, true)
        vim.api.nvim_buf_delete(main_buf, { force = true })
        main_buf = nil
        return
      end
    end
    -- Hidden terminal from a closed window: drop it and its job.
    vim.api.nvim_buf_delete(main_buf, { force = true })
    main_buf = nil
  end

  local cwd = vim.fn.expand("%:p:h")
  if cwd == "" then
    cwd = vim.fn.getcwd()
  end
  vim.cmd("botright 12split")
  vim.cmd("lcd " .. vim.fn.fnameescape(cwd))
  vim.cmd("terminal")
  main_buf = vim.api.nvim_get_current_buf()
  vim.cmd("startinsert")
end, { desc = "Main Terminal" })

-- External terminal in the current file's directory: Ghostty or Foot.
keymap("n", "<C-`>", function()
  local terminal = vim.fn.executable("ghostty") == 1 and "ghostty" or vim.fn.executable("foot") == 1 and "foot"
  if not terminal then
    vim.notify("ghostty or foot is required", vim.log.levels.WARN)
    return
  end
  local cwd = vim.fn.expand("%:p:h")
  if cwd == "" then
    cwd = vim.fn.getcwd()
  end
  vim.fn.jobstart({ terminal }, { cwd = cwd, detach = true })
end, { desc = "External Terminal (cwd)" })
