return {
  {
    "mrumpelnik/xcode-mcp.nvim",
    lazy = false,
    dependencies = {
      { "mfussenegger/nvim-dap", lazy = false },
      { "nvim-neotest/nvim-nio", lazy = false },
      { "rcarriga/nvim-dap-ui", lazy = false },
    },
    config = function()
      require("config.xcode").setup()
    end,
  },
}
