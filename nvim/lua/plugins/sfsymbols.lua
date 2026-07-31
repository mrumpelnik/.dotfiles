return {
  {
    "mrumpelnik/sfsymbols.nvim",
    dependencies = { "folke/snacks.nvim" },
    cmd = "SFSymbols",
    keys = {
      { "<leader>fi", function() require("sfsymbols").open() end, desc = "Find SF Symbols" },
    },
    opts = {},
  },
}
