local group = vim.api.nvim_create_augroup("user_config", { clear = true })

vim.cmd("highlight default link TrailingWhitespace ErrorMsg")

vim.api.nvim_create_autocmd("InsertEnter", {
  group = group,
  pattern = "*",
  command = "set timeoutlen=100",
})

vim.api.nvim_create_autocmd("InsertLeave", {
  group = group,
  pattern = "*",
  command = "set timeoutlen=1000",
})

vim.api.nvim_create_autocmd("InsertEnter", {
  group = group,
  pattern = "*",
  command = [[match TrailingWhitespace /\s\+\%#\@<!$/]],
})

vim.api.nvim_create_autocmd("InsertLeave", {
  group = group,
  pattern = "*",
  command = [[match TrailingWhitespace /\s\+$/]],
})

vim.api.nvim_create_autocmd("VimResized", {
  group = group,
  pattern = "*",
  command = "wincmd =",
})

-- Let external edits, such as agent changes, appear while a clean buffer is open.
-- Neovim keeps the normal conflict warning when this buffer has local changes.
vim.api.nvim_create_autocmd({ "BufEnter", "FocusGained", "CursorHold", "CursorHoldI" }, {
  group = group,
  pattern = "*",
  command = "checktime",
})

vim.api.nvim_create_autocmd("FileType", {
  group = group,
  pattern = "qf",
  command = "set nobuflisted",
})

-- The project formatter uses four spaces. Keep Swift buffers aligned with it,
-- while retaining the existing global Vim setting for other filetypes.
vim.api.nvim_create_autocmd("FileType", {
  group = group,
  pattern = "swift",
  callback = function()
    vim.opt_local.expandtab = true
    vim.opt_local.tabstop = 4
    vim.opt_local.shiftwidth = 4
    vim.opt_local.softtabstop = 4
    vim.opt_local.textwidth = 120
  end,
})
