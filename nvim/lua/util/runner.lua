-- Execution helpers for the language keys documented in nvim/KEYMAPS.md.

local M = {}

local last_output = { lines = nil, cwd = nil }
local output_win
local term_win
-- One runner at a time; starting another confirms before replacing it.
local active -- { label, stop }

function M.context()
  return {
    file = vim.fn.expand("%:p"),
    filetype = vim.bo.filetype,
    dir = vim.fn.expand("%:p:h"),
    root = vim.fs.root(0, { ".git" }) or vim.fn.getcwd(),
    pid = vim.uv.os_getpid(),
  }
end

local function notify(text, level)
  vim.notify(text, level or vim.log.levels.INFO)
end

--- Ask before discarding a running job; the headless tests replace this.
function M.confirm(message)
  return vim.fn.confirm(message, "&Stop\n&Keep", 2) == 1
end

local function stop_active()
  if not active then
    return nil
  end
  local job = active
  active = nil
  pcall(job.stop)
  return job.label
end

--- Keep one runner at a time, confirming before killing the current one.
local function claim(label)
  if not active then
    return true
  end
  local running = active.label
  if not M.confirm("Stop running " .. running .. "?") then
    notify("Kept " .. running, vim.log.levels.WARN)
    return false
  end
  stop_active()
  notify("■ Stopped " .. running)
  return true
end

--- Stop the running job or terminal.
function M.stop()
  local label = stop_active()
  if label then
    notify("■ Stopped " .. label)
  else
    notify("Nothing running", vim.log.levels.WARN)
  end
end

local function close_output()
  if output_win and vim.api.nvim_win_is_valid(output_win) then
    -- Closing the last window is an error; leave it to buffer cleanup.
    if #vim.api.nvim_list_wins() > 1 then
      vim.api.nvim_win_close(output_win, true)
    end
  end
  output_win = nil
end

local function close_terminal()
  if term_win and vim.api.nvim_win_is_valid(term_win) and #vim.api.nvim_list_wins() > 1 then
    vim.api.nvim_win_close(term_win, true)
  end
  term_win = nil
end

local function open_output(lines, cwd)
  -- One reused split: a new output closes the previous one instead of stacking.
  close_output()

  local ok = pcall(vim.cmd, "botright 12split")
  if not ok then
    notify("Not enough room for the output split", vim.log.levels.WARN)
    return
  end
  output_win = vim.api.nvim_get_current_win()

  cwd = (cwd ~= nil and cwd ~= "") and cwd or vim.fn.getcwd()
  pcall(vim.cmd, "lcd " .. vim.fn.fnameescape(cwd))

  -- Own the buffer: a reused split may still show a non-modifiable one.
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_win_set_buf(output_win, buf)
  local content = vim.deepcopy(lines or {})
  if #content == 0 then
    content = { "[No output]" }
  end
  content[#content + 1] = ""
  content[#content + 1] = "↵ q / Esc / Enter to close"

  vim.api.nvim_buf_set_lines(buf, 0, -1, false, content)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].modifiable = false

  local function close()
    close_output()
    if vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_delete(buf, { force = true })
    end
  end

  for _, key in ipairs({ "<Esc>", "q", "<CR>", "<Space>" }) do
    vim.keymap.set("n", key, close, { buf = buf, nowait = true })
  end
  vim.cmd("normal! gg")
end

--- Run argv phases asynchronously, stopping at the first failure.
---@param phases { argv: string[] }[]
function M.job(phases, label, cwd)
  cwd = (cwd ~= nil and cwd ~= "") and cwd or vim.fn.getcwd()
  if not claim(label) then
    return
  end
  notify("▸ " .. label)

  local output = {}
  local phase_idx = 1
  local obj
  local stopped = false
  local self = { label = label }
  self.stop = function()
    stopped = true
    if obj then
      pcall(function()
        obj:kill("sigterm")
      end)
    end
  end
  active = self

  local function add(text)
    if text and text ~= "" then
      for line in text:gmatch("[^\n]+") do
        output[#output + 1] = line
      end
    end
  end

  local function release()
    if active == self then
      active = nil
    end
  end

  local function finish(code)
    release()
    if stopped then
      return
    end
    last_output = { lines = output, cwd = cwd }
    if code == 0 then
      notify("✓ " .. label .. " succeeded")
      if #output > 0 then
        open_output(output, cwd)
      end
    else
      notify("✗ " .. label .. " failed (" .. code .. ")", vim.log.levels.ERROR)
      open_output(output, cwd)
    end
  end

  local function next_phase()
    if stopped then
      return
    end
    local phase = phases[phase_idx]
    if not phase then
      finish(0)
      return
    end
    phase_idx = phase_idx + 1

    local command = phase.argv[1]
    if vim.fn.executable(command) == 0 then
      add("Missing executable: " .. command)
      finish(127)
      return
    end

    obj = vim.system(phase.argv, { cwd = cwd, text = true }, function(result)
      vim.schedule(function()
        add(result.stdout)
        add(result.stderr)
        if result.code == 0 then
          next_phase()
        else
          finish(result.code)
        end
      end)
    end)
  end

  next_phase()
end

--- Run interactive phases in a terminal split, stopping at the first failure.
function M.terminal(action, opts)
  opts = opts or {}
  local cwd = (opts.cwd ~= nil and opts.cwd ~= "") and opts.cwd or vim.fn.getcwd()
  local label = opts.label or "command"

  if not action.phases or #action.phases == 0 then
    notify("Nothing to run for " .. label, vim.log.levels.WARN)
    return
  end
  if not claim(label) then
    return
  end
  close_terminal()

  vim.cmd("botright 12split")
  term_win = vim.api.nvim_get_current_win()
  local term_buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_win_set_buf(term_win, term_buf)
  local phases = action.phases
  local phase_idx = 1
  local job
  local stopped = false
  local self = { label = label }
  self.stop = function()
    stopped = true
    if job then
      pcall(vim.fn.jobstop, job)
    end
  end
  active = self

  local function release()
    if active == self then
      active = nil
    end
  end

  -- Bind close keys only after the job exits so running programs keep q/Esc.
  local function bind_close()
    if vim.api.nvim_buf_is_valid(term_buf) then
      vim.keymap.set("n", "q", "<cmd>close<cr>", { buf = term_buf, desc = "Close runner terminal" })
    end
  end

  local function next_phase()
    if stopped then
      return
    end
    if phase_idx > #phases then
      release()
      notify("✓ " .. label .. " finished")
      bind_close()
      return
    end

    local phase = phases[phase_idx]
    phase_idx = phase_idx + 1

    local command = phase.argv[1]
    if vim.fn.executable(command) == 0 then
      release()
      notify("✗ " .. label .. ": missing executable " .. command, vim.log.levels.ERROR)
      bind_close()
      return
    end

    job = vim.fn.jobstart(phase.argv, {
      term = true,
      cwd = cwd,
      on_exit = function(_, code)
        vim.schedule(function()
          if stopped then
            return
          end
          if code == 0 then
            if vim.api.nvim_buf_is_valid(term_buf) then
              vim.bo[term_buf].modified = false
            end
            next_phase()
          else
            release()
            notify("✗ " .. label .. " failed (" .. tostring(code) .. ")", vim.log.levels.ERROR)
            bind_close()
          end
        end)
      end,
    })
  end

  next_phase()
  vim.cmd("startinsert")
end

--- Reopen the last job output.
function M.recall()
  if not last_output.lines then
    notify("No previous output", vim.log.levels.WARN)
    return
  end
  open_output(last_output.lines, last_output.cwd or vim.fn.getcwd())
end

return M
