-- Run with nvim --headless -u NONE -i NONE -l tests/nvim-help.lua.
local root = vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))
vim.opt.runtimepath:prepend(root .. "/nvim")
vim.g.mapleader = ","

-- Resolve the repository's help file, not the user's installed configuration.
local original_stdpath = vim.fn.stdpath
vim.fn.stdpath = function(kind)
  if kind == "config" then
    return root .. "/nvim"
  end
  return original_stdpath(kind)
end
local loaded, failure = pcall(require, "config.help")
vim.fn.stdpath = original_stdpath
assert(loaded, failure)

local function press(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "xt", false)
end

local original_window = vim.api.nvim_get_current_win()
local original_windows = #vim.api.nvim_list_wins()
local expected = vim.fn.readfile(root .. "/nvim/HELP.md")
assert(expected[1] == "# Neovim quick reference")

for _, keys in ipairs({ { ",h", "q" }, { ":NvimConfigHelp<CR>", "<Esc>" } }) do
  press(keys[1])
  local window = vim.api.nvim_get_current_win()
  local buffer = vim.api.nvim_get_current_buf()
  assert(window ~= original_window, "Help must open in its own window")
  assert(#vim.api.nvim_list_wins() == original_windows + 1)
  assert(vim.api.nvim_win_get_config(window).relative == "editor", "Help must float")
  assert(vim.deep_equal(vim.api.nvim_buf_get_lines(buffer, 0, -1, false), expected),
    "Help must show HELP.md, not the README")
  assert(vim.bo[buffer].filetype == "markdown")
  assert(vim.bo[buffer].buftype == "nofile" and not vim.bo[buffer].swapfile)
  press(keys[2])
  assert(not vim.api.nvim_win_is_valid(window), "Close key must close help")
  assert(not vim.api.nvim_buf_is_valid(buffer), "Closing must wipe the scratch buffer")
  assert(vim.api.nvim_get_current_win() == original_window)
end

local original_readable, original_notify = vim.fn.filereadable, vim.notify
local message, level
vim.fn.filereadable = function() return 0 end
vim.notify = function(text, severity) message, level = text, severity end
local ok, err = pcall(vim.cmd.NvimConfigHelp)
vim.fn.filereadable, vim.notify = original_readable, original_notify
assert(ok, err)
assert(message == "Neovim config help file not found: " .. root .. "/nvim/HELP.md")
assert(level == vim.log.levels.ERROR)
assert(#vim.api.nvim_list_wins() == original_windows, "Missing help must not open a window")
print("Neovim help tests passed.")
