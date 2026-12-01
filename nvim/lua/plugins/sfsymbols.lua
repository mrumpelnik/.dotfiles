return {
  {
    "mrumpelnik/sfsymbols.nvim",
    cond = vim.fn.has("mac") == 1,
    dependencies = { "folke/snacks.nvim" },
    cmd = "SFSymbols",
    keys = {
      { "<leader>fi", function() require("sfsymbols").open() end, desc = "Find SF Symbols" },
    },
    opts = {},
  },
}
