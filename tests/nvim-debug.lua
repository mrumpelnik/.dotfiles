-- Run with nvim --headless -u NONE -i NONE -l tests/nvim-debug.lua.
local root = vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))
vim.opt.runtimepath:prepend(root .. "/nvim")

local workspace = vim.fn.tempname()
local raw_project_root = workspace .. "/repo/apps/api"
vim.fn.mkdir(raw_project_root .. "/src", "p")
workspace = vim.uv.fs_realpath(workspace)
local project_root = workspace .. "/repo/apps/api"
local source_file = project_root .. "/src/users.ts"
local state_root = workspace .. "/state"
local adapter_path = workspace .. "/.local/share/vscode-js-debug/js-debug/src/dapDebugServer.js"
vim.fn.mkdir(project_root .. "/.vscode", "p")
vim.fn.mkdir(vim.fs.dirname(adapter_path), "p")
vim.fn.writefile({ "{}" }, workspace .. "/repo/package.json")
vim.fn.writefile({ "{}" }, project_root .. "/package.json")
vim.fn.writefile({ "// fake adapter" }, adapter_path)
vim.fn.writefile({ "{}" }, project_root .. "/.vscode/launch.json")

local original = {
  stdpath = vim.fn.stdpath,
  exepath = vim.fn.exepath,
  executable = vim.fn.executable,
  expand = vim.fn.expand,
  filereadable = vim.fn.filereadable,
  isdirectory = vim.fn.isdirectory,
  has = vim.fn.has,
  exists = vim.fn.exists,
  vim_cmd = vim.cmd,
  keymap_set = vim.keymap.set,
  input = vim.ui.input,
  select = vim.ui.select,
  notify = vim.notify,
  sign_define = vim.fn.sign_define,
}

local function restore()
  vim.fn.stdpath = original.stdpath
  vim.fn.exepath = original.exepath
  vim.fn.executable = original.executable
  vim.fn.expand = original.expand
  vim.fn.filereadable = original.filereadable
  vim.fn.isdirectory = original.isdirectory
  vim.fn.has = original.has
  vim.fn.exists = original.exists
  vim.cmd = original.vim_cmd
  vim.keymap.set = original.keymap_set
  vim.ui.input = original.input
  vim.ui.select = original.select
  vim.notify = original.notify
  vim.fn.sign_define = original.sign_define
  vim.fn.delete(workspace, "rf")
end

local ok, failure = pcall(function()
  vim.fn.stdpath = function(kind)
    if kind == "state" then
      return state_root
    end
    return original.stdpath(kind)
  end
  vim.fn.exepath = function(name)
    if name == "node" then
      return "/usr/bin/node"
    end
    return original.exepath(name)
  end
  vim.fn.executable = function(path)
    if path == "/usr/bin/node" then
      return 1
    end
    return original.executable(path)
  end
  vim.fn.expand = function(path)
    if path == "~/.local/share/vscode-js-debug/js-debug/src/dapDebugServer.js" then
      return adapter_path
    end
    return original.expand(path)
  end
  vim.fn.has = function(feature)
    if feature == "mac" then
      return 0
    end
    return original.has(feature)
  end
  local sign_definition_calls = 0
  vim.fn.sign_define = function()
    sign_definition_calls = sign_definition_calls + 1
  end

  local current_session
  local run_calls = {}
  local disconnects = {}
  local terminate_calls = 0
  local terminate_options
  local action_calls = { continue = 0, step_over = 0, step_into = 0, step_out = 0, pause = 0 }
  local dap = {
    adapters = {},
    configurations = {},
    providers = { configs = {
      ["dap.launch.json"] = function()
        return {}
      end,
    } },
    listeners = { before = {}, after = {} },
    repl = {
      open = function() end,
      execute = function()
        error("shared expression evaluation must use dapui")
      end,
    },
    toggle_breakpoint = function() end,
    continue = function()
      action_calls.continue = action_calls.continue + 1
    end,
    step_over = function()
      action_calls.step_over = action_calls.step_over + 1
    end,
    step_into = function()
      action_calls.step_into = action_calls.step_into + 1
    end,
    step_out = function()
      action_calls.step_out = action_calls.step_out + 1
    end,
    pause = function()
      action_calls.pause = action_calls.pause + 1
    end,
    terminate = function(options)
      terminate_calls = terminate_calls + 1
      terminate_options = options
    end,
    session = function()
      return current_session
    end,
    run = function(config)
      table.insert(run_calls, config)
      current_session = {
        config = vim.deepcopy(config),
        disconnect = function(session, options, callback)
          table.insert(disconnects, { name = session.config.name, options = options })
          session.closed = true
          if callback then
            callback()
          end
        end,
      }
    end,
  }

  local dapui = {
    elements = {},
    setup_calls = 0,
    open_calls = 0,
    close_calls = 0,
    eval_calls = {},
    toggle = function() end,
    float_element = function() end,
  }
  dapui.setup = function()
    dapui.setup_calls = dapui.setup_calls + 1
    dapui.elements.scopes = true
  end
  dapui.open = function()
    dapui.open_calls = dapui.open_calls + 1
  end
  dapui.close = function()
    dapui.close_calls = dapui.close_calls + 1
  end
  dapui.eval = function(...)
    table.insert(dapui.eval_calls, { count = select("#", ...), value = select(1, ...) })
  end
  package.preload.dap = function()
    return dap
  end
  package.preload.dapui = function()
    return dapui
  end

  local launch_configs = {
    {
      type = "node",
      request = "attach",
      name = "Attach project API",
      address = "127.0.0.1",
      port = 9321,
      localRoot = "${workspaceFolder}",
      remoteRoot = "/workspace/api",
      outFiles = { "${workspaceFolder}/dist/**/*.js" },
    },
    setmetatable({
      type = "pwa-node",
      request = "attach",
      name = "Input config",
      address = "${input:token}",
    }, {
      __call = function()
        error("inputs must never execute")
      end,
    }),
    {
      type = "pwa-node",
      request = "attach",
      name = "Task config",
      preLaunchTask = "compile",
    },
    {
      type = "pwa-node",
      request = "attach",
      name = "Command config",
      outFiles = { "${command:pickFile}" },
    },
    {
      type = "pwa-node",
      request = "launch",
      name = "Local launch config",
      program = "${workspaceFolder}/dist/main.js",
    },
  }
  package.preload["dap.ext.vscode"] = function()
    return {
      getconfigs = function(path)
        assert(path == project_root .. "/.vscode/launch.json" or path == workspace .. "/repo/.vscode/launch.json")
        return path == project_root .. "/.vscode/launch.json" and launch_configs or {}
      end,
    }
  end

  local mappings = {}
  vim.keymap.set = function(mode, lhs, callback, options)
    assert(mode == "n")
    mappings[lhs] = { callback = callback, options = options }
  end

  local input_queue, input_calls = {}, {}
  local select_choice, select_items, select_calls
  select_calls = {}
  vim.ui.input = function(options, callback)
    table.insert(input_calls, options)
    local value = table.remove(input_queue, 1)
    callback(value)
  end
  vim.ui.select = function(items, options, callback)
    table.insert(select_calls, options)
    select_items = items
    local choice = select_choice
    select_choice = nil
    if type(choice) == "number" then
      callback(items[choice])
    elseif type(choice) == "string" then
      for _, item in ipairs(items) do
        if item.label == choice then
          callback(item)
          return
        end
      end
      error("select choice not found: " .. choice)
    else
      callback(nil)
    end
  end

  local notifications = {}
  vim.notify = function(message, level)
    table.insert(notifications, { message = tostring(message), level = level })
  end

  local debug_plugin = dofile(root .. "/nvim/lua/plugins/debug.lua")[1]
  assert(debug_plugin[1] == "mfussenegger/nvim-dap" and debug_plugin.lazy == false)
  assert(debug_plugin.config)
  local xcode_plugin = dofile(root .. "/nvim/lua/plugins/xcode.lua")[1]
  assert(xcode_plugin.cond == false and vim.deep_equal(xcode_plugin.dependencies, { "mfussenegger/nvim-dap" }))

  vim.api.nvim_buf_set_name(0, source_file)
  vim.bo.filetype = "typescript"
  vim.fn.chdir(workspace .. "/repo")
  local debug = require("config.debug")
  debug.setup()
  local shared_attach_listener = dap.listeners.before.attach.dotfiles_shared_debug_ui
  debug.setup()
  assert(dap.listeners.before.attach.dotfiles_shared_debug_ui == shared_attach_listener)
  assert(package.loaded.xcode == nil and package.loaded["xcode.state"] == nil, "Linux setup must not load Xcode")
  assert(dapui.setup_calls == 1, "shared setup must initialize dap-ui only once")
  assert(sign_definition_calls == 3, "shared setup must define breakpoint signs once")
  if not dapui.elements.scopes then
    dapui.setup()
  end
  assert(dapui.setup_calls == 1, "Xcode's setup guard must reuse the shared dap-ui")
  assert(mappings["<leader>ds"] and mappings["<leader>dd"])
  local selection_count = #select_calls
  vim.bo.filetype = "lua"
  mappings["<leader>dc"].callback()
  mappings["<leader>dn"].callback()
  mappings["<leader>di"].callback()
  mappings["<leader>do"].callback()
  mappings["<leader>dp"].callback()
  assert(action_calls.continue == 0 and action_calls.step_over == 0)
  assert(action_calls.step_into == 0 and action_calls.step_out == 0 and action_calls.pause == 0)
  assert(#select_calls == selection_count, "continue without a session must not open a config picker")
  vim.bo.filetype = "typescript"
  local provider_configs = dap.providers.configs["dap.launch.json"]()
  assert(#provider_configs == 2 and provider_configs[1].name == "Attach project API")
  assert(provider_configs[1].type == "pwa-node", "legacy node entries should use the installed pwa-node adapter")

  local vscode_parser_path = vim.fn.stdpath("data") .. "/lazy/nvim-dap/lua/dap/ext/vscode.lua"
  if vim.fn.filereadable(vscode_parser_path) == 1 then
    local fake_vscode_parser = package.loaded["dap.ext.vscode"]
    local original_dap_utils = package.loaded["dap.utils"]
    local parser_fixture = workspace .. "/nvim-dap-fixture/lua/dap/ext/vscode.lua"
    vim.fn.mkdir(vim.fs.dirname(parser_fixture), "p")
    vim.fn.writefile(vim.fn.readfile(vscode_parser_path), parser_fixture)
    package.loaded["dap.utils"] = { notify = vim.notify }
    local vscode_parser = assert(loadfile(parser_fixture))()
    local parser_root = workspace .. "/repo/apps/parser"
    vim.fn.mkdir(parser_root .. "/src", "p")
    vim.fn.writefile({ "{}" }, parser_root .. "/package.json")
    vim.fn.mkdir(parser_root .. "/.vscode", "p")
    vim.fn.writefile({
      vim.json.encode({
        inputs = { { id = "secret", type = "promptString", description = "secret" } },
        configurations = {
          { type = "node", request = "attach", name = "No input reference", port = 9229 },
          { type = "pwa-node", request = "attach", name = "Uses input", address = "${input:secret}" },
        },
      }),
    }, parser_root .. "/.vscode/launch.json")
    package.loaded["dap.ext.vscode"] = vscode_parser
    vim.api.nvim_buf_set_name(0, parser_root .. "/src/main.ts")
    local parsed_configs = dap.providers.configs["dap.launch.json"]()
    assert(#parsed_configs == 1 and parsed_configs[1].name == "No input reference")
    assert(parsed_configs[1].type == "pwa-node" and getmetatable(parsed_configs[1]) == nil)
    package.loaded["dap.ext.vscode"] = fake_vscode_parser
    package.loaded["dap.utils"] = original_dap_utils
    vim.api.nvim_buf_set_name(0, source_file)
  end

  local adapter
  dap.adapters["pwa-node"](function(value)
    adapter = value
  end)
  assert(adapter.type == "server" and adapter.host == "127.0.0.1" and adapter.port == "${port}")
  assert(adapter.executable.command == "/usr/bin/node")
  assert(
    vim.deep_equal(adapter.executable.args, {
      adapter_path,
      "${port}",
      "127.0.0.1",
    }),
    "js-debug must receive port and bind address as positional arguments"
  )
  assert(adapter.executable.detached == false)

  input_queue = { project_root, "127.0.0.1", "9230", "/workspace/api" }
  select_choice = "Attach to Node.js Inspector"
  mappings["<leader>ds"].callback()
  assert(#run_calls == 1)
  local first_config = run_calls[1]
  assert(first_config.type == "pwa-node" and first_config.request == "attach")
  assert(first_config.address == "127.0.0.1" and first_config.port == 9230)
  assert(first_config.localRoot == project_root and first_config.remoteRoot == "/workspace/api")
  assert(first_config.sourceMaps and first_config.restart)
  assert(input_calls[1].prompt == "Local project root: ")
  assert(
    input_calls[1].default == project_root,
    "nearest package.json should win over monorepo root: " .. tostring(input_calls[1].default)
  )
  assert(input_calls[2].default == "127.0.0.1" and input_calls[3].default == "9229")
  assert(input_calls[4].default == "")

  local state_file = state_root .. "/debug/node-attach.json"
  assert(vim.fn.filereadable(state_file) == 0, "prompt completion must not persist attach state")
  dap.listeners.after.attach.dotfiles_shared_debug_attach(current_session, nil)
  assert(vim.fn.filereadable(state_file) == 1, "successful DAP attach should persist settings")
  local persisted = vim.json.decode(table.concat(vim.fn.readfile(state_file), "\n"))
  assert(persisted.projects[project_root].address == "127.0.0.1")
  assert(persisted.projects[project_root].port == 9230)
  assert(persisted.projects[project_root].remoteRoot == "/workspace/api")

  current_session = nil
  local second_prompt = #input_calls
  input_queue = { project_root, "10.0.0.9", "9444", "/container/changed" }
  select_choice = "Attach to Node.js Inspector"
  mappings["<leader>ds"].callback()
  assert(input_calls[second_prompt + 1].default == project_root)
  assert(input_calls[second_prompt + 2].default == "127.0.0.1")
  assert(input_calls[second_prompt + 3].default == "9230")
  assert(input_calls[second_prompt + 4].default == "/workspace/api")
  assert(#run_calls == 2)
  dap.listeners.after.attach.dotfiles_shared_debug_attach(current_session, { message = "connection refused" })
  persisted = vim.json.decode(table.concat(vim.fn.readfile(state_file), "\n"))
  assert(persisted.projects[project_root].address == "127.0.0.1")
  assert(persisted.projects[project_root].port == 9230, "failed attach must not replace successful settings")

  current_session = nil
  local before_cancel = #run_calls
  input_queue = { nil }
  mappings["<leader>ds"].callback()
  assert(#run_calls == before_cancel, "cancelling the root prompt must not start a session")
  input_queue = { project_root }
  select_choice = nil
  mappings["<leader>ds"].callback()
  assert(#run_calls == before_cancel, "cancelling configuration selection must not start a session")
  input_queue = { project_root, "127.0.0.1", "9229", nil }
  select_choice = "Attach to Node.js Inspector"
  mappings["<leader>ds"].callback()
  assert(#run_calls == before_cancel, "cancelling the container-root prompt must not start a session")

  local selectable = {}
  input_queue = { project_root }
  select_choice = function() end
  vim.ui.select = function(items, options, callback)
    select_items = items
    table.insert(select_calls, options)
    callback(items[2])
  end
  mappings["<leader>ds"].callback()
  for _, item in ipairs(select_items) do
    assert(item.label ~= "Input config" and item.label ~= "Task config")
    assert(item.label ~= "Command config")
    if item.kind == "launch" then
      table.insert(selectable, item)
    end
  end
  assert(#selectable == 2 and selectable[1].label == "Attach project API")
  assert(selectable[1].config.type == "pwa-node", "legacy node entries should be normalized")
  assert(selectable[2].label == "Local launch config")
  assert(#run_calls == before_cancel + 1)
  local launch_config = run_calls[#run_calls]
  assert(launch_config.localRoot == project_root)
  assert(launch_config.outFiles[1] == project_root .. "/dist/**/*.js")
  assert(launch_config.remoteRoot == "/workspace/api" and launch_config.port == 9321)
  assert(#notifications >= 4, "unsupported launch.json fields should be reported")
  local notification_text = table.concat(
    vim.tbl_map(function(item)
      return item.message
    end, notifications),
    "\n"
  )
  assert(notification_text:find("VS Code launch.json inputs are not supported", 1, true))
  assert(notification_text:find("VS Code launch.json tasks are not supported", 1, true))
  assert(notification_text:find("command substitutions are not supported", 1, true))

  current_session = nil
  -- A launch.json attach also persists only after the DAP attach response.
  input_queue = { project_root }
  vim.ui.select = function(items, _options, callback)
    for _, item in ipairs(items) do
      if item.kind == "launch" then
        callback(item)
        return
      end
    end
    error("expected a supported launch.json attachment")
  end
  mappings["<leader>ds"].callback()
  local launch_session = current_session
  assert(launch_session.config.name == "Attach project API")
  dap.listeners.after.attach.dotfiles_shared_debug_attach(launch_session, nil)

  current_session = nil
  input_queue = { project_root }
  vim.ui.select = function(items, _options, callback)
    for _, item in ipairs(items) do
      if item.kind == "launch" and item.config.request == "launch" then
        callback(item)
        return
      end
    end
    error("expected a supported Node.js launch configuration")
  end
  mappings["<leader>ds"].callback()
  assert(current_session.config.request == "launch")
  assert(current_session.config.program == project_root .. "/dist/main.js")
  persisted = vim.json.decode(table.concat(vim.fn.readfile(state_file), "\n"))
  assert(persisted.projects[project_root].port == 9321, "launch configurations must not replace attach history")

  local monorepo_root = workspace .. "/repo"
  vim.fn.mkdir(monorepo_root .. "/.vscode", "p")
  vim.fn.writefile({ "{}" }, monorepo_root .. "/.vscode/launch.json")
  launch_configs = {}
  current_session = nil
  input_queue = { monorepo_root, "127.0.0.1", "9229", "/workspace/monorepo" }
  select_choice = "Attach to Node.js Inspector"
  vim.ui.select = function(items, options, callback)
    table.insert(select_calls, options)
    for _, item in ipairs(items) do
      if item.label == select_choice then
        callback(item)
        return
      end
    end
    callback(nil)
  end
  mappings["<leader>ds"].callback()
  assert(
    run_calls[#run_calls].localRoot == monorepo_root,
    "the project-root prompt must support manual monorepo selection"
  )
  local manual_root_session = current_session
  dap.listeners.after.attach.dotfiles_shared_debug_attach(manual_root_session, nil)
  persisted = vim.json.decode(table.concat(vim.fn.readfile(state_file), "\n"))
  assert(persisted.projects[project_root].port == 9229)
  assert(persisted.projects[project_root].localRoot == monorepo_root)
  assert(persisted.projects[project_root].remoteRoot == "/workspace/monorepo")
  assert(persisted.projects[monorepo_root] == nil, "manual root override must remain keyed by the detected project")

  current_session = nil
  local resumed_prompt = #input_calls
  input_queue = { monorepo_root, "127.0.0.1", "9229", "/workspace/monorepo" }
  select_choice = "Attach to Node.js Inspector"
  mappings["<leader>ds"].callback()
  assert(input_calls[resumed_prompt + 1].default == monorepo_root, "manual local root should be remembered")
  assert(input_calls[resumed_prompt + 2].default == "127.0.0.1")
  assert(input_calls[resumed_prompt + 3].default == "9229")
  assert(input_calls[resumed_prompt + 4].default == "/workspace/monorepo")
  assert(run_calls[#run_calls].localRoot == monorepo_root)
  dap.listeners.after.attach.dotfiles_shared_debug_attach(current_session, nil)

  current_session = {
    config = { type = "pwa-node", request = "attach", name = "JS session" },
    children = {},
    disconnect = function(session, options, callback)
      table.insert(disconnects, { name = session.config.name, options = options })
      session.closed = true
      if callback then
        callback()
      end
    end,
  }
  vim.bo.filetype = "lua"
  mappings["<leader>dc"].callback()
  assert(action_calls.continue == 1, "continue should follow the active session, not buffer filetype")
  vim.bo.filetype = "typescript"
  local before_eval = #dapui.eval_calls
  mappings["<leader>dv"].callback()
  assert(#dapui.eval_calls == before_eval + 1)
  assert(dapui.eval_calls[#dapui.eval_calls].count == 0, "cursor evaluation must use DAP UI, not LLDB commands")
  input_queue = { "user.id" }
  mappings["<leader>de"].callback()
  assert(dapui.eval_calls[#dapui.eval_calls].value == "user.id")
  mappings["<leader>dx"].callback()
  assert(disconnects[#disconnects].options.terminateDebuggee == false)
  assert(disconnects[#disconnects].options.restart == false)
  assert(terminate_calls == 0, "remote disconnect must never terminate the debuggee")

  local function test_session(name, request)
    local session = {
      config = { type = "pwa-node", request = request, name = name },
      children = {},
    }
    session.disconnect = function(current, options, callback)
      table.insert(disconnects, { name = current.config.name, options = options })
      current.closed = true
      if current.parent then
        current.parent.children[current] = nil
        current.parent = nil
      end
      if callback then
        callback()
      end
    end
    return session
  end

  local disconnect_count = #disconnects
  local remote_root = test_session("remote root", "attach")
  local remote_child = test_session("remote child", "attach")
  remote_root.children[remote_child] = remote_child
  remote_child.parent = remote_root
  current_session = remote_child
  mappings["<leader>dx"].callback()
  assert(#disconnects == disconnect_count + 2, "remote disconnect must close parent and child sessions")
  assert(disconnects[disconnect_count + 1].name == "remote child")
  assert(disconnects[disconnect_count + 2].name == "remote root")
  for index = disconnect_count + 1, disconnect_count + 2 do
    assert(disconnects[index].options.terminateDebuggee == false)
    assert(disconnects[index].options.restart == false)
  end
  assert(terminate_calls == 0)

  local launched_root = test_session("launched root", "launch")
  local attached_child = test_session("attached child", "attach")
  launched_root.children[attached_child] = attached_child
  attached_child.parent = launched_root
  current_session = attached_child
  disconnect_count = #disconnects
  mappings["<leader>dx"].callback()
  assert(terminate_calls == 1 and terminate_options.hierarchy == true)
  assert(#disconnects == disconnect_count, "a launched root should terminate the complete DAP hierarchy")

  local shared_ui = dap.listeners.before.attach.dotfiles_shared_debug_ui
  local xcode_session = { config = { type = "xcode_lldb" } }
  local js_session = { config = { type = "pwa-node" } }
  local opened = dapui.open_calls
  shared_ui(xcode_session)
  assert(dapui.open_calls == opened, "Xcode MCP retains ownership of its session UI events")
  shared_ui(js_session)
  assert(dapui.open_calls == opened + 1, "shared UI should open for Node sessions")
  local closed = dapui.close_calls
  dap.listeners.after.disconnect.dotfiles_shared_debug_ui(xcode_session)
  assert(dapui.close_calls == closed, "Xcode MCP retains ownership of its session UI events")
  dap.listeners.after.disconnect.dotfiles_shared_debug_ui(js_session)
  assert(dapui.close_calls == closed + 1)

  local xcode_commands = {}
  vim.fn.has = function(feature)
    if feature == "mac" then
      return 1
    end
    return original.has(feature)
  end
  vim.fn.exists = function(name)
    if name == ":XcodeDapStart" or name == ":XcodeDapStop" then
      return 2
    end
    return original.exists(name)
  end
  vim.cmd = function(command)
    table.insert(xcode_commands, command)
  end
  package.loaded.xcode = {}
  package.loaded["xcode.state"] = {
    get = function()
      return { workspace = {} }
    end,
  }
  current_session = nil
  vim.bo.filetype = "swift"
  mappings["<leader>ds"].callback()
  assert(xcode_commands[#xcode_commands] == "XcodeDapStart", "Swift start must preserve the upstream Xcode workflow")
  current_session = { config = { type = "xcode_lldb" } }
  mappings["<leader>dx"].callback()
  assert(xcode_commands[#xcode_commands] == "XcodeDapStop", "Xcode stop must remain target-aware")
end)
restore()
assert(ok, failure)
print("Neovim shared DAP tests passed.")
