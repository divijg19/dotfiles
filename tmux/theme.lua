-- Tokyo Night Moon: https://github.com/folke/tokyonight.nvim/blob/main/lua/tokyonight/colors/moon.lua
return {
  canvas = "#222436",         -- bg
  foundation = "#1e2030",     -- bg_dark
  recessed = "#191b29",       -- bg_dark1
  elevated = "#2f334d",       -- bg_highlight
  border = "#3b4261",         -- fg_gutter
  secondary_border = "#545c7e", -- dark3
  selection = "#394b70",      -- blue7
  text = "#c8d3f5",           -- fg
  muted = "#828bb8",          -- fg_dark
  focus = "#82aaff",          -- blue
  context = "#86e1fc",        -- cyan
  activity = "#4fd6be",       -- teal
  copy = "#c099ff",           -- magenta
  attention = "#ffc777",      -- yellow
  error = "#ff757f",          -- red
  success = "#c3e88d",        -- green

  style = function(fg, bg, emphasis)
    return "fg=" .. fg .. ",bg=" .. bg .. ",none" .. (emphasis and "," .. emphasis or "")
  end,
}
