local help_path = vim.fn.stdpath("config") .. "/README.md"

local function open_help()
  if vim.fn.filereadable(help_path) == 0 then
    vim.notify("Neovim config help file not found: " .. help_path, vim.log.levels.ERROR)
    return
  end

  local lines = vim.fn.readfile(help_path)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_set_option_value("buftype", "nofile", { buf = buf })
  vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = buf })
  vim.api.nvim_set_option_value("swapfile", false, { buf = buf })
  vim.api.nvim_set_option_value("filetype", "markdown", { buf = buf })

  local width = math.min(110, vim.o.columns - 6)
  local height = math.min(38, vim.o.lines - 6)
  local row = math.floor((vim.o.lines - height) / 2) - 1
  local col = math.floor((vim.o.columns - width) / 2)

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = row,
    col = col,
    style = "minimal",
    border = "rounded",
    title = " Personal Neovim Config ",
    title_pos = "center",
  })

  vim.api.nvim_set_option_value("wrap", true, { win = win })
  vim.api.nvim_set_option_value("number", false, { win = win })
  vim.api.nvim_set_option_value("relativenumber", false, { win = win })
  vim.api.nvim_set_option_value("cursorline", true, { win = win })
  vim.api.nvim_set_option_value("signcolumn", "no", { win = win })

  local function close_help()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end

  vim.keymap.set("n", "q", close_help, { buffer = buf, silent = true, desc = "Close config help" })
  vim.keymap.set("n", "<Esc>", close_help, { buffer = buf, silent = true, desc = "Close config help" })
end

vim.api.nvim_create_user_command("NvimConfigHelp", open_help, {
  desc = "Open personal Neovim configuration help",
})

vim.keymap.set("n", "<leader>h", "<cmd>NvimConfigHelp<cr>", {
  silent = true,
  desc = "Open personal Neovim configuration help",
})
