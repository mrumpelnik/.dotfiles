return {
  {
    "nvim-mini/mini.icons",
    version = "*",
    lazy = false,
    priority = 1100,
    opts = {},
    config = function(_, opts)
      require("mini.icons").setup(opts)
    end,
  },
}
