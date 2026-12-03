-- Run with nvim --headless -u NONE -i NONE -l tests/nvim-platform.lua.
local root = vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))
vim.opt.runtimepath:prepend(root .. "/nvim")
for _, file in ipairs(vim.fn.glob(root .. "/nvim/**/*.lua", false, true)) do
  assert(loadfile(file))
end

local function plugin(name)
  return dofile(root .. "/nvim/lua/plugins/" .. name .. ".lua")
end

local mac, sourcekit = 0, 0
local original_has = vim.fn.has
vim.fn.has = function(feature)
  if feature == "mac" then return mac end
  return original_has(feature)
end
vim.fn.executable = function(command)
  if command == "sourcekit-lsp" then return sourcekit end
  return 0 -- Keep optional host web tooling out of this platform-only test.
end

local config, enabled, xcode_loads
xcode_loads = 0
vim.lsp.config = function(name, value)
  assert(name == "sourcekit")
  config = value
end
vim.lsp.enable = function(name)
  enabled = name
end
package.preload["cmp_nvim_lsp"] = function()
  return { default_capabilities = function() return {} end }
end
package.preload["config.swift_docs"] = function() return {} end
package.preload["xcode.config"] = function()
  xcode_loads = xcode_loads + 1
  return { get = function() return { developer_dir = "/test/Xcode" } end }
end

assert(plugin("xcode")[1].cond == false)
assert(plugin("sfsymbols")[1].cond == false)
plugin("completion")[2].config()
assert(not config and not enabled)

sourcekit = 1
vim.env.DEVELOPER_DIR = "/test/inherited"
plugin("completion")[2].config()
assert(vim.deep_equal(config.cmd, { "sourcekit-lsp" }))
assert(config.cmd_env == nil and enabled == "sourcekit")
assert(xcode_loads == 0, "Linux must not load an Xcode module")

mac = 1
local xcode = plugin("xcode")[1]
local sfsymbols = plugin("sfsymbols")[1]
assert(xcode.cond and xcode[1] == "mrumpelnik/xcode-mcp.nvim" and not xcode.dir)
assert(sfsymbols.cond and sfsymbols[1] == "mrumpelnik/sfsymbols.nvim")
plugin("completion")[2].config()
assert(vim.deep_equal(config.cmd, { "xcrun", "sourcekit-lsp" }))
assert(config.cmd_env.DEVELOPER_DIR == "/test/Xcode" and enabled == "sourcekit")

print("Neovim platform spec tests passed.")
