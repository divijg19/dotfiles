return {
  {
    "LelouchHe/xmake-luals-addon",
    lazy = true,
  },
  {
    "folke/lazydev.nvim",
    opts = {
      library = {
        {
          path = "xmake-luals-addon/library",
          files = { "xmake.lua" },
        },
      },
    },
  },
}
