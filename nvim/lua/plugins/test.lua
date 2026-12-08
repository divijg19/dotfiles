return {
  {
    "nvim-neotest/neotest",
    opts = {
      adapters = {
        -- No nvim-dap-go until dap.core is enabled.
        ["neotest-golang"] = { dap_go_enabled = false },
      },
    },
  },
}
