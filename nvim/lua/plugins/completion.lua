return {
  {
    "hrsh7th/nvim-cmp",
    event = "InsertEnter",
    dependencies = {
      "hrsh7th/cmp-nvim-lsp",
      "hrsh7th/cmp-buffer",
      "hrsh7th/cmp-path",
      "L3MON4D3/LuaSnip",
      "saadparwaiz1/cmp_luasnip",
    },
    config = function()
      local cmp = require("cmp")
      local luasnip = require("luasnip")

      cmp.setup({
        snippet = {
          expand = function(args)
            luasnip.lsp_expand(args.body)
          end,
        },
        mapping = cmp.mapping.preset.insert({
          ["<C-k>"] = cmp.mapping.select_prev_item(),
          ["<C-j>"] = cmp.mapping.select_next_item(),
          ["<C-Space>"] = cmp.mapping.complete(),
          ["<C-e>"] = cmp.mapping.abort(),
          ["<CR>"] = cmp.mapping.confirm({ select = false }),
          ["<Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_next_item()
            elseif luasnip.expand_or_jumpable() then
              luasnip.expand_or_jump()
            else
              fallback()
            end
          end, { "i", "s" }),
          ["<S-Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_prev_item()
            elseif luasnip.jumpable(-1) then
              luasnip.jump(-1)
            else
              fallback()
            end
          end, { "i", "s" }),
        }),
        sources = cmp.config.sources({
          { name = "nvim_lsp" },
          { name = "luasnip" },
          { name = "buffer" },
          { name = "path" },
        }),
      })
    end,
  },
  {
    "neovim/nvim-lspconfig",
    init = function()
      require("config.typescript").setup()
      vim.filetype.add({
        filename = {
          ["compose.yml"] = "yaml.docker-compose",
          ["compose.yaml"] = "yaml.docker-compose",
          ["docker-compose.yml"] = "yaml.docker-compose",
          ["docker-compose.yaml"] = "yaml.docker-compose",
        },
        pattern = {
          ["compose%..+%.ya?ml"] = "yaml.docker-compose",
          ["docker%-compose%..+%.ya?ml"] = "yaml.docker-compose",
        },
      })
    end,
    ft = {
      "swift", "javascript", "javascriptreact", "typescript", "typescriptreact", "graphql",
      "dockerfile", "yaml.docker-compose", "json", "jsonc",
    },
    dependencies = { "hrsh7th/cmp-nvim-lsp" },
    config = function()
      local capabilities = require("cmp_nvim_lsp").default_capabilities()
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("user_lsp_keymaps", { clear = true }),
        callback = function(event)
          local buffer_opts = { buffer = event.buf, silent = true, noremap = true }
          vim.keymap.set("n", "K", vim.lsp.buf.hover, vim.tbl_extend("force", buffer_opts, { desc = "LSP hover" }))
          vim.keymap.set("n", "gd", function() Snacks.picker.lsp_definitions() end, vim.tbl_extend("force", buffer_opts, { desc = "LSP definitions" }))
          vim.keymap.set("n", "gr", function() Snacks.picker.lsp_references() end, vim.tbl_extend("force", buffer_opts, { desc = "LSP references" }))
          vim.keymap.set("n", "<leader>d", vim.diagnostic.open_float, vim.tbl_extend("force", buffer_opts, { desc = "Show diagnostics" }))
          vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, vim.tbl_extend("force", buffer_opts, { desc = "LSP code actions" }))
          vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, vim.tbl_extend("force", buffer_opts, { desc = "LSP rename" }))
        end,
      })

      local web_servers = {
        ts_ls = "typescript-language-server",
        eslint = "vscode-eslint-language-server",
        graphql = "graphql-lsp",
        dockerls = "docker-langserver",
        docker_compose_language_service = "docker-compose-langserver",
        jsonls = "vscode-json-language-server",
      }
      for server, executable in pairs(web_servers) do
        local config = server == "ts_ls" and require("config.typescript").config() or {}
        if vim.fn.executable(config.cmd and config.cmd[1] or executable) == 1 then
          config.capabilities = capabilities
          if server == "graphql" then
            -- Include gql-tagged operations in plain JS/TS, not just JSX/TSX.
            config.filetypes = { "graphql", "javascript", "javascriptreact", "typescript", "typescriptreact" }
          elseif server == "jsonls" then
            config.settings = {
              json = {
                validate = { enable = true },
                schemas = {
                  {
                    fileMatch = { "package.json" },
                    url = "https://json.schemastore.org/package.json",
                  },
                },
              },
            }
          end
          vim.lsp.config(server, config)
          vim.lsp.enable(server)
        end
      end

      local cmd, developer_dir
      if vim.fn.has("mac") == 1 then
        -- SourceKit-LSP must use the same Xcode toolchain as the build server.
        cmd = { "xcrun", "sourcekit-lsp" }
        local ok, xcode_config = pcall(require, "xcode.config")
        if ok then
          developer_dir = xcode_config.get().developer_dir
        end
        if developer_dir == nil or developer_dir == "" then
          developer_dir = vim.env.DEVELOPER_DIR
        end
      elseif vim.fn.executable("sourcekit-lsp") == 1 then
        cmd = { "sourcekit-lsp" }
      else
        return
      end

      local swift_docs = require("config.swift_docs")
      vim.lsp.config("sourcekit", {
        cmd = cmd,
        cmd_env = developer_dir and { DEVELOPER_DIR = developer_dir } or nil,
        capabilities = capabilities,
        root_dir = function(bufnr, on_dir)
          local filename = vim.api.nvim_buf_get_name(bufnr)
          local root = vim.fs.root(filename, { "buildServer.json", "Package.swift", ".git" })
          if root then
            on_dir(root)
          end
        end,
        on_attach = function(_, bufnr)
          swift_docs.attach(bufnr)
        end,
      })
      vim.lsp.enable("sourcekit")
    end,
  },
}
