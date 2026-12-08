-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- Rounded borders for every floating window (Neovim 0.11+).
vim.opt.winborder = "rounded"

-- A little more breathing room than LazyVim's default of 4.
vim.opt.scrolloff = 8

-- Side-by-side diffs read better with intra-line highlights.
vim.opt.diffopt:append("linematch:60")
