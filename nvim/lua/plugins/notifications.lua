return {
  {
    "folke/snacks.nvim",
    version = "*",
    priority = 1000,
    lazy = false,
    opts = {
      -- Keep messages in Neovim's native :messages UI while using Snacks for
      -- the explorer, picker, input, and image integrations below.
      notifier = {
        enabled = false,
      },
      image = {
        enabled = true,
      },
      input = {
        enabled = true,
        -- Keep long input horizontally scrollable instead of resetting it.
        expand = false,
        win = {
          relative = "cursor",
          row = -3,
          col = 0,
        },
      },
      explorer = {
        enabled = true,
        replace_netrw = true,
        trash = true,
      },
      picker = {
        enabled = true,
        ui_select = true,
        layouts = {
          default = {
            layout = {
              width = 0.9,
              height = 0.9,
            },
          },
        },
        sources = {
          explorer = {
            jump = { close = true },
            layout = {
              preset = "default",
              preview = true,
            },
          },
        },
      },
    },
    keys = {
      { "<leader>e", function() Snacks.explorer() end, desc = "Open file explorer" },
      { "<leader>o", function() Snacks.explorer.reveal() end, desc = "Reveal current file" },
    },
    config = function(_, opts)
      require("snacks").setup(opts)

      local group = vim.api.nvim_create_augroup("user_lsp_progress", { clear = true })
      vim.api.nvim_create_autocmd("LspProgress", {
        group = group,
        ---@param ev {data: {client_id: integer, params: lsp.ProgressParams}}
        callback = function(ev)
          local value = ev.data.params.value
          if type(value) ~= "table" then
            return
          end

          vim.notify(vim.lsp.status(), vim.log.levels.INFO, { _truncate = true })
        end,
        desc = "Show LSP progress through Neovim notifications",
      })
    end,
  },
}
