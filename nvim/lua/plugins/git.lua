return {
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      signs = {
        add = { text = "▎" },
        change = { text = "▎" },
        delete = { text = "▁" },
        topdelete = { text = "‾" },
        changedelete = { text = "~" },
        untracked = { text = "┆" },
      },
      signs_staged_enable = true,
      update_debounce = 100,
      watch_gitdir = { follow_files = true },
      on_attach = function(buffer)
        local gitsigns = require("gitsigns")

        local function map(mode, lhs, rhs, desc)
          vim.keymap.set(mode, lhs, rhs, { buffer = buffer, desc = desc })
        end

        map("n", "]c", function()
          if vim.wo.diff then
            vim.cmd.normal({ "]c", bang = true })
          else
            gitsigns.nav_hunk("next")
          end
        end, "Next Git hunk")

        map("n", "[c", function()
          if vim.wo.diff then
            vim.cmd.normal({ "[c", bang = true })
          else
            gitsigns.nav_hunk("prev")
          end
        end, "Previous Git hunk")

        map("n", "<leader>hp", gitsigns.preview_hunk, "Preview Git hunk")
        map("n", "<leader>hi", gitsigns.preview_hunk_inline, "Preview Git hunk inline")
        map("n", "<leader>hs", gitsigns.stage_hunk, "Stage Git hunk")
        map("n", "<leader>hr", gitsigns.reset_hunk, "Reset Git hunk")
        map("n", "<leader>hS", gitsigns.stage_buffer, "Stage Git buffer")
        map("n", "<leader>hR", gitsigns.reset_buffer, "Reset Git buffer")

        map("v", "<leader>hs", function()
          gitsigns.stage_hunk({ vim.fn.line("."), vim.fn.line("v") })
        end, "Stage selected Git hunk")

        map("v", "<leader>hr", function()
          gitsigns.reset_hunk({ vim.fn.line("."), vim.fn.line("v") })
        end, "Reset selected Git hunk")
      end,
    },
  },
  {
    "esmuellert/codediff.nvim",
    cmd = "CodeDiff",
    keys = {
      {
        "<leader>gd",
        function()
          require("config.git_diff_picker").open()
        end,
        desc = "Choose Git diff",
      },
    },
    opts = {
      explorer = {
        line_stats = {
          enabled = true,
        },
      },
    },
  },
  {
    "emrearmagan/atlas.nvim",
    cmd = {
      "Atlas",
      "AtlasIssues",
      "AtlasPulls",
      "AtlasCreatePR",
      "AtlasCreateIssue",
      "AtlasSearch",
      "AtlasClearCache",
      "AtlasLogs",
    },
    dependencies = { "esmuellert/codediff.nvim" },
    opts = {
      providers = {
        github = {},
      },
      pulls = {
        diff = {
          open_cmd = "CodeDiff",
        },
      },
    },
  },
}
