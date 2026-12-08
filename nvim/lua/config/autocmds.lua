-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here with `vim.api.nvim_create_autocmd`
-- Or remove existing autocmds by their group name (prefixed with `lazyvim_`
-- for the defaults), e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- Keep splits balanced when the terminal is resized.
vim.api.nvim_create_autocmd("VimResized", {
  group = vim.api.nvim_create_augroup("dotfiles_resize", { clear = true }),
  command = "tabdo wincmd =",
  desc = "Equalize splits after a terminal resize",
})
