return {
  -- Shared theme identity and adapter palette: ../themes/theme.conf
  {
    "zenbones-theme/zenbones.nvim",
    dependencies = { "rktjmp/lush.nvim" },
    lazy = false,
    priority = 1000,
    config = function()
      vim.cmd.colorscheme("zenwritten")
    end,
  },
}
