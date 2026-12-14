-- Run with nvim --headless -u NONE -i NONE -l tests/nvim-typescript.lua.
local root = vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))
vim.opt.runtimepath:prepend(root .. "/nvim")
local ts = require("config.typescript")
local home = vim.fn.tempname()
local original_home = vim.env.HOME
local sdk = home .. "/.local/lib/node_modules/typescript"
local server = home .. "/.local/bin/typescript-language-server"
local original_executable = vim.fn.executable
local original_get_clients, original_get_client = vim.lsp.get_clients, vim.lsp.get_client_by_id
local original_notify = vim.notify
local original_log_handler = vim.lsp.handlers["window/logMessage"]
local original_code_action = vim.lsp.buf.code_action
local buffer = vim.api.nvim_create_buf(false, true)
vim.env.HOME = home
vim.fn.executable = function(path) return path == server and 1 or 0 end

local ok, failure = pcall(function()
  local config = ts.config()
  assert(config.init_options == nil, "No fallback without installed web tooling")
  assert(vim.deep_equal(config.cmd, { server, "--stdio" }))

  local action_options
  vim.lsp.buf.code_action = function(options) action_options = options end
  config.on_attach({}, buffer)
  assert(action_options == nil, "Attaching must not organize imports automatically")
  local mapping
  local leader = vim.g.mapleader or "\\"
  for _, candidate in ipairs(vim.api.nvim_buf_get_keymap(buffer, "n")) do
    if candidate.lhs == leader .. "ci" then mapping = candidate end
  end
  assert(mapping, "TypeScript import organization mapping must be buffer-local")
  assert(mapping.silent == 1 and mapping.noremap == 1)
  mapping.callback()
  assert(vim.deep_equal(action_options, {
    context = { only = { "source.organizeImports.ts" }, diagnostics = {} },
    apply = true,
  }), "Shortcut must apply the TypeScript organize-imports action")
  vim.fn.mkdir(sdk .. "/lib", "p")
  vim.fn.writefile({}, sdk .. "/lib/tsserver.js")
  for _, version in ipairs({ "5.9.3", "6.0.3" }) do
    vim.fn.writefile({ vim.json.encode({ version = version }) }, sdk .. "/package.json")
    config = ts.config()
    if version:sub(1, 1) == "5" then
      assert(config.init_options.tsserver.fallbackPath == sdk .. "/lib/tsserver.js")
      assert(config.init_options.tsserver.path == nil, "Must never override workspace SDK")
    else
      assert(config.init_options == nil, "Do not configure an unmanaged TypeScript 6 fallback")
    end
  end
  vim.fn.writefile({ "null" }, sdk .. "/package.json")
  assert(ts.config().init_options == nil, "Invalid manifest must be safe")

  local clients = {
    { id = 11, name = "ts_ls", root_dir = "/workspace/five" },
    { id = 22, name = "ts_ls", root_dir = "/workspace/six" },
  }
  local attached = {}
  vim.lsp.get_clients = function(filter)
    assert(filter.name == "ts_ls" and filter.bufnr == 0)
    return attached
  end
  vim.lsp.get_client_by_id = function(id)
    for _, client in ipairs(clients) do
      if client.id == id then return client end
    end
  end
  local message
  vim.notify = function(text) message = text end
  ts.setup()
  vim.cmd.TSVersion()
  assert(message:find("No active ts_ls", 1, true))
  attached = { clients[1] }
  vim.cmd.TSVersion()
  assert(message:find("waiting for $/typescriptVersion", 1, true))
  local handler = config.handlers["$/typescriptVersion"]
  handler(nil, { version = "5.9.3", source = "user-setting" }, { client_id = 11 })
  handler(nil, { version = "6.0.3", source = "workspace" }, { client_id = 22 })
  -- SDK path is optional: standard log capture must not replace version data.
  vim.lsp.handlers["window/logMessage"] = function() end
  config.handlers["window/logMessage"](nil, {
    message = 'Using Typescript version (user-setting) 5.9.3 from path "' .. sdk .. '/lib/tsserver.js"',
  }, { client_id = 11 })
  vim.cmd.TSVersion()
  assert(message:find("Version: 5.9.3", 1, true))
  assert(message:find("Source: user-setting", 1, true))
  assert(message:find("SDK: " .. sdk .. "/lib/tsserver.js", 1, true))
  assert(message:find("Workspace: /workspace/five", 1, true))
  attached = { clients[2] }
  vim.cmd.TSVersion()
  assert(message:find("Version: 6.0.3", 1, true))
  assert(message:find("Source: workspace", 1, true))
  assert(message:find("not reported by server", 1, true))
  -- Notifications for stopped clients must not create stale global state.
  handler(nil, { version = "other", source = "bundled" }, { client_id = 99 })
end)
vim.env.HOME = original_home
vim.fn.executable = original_executable
vim.lsp.get_clients, vim.lsp.get_client_by_id = original_get_clients, original_get_client
vim.notify = original_notify
vim.lsp.handlers["window/logMessage"] = original_log_handler
vim.lsp.buf.code_action = original_code_action
vim.api.nvim_buf_delete(buffer, { force = true })
vim.fn.delete(home, "rf")
assert(ok, failure)
print("Neovim TypeScript tests passed.")
