return {
  {
    "mfussenegger/nvim-dap",
    lazy = false,
    dependencies = {
      "folke/snacks.nvim",
      { "nvim-neotest/nvim-nio", lazy = false },
      { "rcarriga/nvim-dap-ui", lazy = false },
    },
    config = function()
      require("config.debug").setup()
    end,
  },
}
