local M = {}

local function copy_reference(reference, comment)
  comment = vim.trim(comment)
  local text = comment == "" and reference or reference .. " — " .. comment
  vim.fn.setreg("+", text)
  vim.notify("Copied to clipboard: " .. text, vim.log.levels.INFO)
end

local function current_file()
  local name = vim.api.nvim_buf_get_name(0)
  if name == "" then
    vim.notify("Cannot create an AI reference for an unnamed buffer", vim.log.levels.WARN)
    return nil
  end

  return vim.fn.fnamemodify(name, ":.")
end

local function copy_location(start_line, end_line)
  local file = current_file()
  if not file then
    return
  end

  local location = file .. ":" .. start_line
  if end_line ~= start_line then
    location = location .. "-" .. end_line
  end

  vim.ui.input({
    prompt = "Add a comment (Enter to copy, Esc to cancel): ",
  }, function(comment)
    if comment ~= nil then
      copy_reference(location, comment)
    end
  end)
end

function M.copy_current_location()
  local line = vim.fn.line(".")
  copy_location(line, line)
end

function M.copy_visual_location()
  local start_line = vim.fn.line("v")
  local end_line = vim.fn.line(".")
  copy_location(math.min(start_line, end_line), math.max(start_line, end_line))
end

return M
