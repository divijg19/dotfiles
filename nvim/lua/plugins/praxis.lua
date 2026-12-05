local dir = vim.fn.expand("~/Desktop/divijg19/Praxis/nvim")

return {
  {
    dir = dir,
    enabled = vim.fn.isdirectory(dir) == 1,
    name = "praxis",
    cmd = "Praxis",
  },
}
