return {
  {
    "mrumpelnik/xcode-mcp.nvim",
    -- Keep the macOS plugins and their dependencies in the shared lockfile.
    cond = vim.fn.has("mac") == 1,
    lazy = false,
    dependencies = { "mfussenegger/nvim-dap" },
    config = function()
      require("config.xcode").setup()
    end,
  },
}
