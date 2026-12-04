local map = vim.keymap.set
local opts = { noremap = true, silent = true }

local function with_desc(description)
  return vim.tbl_extend("force", opts, { desc = description })
end

local ai_reference = require("config.ai_reference")

-- Escape insert mode without changing the regular Vim configuration.
map("i", "jj", "<Esc>", with_desc("Escape insert mode"))
map("i", "jk", "<Esc>", with_desc("Escape insert mode"))

vim.api.nvim_create_user_command("BufCurOnly", function()
  vim.cmd("silent! %bdelete|edit#|bdelete#")
end, { desc = "Close all buffers except the current one" })
map("n", "<leader>bo", "<cmd>BufCurOnly<cr>", with_desc("Keep only the current buffer"))

-- Clipboard mappings from ~/.vimrc. unnamedplus is also enabled globally.
map("v", "<leader>y", '"+y', with_desc("Copy to system clipboard"))
map("v", "<leader>d", '"+d', with_desc("Cut to system clipboard"))
map("n", "<leader>p", '"+p', with_desc("Paste from system clipboard"))
map("n", "<leader>P", '"+P', with_desc("Paste before from system clipboard"))
map("v", "<leader>p", '"+p', with_desc("Paste from system clipboard"))
map("v", "<leader>P", '"+P', with_desc("Paste before from system clipboard"))
map("n", "<leader>ac", ai_reference.copy_current_location, with_desc("Copy file and line for AI"))
map("v", "<leader>ac", ai_reference.copy_visual_location, with_desc("Copy file and range for AI"))

-- Search and substitution shortcuts from ~/.vimrc.
map("n", "<leader>sa", ":%s/\\<<C-r><C-w>\\>//g<Left><Left>", with_desc("Substitute word in buffer"))
map("n", "<leader>sc", ":%s/\\<<C-r><C-w>\\>//gc<Left><Left><Left>", with_desc("Substitute word with confirmation"))
map("n", "<leader>fe", "/\\<\\><Left><Left>", with_desc("Search for an exact string"))
map("n", "<leader><space>", "<cmd>nohlsearch<cr>", with_desc("Clear search highlighting"))

-- Window and buffer navigation from ~/.vimrc.
map("n", "<Left>", ":vertical resize +5<cr>", with_desc("Widen split"))
map("n", "<Right>", ":vertical resize -5<cr>", with_desc("Narrow split"))
map("n", "<Up>", ":resize +5<cr>", with_desc("Increase split height"))
map("n", "<Down>", ":resize -5<cr>", with_desc("Decrease split height"))
map("n", "<leader>bn", "<cmd>bnext<cr>", with_desc("Next buffer"))
map("n", "<leader>bp", "<cmd>bprev<cr>", with_desc("Previous buffer"))
map("n", "<leader>be", "<C-^>", with_desc("Open last edited buffer"))
map("n", "<leader>bd", "<cmd>bdelete<cr>", with_desc("Delete current buffer"))
map("n", "<leader>lb", "<cmd>ls<cr>", with_desc("List buffers"))
map("n", "<leader>sb", "<cmd>ls<cr>:b<space>", with_desc("Choose a buffer by number"))
map("n", "<leader>bs", "<cmd>ls<cr>:b<space>", with_desc("Choose a buffer by number"))

map("n", "cn", "<cmd>cnext<cr>", with_desc("Next quickfix item"))
map("n", "cp", "<cmd>cprev<cr>", with_desc("Previous quickfix item"))
map("n", "cc", "<cmd>cclose<cr>", with_desc("Close quickfix"))
map("n", "co", "<cmd>copen<cr>", with_desc("Open quickfix"))
map("n", "<leader>co", "<cmd>copen<cr>", with_desc("Open quickfix"))
map("n", "<leader>cc", "<cmd>cclose<cr>", with_desc("Close quickfix"))

map({ "n", "v" }, "<Tab>", "%", with_desc("Jump to matching bracket"))
map("n", "<leader><Tab>", ":e %:p:s,.h$,.X123X,:s,.cpp$,.h,:s,.X123X$,.cpp,<CR>", with_desc("Switch C/C++ header"))
