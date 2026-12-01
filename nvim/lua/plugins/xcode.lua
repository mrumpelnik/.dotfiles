return {
  {
    "mrumpelnik/xcode-mcp.nvim",
    -- Keep the macOS plugins and their dependencies in the shared lockfile.
    cond = vim.fn.has("mac") == 1,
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
