-- Dotfiles-specific Xcode MCP setup.
--
-- The reusable implementation lives in the lazy-managed xcode-mcp.nvim plugin.
-- This module keeps machine-specific choices, keymaps, and policy in the dotfiles.
local M = {}

local function absolute_path(path)
  return vim.fs.normalize(vim.fn.fnamemodify(path, ":p"))
end

local function fit_preview_window(window, buffer, fallback_file)
  local attempts = 0

  local function resize()
    attempts = attempts + 1
    if
      attempts > 100
      or not vim.api.nvim_win_is_valid(window)
      or not vim.api.nvim_buf_is_valid(buffer)
    then
      return
    end

    local file = vim.api.nvim_buf_get_name(buffer)
    file = file ~= "" and file or fallback_file
    local ok, image = pcall(function()
      return Snacks.image.image.new(file)
    end)
    if not ok or image:failed() then
      return
    end
    if not image:ready() or not image.info then
      vim.defer_fn(resize, 50)
      return
    end

    local size = Snacks.image.util.fit(file, {
      width = vim.api.nvim_win_get_width(window),
      height = vim.api.nvim_win_get_height(window),
    }, { info = image.info })
    if size.width ~= vim.api.nvim_win_get_width(window) then
      vim.api.nvim_win_set_width(window, size.width)
    end
  end

  vim.defer_fn(resize, 50)
end

local function open_preview_buffer(path)
  local file = absolute_path(path)
  local ok, err = pcall(function()
    vim.cmd("botright vsplit " .. vim.fn.fnameescape(file))
    local window = vim.api.nvim_get_current_win()
    local buffer = vim.api.nvim_get_current_buf()
    vim.bo[buffer].bufhidden = "wipe"
    if not vim.b[buffer].xcode_preview_cleanup then
      vim.b[buffer].xcode_preview_cleanup = true
      vim.api.nvim_create_autocmd("BufWipeout", {
        buffer = buffer,
        once = true,
        callback = function()
          local deleted, delete_error, code = vim.uv.fs_unlink(file)
          if not deleted and code ~= "ENOENT" then
            vim.schedule(function()
              vim.notify("Could not delete Xcode preview: " .. tostring(delete_error), vim.log.levels.WARN)
            end)
          end
        end,
      })
    end
    vim.keymap.set("n", "q", "<cmd>close<cr>", {
      buffer = buffer,
      silent = true,
      desc = "Close Xcode preview",
    })
    fit_preview_window(window, buffer, file)
  end)
  return ok, ok and nil or err
end

local function open_preview_explorer(path)
  local file = absolute_path(path)
  local directory = vim.fs.dirname(file)
  local actions = require("snacks.explorer.actions")
  local explorer = Snacks.picker.get({ source = "explorer" })[1]

  local function reveal(picker)
    picker.opts.hidden = true
    picker.opts.ignored = true
    picker:set_cwd(directory)
    if picker.layout:is_hidden("preview") then
      picker:toggle("preview", { enable = true })
    end
    actions.update(picker, { target = file, refresh = true })
  end

  local ok, err = pcall(function()
    if explorer then
      reveal(explorer)
      return
    end

    Snacks.explorer({
      cwd = directory,
      hidden = true,
      ignored = true,
      layout = { preset = "default", preview = true },
      on_show = reveal,
    })
  end)
  return ok, ok and nil or err
end

local function preview_variant_choices()
  local current_scheme = vim.o.background == "dark" and "dark" or "light"
  local alternate_scheme = current_scheme == "dark" and "light" or "dark"
  local alternate_label = alternate_scheme == "dark" and "Dark appearance" or "Light appearance"
  local choices = {}
  local orientations = {
    { label = "Xcode default orientation", value = nil },
    { label = "Portrait", value = "portrait" },
    { label = "Landscape Left", value = "landscape_left" },
    { label = "Landscape Right", value = "landscape_right" },
  }

  local function add_choices(color_scheme, color_label)
    for _, orientation in ipairs(orientations) do
      table.insert(choices, {
        label = color_label .. " · " .. orientation.label,
        color_scheme = color_scheme,
        orientation = orientation.value,
      })
    end
  end

  -- Keep the current appearance and Xcode's orientation default first so the
  -- picker can be accepted immediately without changing normal rendering.
  add_choices(nil, "Current appearance")
  add_choices(alternate_scheme, alternate_label)
  table.insert(choices, {
    label = "Xcode defaults",
    color_scheme = false,
    orientation = false,
  })
  return choices
end

local function pick_preview_variant()
  vim.ui.select(preview_variant_choices(), {
    prompt = "Render SwiftUI Preview Variant",
    kind = "xcode-preview-variant",
    format_item = function(choice)
      return choice.label
    end,
  }, function(choice)
    if not choice then
      return
    end
    require("xcode").preview({
      color_scheme = choice.color_scheme,
      orientation = choice.orientation,
    })
  end)
end

function M.setup()
  local function configured_mcp()
    local ok, client = pcall(require, "mcp")
    if ok and type(client) == "table" and type(client.call) == "function" then
      return client
    end
    return nil
  end

  local xcode = require("xcode")
  local last_progress_id
  local last_progress_text
  local function show_xcode_progress(progress)
    if type(progress) ~= "table" then
      return
    end
    if progress.terminal then
      last_progress_id = nil
      last_progress_text = nil
      vim.api.nvim_echo({ { "", "None" } }, false, {})
      return
    end
    local labels = {
      BuildProject = "Building",
      RenderPreview = "Rendering preview",
      RunAllTests = "Running tests",
      RunSomeTests = "Running tests",
      RunProject = "Running",
    }
    local label = progress.message or labels[progress.tool] or progress.tool or "Working"
    local text = label
    -- Xcode 27 currently reports numeric progress as 0/100 while encoding
    -- useful task progress in message. Keep receiving the fields, but do not
    -- append them until Xcode supplies meaningful numeric progress.
    -- if progress.progress ~= nil and progress.total ~= nil then
    --   text = text .. " · " .. tostring(progress.progress) .. "/" .. tostring(progress.total)
    -- elseif progress.progress ~= nil then
    --   text = text .. " · " .. tostring(progress.progress)
    -- end
    if progress.id == last_progress_id and text == last_progress_text then
      return
    end
    last_progress_id = progress.id
    last_progress_text = text
    vim.api.nvim_echo({ { "Xcode: " .. text, "None" } }, false, {})
  end

  xcode.setup({
    -- The plugin creates its built-in stdio transport when this is nil.
    mcp = configured_mcp(),
    -- Keep SourceKit-LSP project settings in sync through xcode-build-server.
    build_server = {
      enabled = "auto",
    },
    startup = { mode = "nearest" },
    ui = {
      -- Neovim's built-in notifier writes to :messages. Truncate long
      -- asynchronous Xcode messages so they do not trigger a hit-enter prompt.
      notify = function(message, severity)
        vim.notify(message, severity, { _truncate = true })
      end,
      -- Render live MCP progress in Neovim's message area below the statusline.
      progress = show_xcode_progress,
    },
    preview = {
      handler = open_preview_buffer,
      color_scheme = function()
        return vim.o.background == "dark" and "dark" or "light"
      end,
    },
  })

  local keymap_opts = { noremap = true, silent = true }
  local function map(lhs, rhs, description)
    vim.keymap.set("n", lhs, rhs, vim.tbl_extend("force", keymap_opts, { desc = description }))
  end

  local menu_actions = {}
  local action_definitions = {}
  local action_api

  if type(xcode.actions) == "function" then
    local ok, definitions = pcall(xcode.actions)
    if ok and type(definitions) == "table" then
      for _, definition in ipairs(definitions) do
        action_definitions[definition.id] = definition
      end
    end
  end

  local ok, configured_action_api = pcall(require, "xcode.actions")
  if ok and type(configured_action_api) == "table" then
    action_api = configured_action_api
  end

  local function display_key(lhs)
    local leader = vim.g.mapleader or "\\"
    return (lhs:gsub("<leader>", function()
      return leader
    end))
  end

  local function run_plugin_action(id)
    return function()
      local _, err = xcode.action(id)
      if err then
        vim.notify("Xcode: " .. tostring(err.message or err), vim.log.levels.WARN)
      end
    end
  end

  local function add_menu_action(options)
    local definition = options.id and action_definitions[options.id] or nil
    local label = options.label or options.description or (definition and definition.description) or options.id
      or "Xcode action"
    local run = options.run or (options.id and run_plugin_action(options.id))

    if type(run) ~= "function" then
      return
    end

    if options.key then
      map(options.key, run, label)
    end

    table.insert(menu_actions, {
      available = options.available,
      category = options.category or (definition and definition.category) or "Xcode",
      id = options.id,
      key = options.key,
      label = label,
      run = run,
      show_without_key = options.show_without_key,
    })
  end

  local function has_uncertain_operation()
    local ok, state = pcall(require, "xcode.state")
    if not ok then
      return false
    end
    for _, operation in pairs(state.get().operations or {}) do
      if type(operation) == "table"
        and (operation.uncertain == true or operation.phase == "uncertain")
      then
        return true
      end
    end
    return false
  end

  local function has_workspace_context()
    local ok, state = pcall(require, "xcode.state")
    return ok and state.get().workspace ~= nil
  end

  local function menu_action_available(action)
    if action.available then
      local ok, available = pcall(action.available)
      if not ok or available == false then
        return false
      end
    end
    if not action.id or not action_api or type(action_api.is_available) ~= "function" then
      return true
    end

    local ok, available = pcall(action_api.is_available, action.id)
    return not ok or available ~= false
  end

  local function pad_right(text, width)
    return text .. string.rep(" ", math.max(0, width - vim.api.nvim_strwidth(text)))
  end

  local function open_action_menu()
    local candidates = {}
    local max_label_width = 0
    local max_shortcut_width = 0

    for _, action in ipairs(menu_actions) do
      if (action.key or action.show_without_key) and menu_action_available(action) then
        local label = string.format("[%s] %s", action.category, action.label)
        local shortcut = action.key and display_key(action.key) or ""
        table.insert(candidates, {
          action = action,
          label = label,
          shortcut = shortcut,
        })
        max_label_width = math.max(max_label_width, vim.api.nvim_strwidth(label))
        max_shortcut_width = math.max(max_shortcut_width, vim.api.nvim_strwidth(shortcut))
      end
    end

    -- Snacks' select layout is capped at 100 columns. Leave room for its
    -- item index and borders while keeping the shortcut column at the right.
    local target_width = math.min(92, math.max(72, math.floor(vim.o.columns * 0.5) - 8))
    local label_width = math.max(max_label_width, target_width - max_shortcut_width - 2)
    local items = {}

    for _, candidate in ipairs(candidates) do
      local shortcut_padding = max_shortcut_width - vim.api.nvim_strwidth(candidate.shortcut)
      local gap = label_width - vim.api.nvim_strwidth(candidate.label) + 2
      table.insert(items, {
        action = candidate.action,
        display = pad_right(candidate.label, label_width)
          .. "  "
          .. string.rep(" ", shortcut_padding)
          .. candidate.shortcut,
        gap = gap,
        label = candidate.label,
        shortcut = candidate.shortcut,
        shortcut_padding = shortcut_padding,
      })
    end

    vim.ui.select(items, {
      prompt = "Xcode actions",
      kind = "xcode-actions",
      format_item = function(item, supports_chunks)
        if supports_chunks then
          return {
            { item.label },
            { string.rep(" ", item.gap + item.shortcut_padding) },
            { item.shortcut, "SnacksPickerIdx" },
          }
        end
        return item.display
      end,
    }, function(item)
      if item then
        item.action.run()
      end
    end)
  end

  map("<leader>X", open_action_menu, "Open Xcode action menu")

  add_menu_action({
    id = "workspace.open",
    key = "<leader>xo",
    label = "Open or select Xcode workspace",
    category = "Workspace",
  })
  add_menu_action({
    key = "<leader>xw",
    label = "Toggle open Xcode workspaces",
    category = "Workspace",
    run = function()
      vim.cmd("XcodeToggleWorkspaces")
    end,
  })
  add_menu_action({
    id = "scheme.select",
    key = "<leader>xs",
    label = "Select Xcode scheme",
    category = "Workspace",
  })
  add_menu_action({
    id = "destination.select",
    key = "<leader>xd",
    label = "Select Xcode run destination",
    category = "Workspace",
  })

  add_menu_action({
    id = "build.run",
    key = "<leader>xb",
    label = "Build Xcode project",
    category = "Build",
  })
  add_menu_action({
    label = "Clean Xcode build products",
    category = "Build",
    show_without_key = true,
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeClean")
    end,
  })
  add_menu_action({
    label = "Repair SourceKit-LSP settings",
    category = "Recovery",
    show_without_key = true,
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeLspRepair")
    end,
  })
  add_menu_action({
    label = "Synchronize SourceKit-LSP build settings",
    category = "Recovery",
    show_without_key = true,
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeBuildServerSync")
    end,
  })
  add_menu_action({
    label = "Show SourceKit-LSP build server status",
    category = "Status",
    show_without_key = true,
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeBuildServerStatus")
    end,
  })
  add_menu_action({
    id = "build.for_testing",
    key = "<leader>xB",
    label = "Build Xcode project for testing",
    category = "Build",
  })
  add_menu_action({
    key = "<leader>xl",
    label = "Toggle Xcode build log",
    category = "Build",
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeToggleBuildLog")
    end,
  })
  add_menu_action({
    key = "<leader>xx",
    label = "Show Xcode build errors",
    category = "Build",
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeGetBuildErrors")
    end,
  })

  add_menu_action({
    id = "run.start",
    key = "<leader>xr",
    label = "Run Xcode project",
    category = "Run",
  })
  add_menu_action({
    id = "run.stop",
    key = "<leader>xk",
    label = "Stop Xcode project",
    category = "Run",
  })
  add_menu_action({
    id = "console.show",
    key = "<leader>xC",
    label = "Show Xcode console",
    category = "Run",
  })

  add_menu_action({
    id = "test.all",
    key = "<leader>xt",
    label = "Run all Xcode tests",
    category = "Tests",
  })
  add_menu_action({
    key = "<leader>xe",
    label = "Toggle Xcode test explorer",
    category = "Tests",
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeToggleTestExplorer")
    end,
  })
  add_menu_action({
    key = "<leader>xS",
    label = "Run selected Xcode tests",
    category = "Tests",
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeRunSelectedTests")
    end,
  })
  add_menu_action({
    id = "test.cursor",
    key = "<leader>xc",
    label = "Run Xcode test at cursor",
    category = "Tests",
  })
  add_menu_action({
    id = "test.repeat",
    key = "<leader>x.",
    label = "Repeat last Xcode test run",
    category = "Tests",
  })
  add_menu_action({
    key = "<leader>xR",
    label = "Refresh Xcode test explorer",
    category = "Tests",
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeRefreshTests")
    end,
  })
  add_menu_action({
    key = "<leader>xT",
    label = "Toggle Xcode test status",
    category = "Tests",
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeToggleTestStatus")
    end,
  })
  add_menu_action({
    key = "<leader>xpl",
    label = "Select Xcode test plan",
    category = "Tests",
    available = has_workspace_context,
    run = function()
      vim.cmd("XcodeSwitchTestPlan")
    end,
  })

  add_menu_action({
    id = "preview.render",
    key = "<leader>xp",
    label = "Render SwiftUI preview in buffer",
    category = "Preview",
  })
  add_menu_action({
    id = "preview.refresh",
    key = "<leader>xpr",
    label = "Refresh SwiftUI preview",
    category = "Preview",
  })
  add_menu_action({
    key = "<leader>xv",
    label = "Pick SwiftUI preview variant",
    category = "Preview",
    available = has_workspace_context,
    run = pick_preview_variant,
  })
  add_menu_action({
    key = "<leader>xP",
    label = "Render SwiftUI preview in Explorer",
    category = "Preview",
    available = has_workspace_context,
    run = function()
      require("xcode").preview({ handler = open_preview_explorer })
    end,
  })

  add_menu_action({
    id = "diagnostics.refresh",
    key = "<leader>xq",
    label = "Refresh Xcode diagnostics",
    category = "Diagnostics",
  })
  add_menu_action({
    key = "<leader>xh",
    label = "Check Xcode MCP health",
    category = "Status",
    run = function()
      vim.cmd("XcodeHealth")
    end,
  })
  add_menu_action({
    key = "<leader>xi",
    label = "Toggle Xcode status",
    category = "Status",
    run = function()
      vim.cmd("XcodeToggleStatus")
    end,
  })
  add_menu_action({
    label = "Reconcile uncertain Xcode operation",
    category = "Recovery",
    show_without_key = true,
    available = has_uncertain_operation,
    run = function()
      vim.cmd("XcodeReconcileOperation")
    end,
  })

  add_menu_action({
    key = "<leader>ds",
    label = "Start Xcode lldb-dap",
    category = "Debug",
    run = function()
      vim.cmd("XcodeDapStart")
    end,
  })
  add_menu_action({
    key = "<leader>dx",
    label = "Stop Xcode lldb-dap",
    category = "Debug",
    run = function()
      vim.cmd("XcodeDapStop")
    end,
  })
  map("<leader>dd", "<cmd>XcodeDapStart<cr>", "Start Xcode lldb-dap")
  map("<leader>db", "<cmd>XcodeDapToggleBreakpoint<cr>", "Toggle DAP breakpoint")
  map("<leader>dc", "<cmd>XcodeDapContinue<cr>", "Continue lldb-dap")
  map("<leader>dn", "<cmd>XcodeDapStepOver<cr>", "DAP step over")
  map("<leader>di", "<cmd>XcodeDapStepIn<cr>", "DAP step in")
  map("<leader>do", "<cmd>XcodeDapStepOut<cr>", "DAP step out")
  map("<leader>dp", "<cmd>XcodeDapPause<cr>", "Pause lldb-dap")
  map("<leader>dv", "<cmd>XcodeDapPrintAtCursor<cr>", "Evaluate value at cursor")
  map("<leader>dV", "<cmd>XcodeDapVariables<cr>", "Show DAP variables")
  map("<leader>de", "<cmd>XcodeDapEvaluate<cr>", "Evaluate DAP expression")
  map("<leader>du", "<cmd>XcodeDapToggleUI<cr>", "Toggle DAP debug pane")
  map("<leader>dr", "<cmd>XcodeDapREPL<cr>", "Open DAP REPL")

  vim.api.nvim_create_user_command("XcodeRenderPreviewVariant", pick_preview_variant, {
    desc = "Pick a SwiftUI preview color scheme and orientation",
    force = true,
  })

end

return M
