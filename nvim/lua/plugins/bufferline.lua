return {
  {
    "akinsho/bufferline.nvim",
    opts = {
      options = {
        -- Powerline slants match the tmux status bar; close actions stay on
        -- the mouse and <leader>b keymaps instead of per-buffer glyphs.
        separator_style = "slant",
        show_buffer_close_icons = false,
        show_close_icon = false,
        indicator = { style = "underline" },
      },
    },
  },
}
