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
        json = { "jq" },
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
