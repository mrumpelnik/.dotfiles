local opt = vim.opt

opt.termguicolors = true
opt.mouse = "a"
opt.history = 1000
opt.undolevels = 1000
opt.hidden = true
opt.autowrite = true
opt.autoread = true
opt.undofile = true

opt.scrolloff = 0
opt.autoindent = true
opt.colorcolumn = "101"
opt.tabstop = 4
opt.shiftwidth = 4
opt.softtabstop = 4
opt.textwidth = 100
opt.expandtab = false

opt.ignorecase = true
opt.smartcase = true
opt.incsearch = true
opt.showmatch = true
opt.hlsearch = true

opt.wildmenu = true
opt.wildmode = "list:longest"
opt.wildignore:append({ "*.o", "*~", "*.a", ".DS_Store", ".git", ".hg", ".svn" })

opt.errorbells = false
opt.cursorline = true
opt.number = true
opt.relativenumber = true
opt.ruler = true
opt.laststatus = 2
opt.signcolumn = "yes"
opt.splitright = true
opt.splitbelow = true
opt.updatetime = 250
opt.timeoutlen = 1000
opt.completeopt = { "menu", "menuone", "noselect" }
opt.diffopt:append("vertical")
opt.clipboard = "unnamedplus"

-- Keep diagnostics and completion visible without changing the Vim setup.
vim.diagnostic.config({
  float = { border = "rounded" },
  severity_sort = true,
  signs = true,
  underline = true,
  update_in_insert = false,
  virtual_text = { spacing = 2 },
})
