-- Moonline theme for lualine: the tmux palette, with mode accents mirroring
-- the tmux workspace state colours.
local moon = {
  foundation = "#1e2030",
  recessed = "#191b29",
  elevated = "#2f334d",
  text = "#c8d3f5",
  muted = "#828bb8",
  focus = "#82aaff",
  context = "#86e1fc",
  activity = "#4fd6be",
  copy = "#c099ff",
  attention = "#ffc777",
  error = "#ff757f",
  success = "#c3e88d",
}

local function mode(accent)
  return {
    a = { fg = moon.foundation, bg = accent, gui = "bold" },
    b = { fg = accent, bg = moon.elevated },
    c = { fg = moon.text, bg = moon.foundation },
  }
end

local theme = {
  normal = mode(moon.focus),
  insert = mode(moon.success),
  visual = mode(moon.copy),
  replace = mode(moon.error),
  command = mode(moon.attention),
  terminal = mode(moon.context),
  inactive = {
    a = { fg = moon.muted, bg = moon.recessed, gui = "bold" },
    b = { fg = moon.muted, bg = moon.foundation },
    c = { fg = moon.muted, bg = moon.foundation },
  },
}

return {
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      opts.options = opts.options or {}
      opts.options.theme = theme
      opts.extensions = vim.list_extend(opts.extensions or {}, { "oil", "quickfix" })
    end,
  },
}
