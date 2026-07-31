local M = {}

local symbol_info_methods = {
  "textDocument/symbolInfo",
  "sourcekit/textDocument/symbolInfo",
}

local function sourcekit_client(bufnr)
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
    if client.name == "sourcekit" or client.name == "sourcekit-lsp" then
      return client
    end
  end
end

local function request_with_fallback(client, methods, params, bufnr, callback, index)
  index = index or 1
  client:request(methods[index], params, function(err, result)
    if err and index < #methods and err.code == -32601 then
      request_with_fallback(client, methods, params, bufnr, callback, index + 1)
      return
    end
    callback(err, result)
  end, bufnr)
end

local function first_symbol_info(result)
  if type(result) ~= "table" then
    return nil
  end
  return result[1] or result
end

local function module_info(info)
  for _, key in ipairs({ "moduleName", "module", "systemModule", "moduleInfo" }) do
    local value = info[key]
    if type(value) == "string" and value ~= "" then
      return value
    elseif type(value) == "table" then
      return value.moduleName or value.name
    end
  end
  if type(info.modules) == "table" and info.modules[1] then
    return info.modules[1].name or info.modules[1].moduleName
  end
end

local function apple_slug(value)
  return value:gsub("`", ""):gsub("%s+", ""):lower()
end

local function apple_docs_url(info)
  local symbol = info and (info.name or info.symbolName)
  local module = info and module_info(info)
  if module then
    module = module:match("^[^.]+")
  end

  if module and module ~= "" and symbol and symbol ~= "" then
    return "https://developer.apple.com/documentation/"
      .. apple_slug(module) .. "/" .. apple_slug(symbol)
  end

  local query = table.concat(vim.tbl_filter(function(value)
    return value and value ~= ""
  end, { symbol, vim.fn.expand("<cword>") }), " ")
  return "https://developer.apple.com/search/?q=" .. vim.uri_encode(query)
end

function M.open_apple_docs(bufnr)
  bufnr = bufnr or 0
  local client = sourcekit_client(bufnr)
  if not client then
    vim.notify("SourceKit-LSP is not attached to this buffer", vim.log.levels.WARN)
    return
  end

  local window = vim.fn.bufwinid(bufnr)
  if window < 0 then
    window = 0
  end
  local params = vim.lsp.util.make_position_params(window, client.offset_encoding)
  request_with_fallback(client, symbol_info_methods, params, bufnr, function(_, result)
    vim.schedule(function()
      local url = apple_docs_url(first_symbol_info(result) or {})
      local opened, open_error = vim.ui.open(url)
      if not opened then
        vim.notify("Could not open Apple Developer Documentation: " .. (open_error or url), vim.log.levels.ERROR)
      end
    end)
  end)
end

function M.attach(bufnr)
  local buffer_opts = { buffer = bufnr, silent = true, noremap = true }
  vim.keymap.set("n", "K", vim.lsp.buf.hover, vim.tbl_extend("force", buffer_opts, { desc = "LSP hover" }))
  vim.keymap.set("n", "<leader>ad", function()
    M.open_apple_docs(bufnr)
  end, vim.tbl_extend("force", buffer_opts, { desc = "Open Apple Developer Documentation" }))
end

vim.api.nvim_create_user_command("AppleDocs", function()
  M.open_apple_docs(0)
end, { desc = "Open Apple Developer Documentation" })

return M
