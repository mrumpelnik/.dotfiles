-- Run with nvim --headless -u NONE -i NONE -l tests/nvim-formatting.lua.
local root = vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))
local opts = dofile(root .. "/nvim/lua/plugins/formatting.lua")[1].opts

for _, ft in ipairs({ "javascript", "javascriptreact", "typescript", "typescriptreact", "jsonc", "css" }) do
  assert(vim.deep_equal(opts.formatters_by_ft[ft], { "biome" }), ft)
end
assert(vim.deep_equal(opts.formatters_by_ft.json, { "biome", "jq", stop_after_first = true }))
assert(opts.formatters.biome.require_cwd, "Biome must require a project configuration")
assert(vim.deep_equal(opts.formatters_by_ft.swift, { "swift" }))
assert(vim.deep_equal(opts.formatters_by_ft.cpp, { "clang-format" }))
assert(opts.format_on_save.lsp_format == "never")
print("Neovim formatting spec tests passed.")
