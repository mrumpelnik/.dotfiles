-- Neovim configuration for Swift/iOS development.
-- This file intentionally does not source ~/.vimrc.

vim.g.mapleader = ","
vim.g.maplocalleader = ","

require("config.options")
require("config.autocmds")
require("config.keymaps")
require("config.project_tools")
require("config.help")

local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local result = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_err_writeln("Could not clone lazy.nvim:\n" .. result)
    return
  end
end

vim.opt.rtp:prepend(lazypath)

require("lazy").setup("plugins", {
  change_detection = { notify = false },
  checker = { enabled = false },
  -- Keep in sync with themes/theme.conf when changing the editor theme.
  install = { colorscheme = { "zenwritten" } },
  ui = { border = "rounded" },
})
