-- Local plugin: enabled only when the checkout exists; PRAXIS_DIR overrides it.
local dir = vim.env.PRAXIS_DIR or vim.fn.expand("~/Desktop/divijg19/Praxis/nvim")

return {
  {
    dir = dir,
    enabled = vim.fn.isdirectory(dir) == 1,
    name = "praxis",
    cmd = "Praxis",
  },
}
