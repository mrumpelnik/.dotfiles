return {
  {
    "stevearc/conform.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      formatters_by_ft = {
        swift = { "swift" },
        c = { "clang-format" },
        cpp = { "clang-format" },
        objc = { "clang-format" },
        objcpp = { "clang-format" },
        javascript = { "biome" },
        javascriptreact = { "biome" },
        typescript = { "biome" },
        typescriptreact = { "biome" },
        json = { "biome", "jq", stop_after_first = true },
        jsonc = { "biome" },
        css = { "biome" },
      },
      formatters = {
        biome = { require_cwd = true },
      },
      format_on_save = {
        timeout_ms = 1000,
        lsp_format = "never",
      },
    },
    keys = {
      {
        "<leader>mf",
        function()
          require("conform").format({ async = true, lsp_format = "never" })
        end,
        mode = { "n", "v" },
        desc = "Format current buffer",
      },
    },
  },
}
