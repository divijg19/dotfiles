return {
  {
    "akinsho/bufferline.nvim",
    opts = function(_, opts)
      opts.options = opts.options or {}
      -- Quiet bar: no close glyphs (mouse or <leader>b closes), an underline
      -- for the active buffer, and the minimal preset so text carries the bar.
      opts.options.show_buffer_close_icons = false
      opts.options.show_close_icon = false
      opts.options.indicator = { style = "underline" }
      opts.options.style_preset = require("bufferline").style_preset.minimal
    end,
  },
}
