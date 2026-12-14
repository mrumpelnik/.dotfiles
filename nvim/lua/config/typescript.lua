local M = {}

function M.setup()
  vim.api.nvim_create_user_command("TSVersion", function()
    local clients = vim.lsp.get_clients({ name = "ts_ls", bufnr = 0 })
    if #clients == 0 then
      vim.notify("No active ts_ls client for this buffer", vim.log.levels.INFO)
      return
    end
    local lines = {}
    for _, client in ipairs(clients) do
      local version = client._typescript_version
      vim.list_extend(lines, {
        "TypeScript (client " .. client.id .. ")",
        "Version: " .. (version and version.version or "waiting for $/typescriptVersion"),
        "Source: " .. (version and version.source or "unknown"),
        "SDK: " .. (client._typescript_sdk_path or "not reported by server"),
        "Workspace: " .. (client.root_dir or "none"),
      })
    end
    vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO)
  end, { desc = "Show the active TypeScript compiler version", force = true })
end

function M.config()
  local prefix = vim.fs.joinpath(vim.env.HOME, ".local")
  local server = vim.fs.joinpath(prefix, "bin", "typescript-language-server")
  local config = {
    on_attach = function(_, bufnr)
      vim.keymap.set("n", "<leader>ci", function()
        vim.lsp.buf.code_action({
          context = {
            only = { "source.organizeImports.ts" },
            diagnostics = {},
          },
          apply = true,
        })
      end, {
        buffer = bufnr,
        silent = true,
        noremap = true,
        desc = "Organize TypeScript imports",
      })
    end,
    handlers = {
      -- The version notification omits the SDK path. Capture it opportunistically
      -- from the server's standard startup log without inferring workspace paths.
      ["window/logMessage"] = function(err, result, ctx, handler_config)
        if not err and result and type(result.message) == "string" then
          local path = result.message:match('^Using Typescript version %([^%)]+%) .- from path "(.-)"$')
          local client = vim.lsp.get_client_by_id(ctx.client_id)
          if client and path then client._typescript_sdk_path = path end
        end
        local handler = vim.lsp.handlers["window/logMessage"]
        if handler then return handler(err, result, ctx, handler_config) end
      end,
      ["$/typescriptVersion"] = function(err, result, ctx)
        if err or type(result) ~= "table" then return end
        local client = vim.lsp.get_client_by_id(ctx.client_id)
        if client then client._typescript_version = result end
      end,
    },
  }
  if vim.fn.executable(server) == 1 then
    config.cmd = { server, "--stdio" }
  end
  local sdk = vim.fs.joinpath(prefix, "lib", "node_modules", "typescript")
  local ok, package = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(sdk .. "/package.json"), "\n"))
  end)
  if ok and type(package) == "table" and type(package.version) == "string" and package.version:match("^5%.")
      and vim.fn.filereadable(sdk .. "/lib/tsserver.js") == 1 then
    -- Unlike tsserver.path, fallbackPath does not override workspace TypeScript.
    config.init_options = { tsserver = { fallbackPath = sdk .. "/lib/tsserver.js" } }
  end
  return config
end

return M
