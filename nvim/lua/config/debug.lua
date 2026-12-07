-- Shared debugging for Xcode LLDB and remote JavaScript/TypeScript sessions.
local M = {}

local configured = false
local pending_attach
local dap_ui_listener = "dotfiles_shared_debug_ui"
local attach_listener = "dotfiles_shared_debug_attach"
local state_version = 1
local adapter_type = "pwa-node"
local xcode_adapter_type = "xcode_lldb"
local project_markers = {
  [".git"] = true,
  ["package.json"] = true,
  ["tsconfig.json"] = true,
  ["jsconfig.json"] = true,
  ["pnpm-workspace.yaml"] = true,
  ["pnpm-lock.yaml"] = true,
  ["package-lock.json"] = true,
  ["yarn.lock"] = true,
  ["bun.lock"] = true,
  ["bun.lockb"] = true,
  ["turbo.json"] = true,
  ["nx.json"] = true,
}

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO)
end

local function absolute_path(path)
  return vim.fs.normalize(vim.fn.fnamemodify(vim.fn.expand(path), ":p"))
end

local function project_root()
  local filename = vim.api.nvim_buf_get_name(0)
  local start = filename ~= "" and vim.fs.dirname(filename) or vim.fn.getcwd()
  return vim.fs.root(start, function(name)
    return project_markers[name] == true
  end) or vim.fn.getcwd()
end

local function state_path()
  return vim.fs.joinpath(vim.fn.stdpath("state"), "debug", "node-attach.json")
end

local function read_state()
  local path = state_path()
  if vim.fn.filereadable(path) ~= 1 then
    return { version = state_version, projects = {} }
  end

  local ok, contents = pcall(vim.fn.readfile, path)
  if not ok then
    return { version = state_version, projects = {} }
  end

  local decoded, data = pcall(vim.json.decode, table.concat(contents, "\n"))
  if not decoded or type(data) ~= "table" or data.version ~= state_version or type(data.projects) ~= "table" then
    return { version = state_version, projects = {} }
  end
  return data
end

local function write_state(data)
  local path = state_path()
  local directory = vim.fs.dirname(path)
  vim.fn.mkdir(directory, "p")

  local temporary = string.format("%s.%d.%s.tmp", path, vim.fn.getpid(), tostring(vim.uv.hrtime()))
  local ok, result = pcall(vim.fn.writefile, { vim.json.encode(data) }, temporary)
  if not ok or result ~= 0 then
    pcall(vim.fn.delete, temporary)
    return false
  end

  local renamed = vim.uv.fs_rename(temporary, path)
  if not renamed then
    pcall(vim.fn.delete, temporary)
    return false
  end
  return true
end

local function cached_project(root)
  local settings = read_state().projects[root]
  if type(settings) ~= "table" then
    return nil
  end

  local result = {}
  if type(settings.address) == "string" and settings.address ~= "" then
    result.address = settings.address
  end
  local port = tonumber(settings.port)
  if port and port % 1 == 0 and port >= 1 and port <= 65535 then
    result.port = port
  end
  if type(settings.localRoot) == "string" then
    result.localRoot = settings.localRoot
  end
  if type(settings.remoteRoot) == "string" then
    result.remoteRoot = settings.remoteRoot
  end
  return result
end

local function save_project(root, settings)
  local data = read_state()
  data.projects[root] = settings
  if not write_state(data) then
    notify("Could not save the last successful Node.js attach settings", vim.log.levels.WARN)
  end
end

local function adapter_paths()
  local node = vim.fn.exepath("node")
  local entrypoint = vim.fn.expand("~/.local/share/vscode-js-debug/js-debug/src/dapDebugServer.js")
  if node == "" or vim.fn.executable(node) ~= 1 then
    return nil, "Node.js is unavailable on PATH; install web tooling with ./nvim/install.sh --web"
  end
  if vim.fn.filereadable(entrypoint) ~= 1 then
    return nil, "Microsoft js-debug is not installed; run ./nvim/install.sh --web"
  end
  return { node = node, entrypoint = entrypoint }
end

local function register_adapter(dap)
  dap.adapters[adapter_type] = function(callback)
    local paths, err = adapter_paths()
    if not paths then
      pending_attach = nil
      notify(err, vim.log.levels.ERROR)
      return
    end
    callback({
      type = "server",
      host = "127.0.0.1",
      port = "${port}",
      executable = {
        command = paths.node,
        args = { paths.entrypoint, "${port}", "127.0.0.1" },
        detached = false,
      },
    })
  end
end

local function contains_unsupported(value)
  if type(value) == "string" then
    if value:find("${input:", 1, true) then
      return "VS Code launch.json inputs are not supported"
    end
    if value:find("${command:", 1, true) then
      return "VS Code launch.json command substitutions are not supported"
    end
    return nil
  end

  if type(value) ~= "table" then
    return nil
  end

  for key, nested in pairs(value) do
    if key == "preLaunchTask" or key == "postDebugTask" then
      return "VS Code launch.json tasks are not supported"
    end
    local reason = contains_unsupported(nested)
    if reason then
      return reason
    end
  end
  return nil
end

local function replace_workspace(value, root)
  if type(value) == "string" then
    local basename = vim.fs.basename(root)
    value = value:gsub("%${workspaceFolderBasename}", function()
      return basename
    end)
    return value:gsub("%${workspaceFolder}", function()
      return root
    end)
  end

  if type(value) ~= "table" then
    return value
  end

  local metatable = getmetatable(value)
  local result = {}
  for key, nested in pairs(value) do
    result[replace_workspace(key, root)] = replace_workspace(nested, root)
  end
  return setmetatable(result, metatable)
end

local function load_launch_configs(root)
  local path = vim.fs.joinpath(root, ".vscode", "launch.json")
  if vim.fn.filereadable(path) ~= 1 then
    return {}
  end

  local ok, configs = pcall(require("dap.ext.vscode").getconfigs, path)
  if not ok or type(configs) ~= "table" then
    notify("Could not read " .. path .. ": " .. tostring(configs), vim.log.levels.WARN)
    return {}
  end

  local compatible = {}
  for _, source in ipairs(configs) do
    local reason
    if type(source) ~= "table" then
      reason = "launch.json configuration must be an object"
    else
      reason = contains_unsupported(source)
      if not reason and source.type ~= adapter_type and source.type ~= "node" then
        reason = "only node and pwa-node launch.json configurations are supported"
      end
      if not reason and source.request ~= "attach" and source.request ~= "launch" then
        reason = "only Node.js attach and launch configurations are supported"
      end
      local port = source.port ~= nil and tonumber(source.port) or nil
      if not reason and source.port ~= nil and (not port or port % 1 ~= 0 or port < 1 or port > 65535) then
        reason = "launch.json inspector port must be an integer from 1 to 65535"
      end
      if
        not reason
        and source.address ~= nil
        and (type(source.address) ~= "string" or vim.trim(source.address) == "")
      then
        reason = "launch.json address must be a non-empty string"
      end
      if not reason and source.host ~= nil and (type(source.host) ~= "string" or vim.trim(source.host) == "") then
        reason = "launch.json host must be a non-empty string"
      end
      if not reason and source.name ~= nil and type(source.name) ~= "string" then
        reason = "launch.json name must be a string"
      end
      if not reason and source.localRoot ~= nil and type(source.localRoot) ~= "string" then
        reason = "launch.json localRoot must be a string"
      end
      if not reason and source.remoteRoot ~= nil and type(source.remoteRoot) ~= "string" then
        reason = "launch.json remoteRoot must be a string"
      end
    end

    if reason then
      local name = type(source) == "table" and source.name or "unnamed"
      notify("Skipping launch.json configuration '" .. tostring(name) .. "': " .. reason, vim.log.levels.WARN)
    else
      local config = replace_workspace(vim.deepcopy(source), root)
      local metatable = getmetatable(config)
      if metatable and type(metatable.__call) == "function" then
        local cleaned = {}
        for key, value in pairs(metatable) do
          if key ~= "__call" then
            cleaned[key] = value
          end
        end
        setmetatable(config, next(cleaned) and cleaned or nil)
      end
      config.type = adapter_type
      config.name = config.name ~= "" and config.name or "Node.js configuration"
      config.cwd = config.cwd or root
      if config.request == "attach" then
        config.address = config.address or config.host or "127.0.0.1"
        config.port = tonumber(config.port) or 9229
        config.localRoot = config.localRoot or root
        config.remoteRoot = config.remoteRoot or root
      end
      config.sourceMaps = config.sourceMaps ~= false
      config.skipFiles = config.skipFiles or { "<node_internals>/**" }
      if config.restart == nil then
        config.restart = true
      end
      table.insert(compatible, config)
    end
  end
  return compatible
end

local function has_active_session(dap)
  return type(dap.session) == "function" and dap.session() ~= nil
end

local function node_configuration(settings, root)
  return {
    type = adapter_type,
    request = "attach",
    name = "Attach to Node.js Inspector",
    cwd = root,
    address = settings.address,
    port = settings.port,
    localRoot = settings.localRoot,
    remoteRoot = settings.remoteRoot,
    sourceMaps = true,
    skipFiles = { "<node_internals>/**" },
    restart = true,
  }
end

local function save_on_attach(config, cache_root)
  local saved = {
    address = config.address or config.host or "127.0.0.1",
    port = tonumber(config.port) or 9229,
    localRoot = config.localRoot or cache_root,
    remoteRoot = config.remoteRoot,
  }
  save_project(cache_root, saved)
end

local function prompt_input(label, default, callback)
  local ok, err = pcall(vim.ui.input, {
    prompt = label,
    default = default,
  }, callback)
  if not ok then
    notify("Could not open Snacks input: " .. tostring(err), vim.log.levels.ERROR)
  end
end

local function start_config(dap, config, cache_root)
  if has_active_session(dap) then
    notify("A DAP session is already active; disconnect it before starting another", vim.log.levels.WARN)
    return
  end

  pending_attach = config.request == "attach" and {
    cache_root = cache_root,
    config = config,
  } or nil
  local ok, err = pcall(dap.run, config)
  if not ok then
    pending_attach = nil
    notify("Could not start Node.js debugging: " .. tostring(err), vim.log.levels.ERROR)
  end
end

local function start_remote_attach(dap, local_root, cache_root)
  local paths, path_error = adapter_paths()
  if not paths then
    notify(path_error, vim.log.levels.ERROR)
    return
  end

  local settings = cached_project(cache_root) or {}
  prompt_input("Inspector address: ", settings.address or "127.0.0.1", function(address)
    if address == nil then
      return
    end
    address = vim.trim(address)
    if address == "" or address:find("%s") then
      notify("Inspector address must be a non-empty host name or IP address", vim.log.levels.ERROR)
      return
    end

    prompt_input("Inspector port: ", tostring(settings.port or 9229), function(port_input)
      if port_input == nil then
        return
      end
      local port = port_input:match("^%s*(%d+)%s*$")
      port = tonumber(port)
      if not port or port < 1 or port > 65535 then
        notify("Inspector port must be an integer from 1 to 65535", vim.log.levels.ERROR)
        return
      end

      prompt_input("Container project root: ", settings.remoteRoot or "", function(remote_root_input)
        if remote_root_input == nil then
          return
        end
        local remote_root = vim.trim(remote_root_input)
        if remote_root == "" or not remote_root:match("^/") then
          notify("Container project root must be an absolute path", vim.log.levels.ERROR)
          return
        end

        local config = node_configuration({
          address = address,
          port = port,
          localRoot = local_root,
          remoteRoot = vim.fs.normalize(remote_root),
        }, local_root)
        start_config(dap, config, cache_root)
      end)
    end)
  end)
end

local function start_node(dap)
  local root = project_root()
  local previous = cached_project(root) or {}
  prompt_input("Local project root: ", previous.localRoot or root, function(local_root_input)
    if local_root_input == nil then
      return
    end
    local local_root = vim.trim(local_root_input)
    if local_root == "" then
      notify("Local project root cannot be empty", vim.log.levels.ERROR)
      return
    end
    local_root = absolute_path(local_root)
    if vim.fn.isdirectory(local_root) ~= 1 then
      notify("Local project root must be an existing directory", vim.log.levels.ERROR)
      return
    end

    local configs = load_launch_configs(local_root)
    local choices = {
      {
        kind = "remote",
        label = "Attach to Node.js Inspector",
      },
    }
    for _, config in ipairs(configs) do
      table.insert(choices, {
        kind = "launch",
        label = config.name or "Node.js launch.json configuration",
        config = config,
      })
    end

    vim.ui.select(choices, {
      prompt = "Node.js debug configuration",
      kind = "node-debug",
      format_item = function(choice)
        return choice.label
      end,
    }, function(choice)
      if not choice then
        return
      end
      if choice.kind == "remote" then
        start_remote_attach(dap, local_root, root)
      else
        start_config(dap, choice.config, root)
      end
    end)
  end)
end

local function is_xcode_session(session)
  return type(session) == "table" and type(session.config) == "table" and session.config.type == xcode_adapter_type
end

local function xcode_state()
  if vim.fn.has("mac") ~= 1 then
    return nil
  end
  local ok, state = pcall(require, "xcode.state")
  if not ok then
    return nil
  end
  local loaded, current = pcall(state.get)
  return loaded and current or nil
end

local function is_node_filetype(filetype)
  return filetype == "javascript"
    or filetype == "javascriptreact"
    or filetype == "typescript"
    or filetype == "typescriptreact"
end

local function is_xcode_context()
  if vim.fn.has("mac") ~= 1 then
    return false
  end
  local ok = pcall(require, "xcode")
  if not ok then
    return false
  end
  local state = xcode_state()
  return vim.bo.filetype == "swift" or (state and state.workspace ~= nil)
end

local function run_xcode_command(command)
  if vim.fn.exists(":" .. command) ~= 2 then
    notify("Xcode debugger is unavailable", vim.log.levels.WARN)
    return
  end
  vim.cmd(command)
end

local function active_session(dap)
  local session = type(dap.session) == "function" and dap.session() or nil
  if not session then
    notify("No active debug session", vim.log.levels.WARN)
    return nil
  end
  return session
end

local function active_action(dap, action)
  return function(...)
    if active_session(dap) then
      action(...)
    end
  end
end

local function evaluate(dap, expression)
  if not active_session(dap) then
    return
  end
  local ok, dapui = pcall(require, "dapui")
  if ok then
    if expression == nil then
      dapui.eval()
    else
      dapui.eval(expression)
    end
  elseif expression then
    dap.repl.execute(expression)
  else
    dap.repl.open()
  end
end

local function define_signs()
  vim.fn.sign_define("DapBreakpoint", {
    text = "●",
    texthl = "DiagnosticSignError",
  })
  vim.fn.sign_define("DapStopped", {
    text = "▶",
    texthl = "DiagnosticSignWarn",
  })
  vim.fn.sign_define("DapBreakpointRejected", {
    text = "●",
    texthl = "DiagnosticSignHint",
  })
end

local function setup_ui(dap)
  local dapui = require("dapui")
  if not dapui.elements or not dapui.elements.scopes then
    dapui.setup()
  end
  define_signs()

  dap.listeners.before.attach[dap_ui_listener] = function(session)
    if not is_xcode_session(session) then
      dapui.open()
    end
  end
  dap.listeners.before.launch[dap_ui_listener] = function(session)
    if not is_xcode_session(session) then
      dapui.open()
    end
  end
  for _, event in ipairs({ "event_terminated", "event_exited", "disconnect" }) do
    dap.listeners.after[event][dap_ui_listener] = function(session)
      if not is_xcode_session(session) then
        dapui.close()
      end
    end
  end
end

local function setup_attach_tracking(dap)
  dap.listeners.after.attach[attach_listener] = function(session, err)
    local attempt = pending_attach
    if not attempt or not session or not session.config then
      return
    end
    if
      session.config.type ~= adapter_type
      or session.config.request ~= "attach"
      or session.config.name ~= attempt.config.name
    then
      return
    end

    pending_attach = nil
    if err then
      notify("Node.js DAP attach failed: " .. tostring(err.message or err), vim.log.levels.ERROR)
      return
    end
    save_on_attach(session.config, attempt.cache_root)
  end

  local function clear_failed_attempt(session)
    local attempt = pending_attach
    if
      attempt
      and session
      and session.config
      and session.config.type == adapter_type
      and session.config.name == attempt.config.name
    then
      pending_attach = nil
    end
  end
  dap.listeners.after.event_terminated[attach_listener] = clear_failed_attempt
  dap.listeners.after.event_exited[attach_listener] = clear_failed_attempt
  dap.listeners.after.disconnect[attach_listener] = clear_failed_attempt
end

local function setup_node(dap)
  register_adapter(dap)
  dap.providers.configs["dap.launch.json"] = function()
    return load_launch_configs(project_root())
  end
end

local function root_session(session)
  while session and session.parent do
    session = session.parent
  end
  return session
end

local function disconnect_session_tree(root)
  local sessions = {}
  local seen = {}
  local function collect(session)
    if not session or seen[session] then
      return
    end
    seen[session] = true
    for _, child in pairs(session.children or {}) do
      collect(child)
    end
    table.insert(sessions, session)
  end
  collect(root)

  local index = 1
  local function disconnect_next()
    local session = sessions[index]
    index = index + 1
    if not session then
      return
    end
    if session.closed or type(session.disconnect) ~= "function" then
      disconnect_next()
      return
    end

    local ok, err = pcall(session.disconnect, session, {
      restart = false,
      terminateDebuggee = false,
    }, function(disconnect_error)
      if disconnect_error then
        notify("DAP disconnect failed: " .. tostring(disconnect_error.message or disconnect_error), vim.log.levels.WARN)
      end
      disconnect_next()
    end)
    if not ok then
      notify("DAP disconnect failed: " .. tostring(err), vim.log.levels.WARN)
      disconnect_next()
    end
  end
  disconnect_next()
end

local function disconnect(dap)
  local session = type(dap.session) == "function" and dap.session() or nil
  if session then
    local root = root_session(session)
    if is_xcode_session(root) then
      run_xcode_command("XcodeDapStop")
    elseif root.config and root.config.type == adapter_type and root.config.request == "launch" then
      dap.terminate({ hierarchy = true })
    else
      disconnect_session_tree(root)
    end
    return
  end
  if is_xcode_context() then
    run_xcode_command("XcodeDapStop")
    return
  end
  notify("No active debug session", vim.log.levels.WARN)
end

local function start(dap)
  if has_active_session(dap) then
    notify("A DAP session is already active; disconnect it before starting another", vim.log.levels.WARN)
    return
  end

  local filetype = vim.bo.filetype
  if is_node_filetype(filetype) then
    start_node(dap)
  elseif is_xcode_context() then
    run_xcode_command("XcodeDapStart")
  elseif filetype == "swift" then
    notify("Xcode debugging is only available on macOS", vim.log.levels.WARN)
  else
    notify("Start debugging from a Swift, JavaScript, or TypeScript buffer", vim.log.levels.WARN)
  end
end

function M.setup()
  if configured then
    return M
  end
  configured = true

  local dap = require("dap")
  dap.listeners = dap.listeners or {}
  dap.listeners.before = dap.listeners.before or {}
  dap.listeners.after = dap.listeners.after or {}
  for _, event in ipairs({ "attach", "launch" }) do
    dap.listeners.before[event] = dap.listeners.before[event] or {}
  end
  for _, event in ipairs({ "attach", "event_terminated", "event_exited", "disconnect" }) do
    dap.listeners.after[event] = dap.listeners.after[event] or {}
  end

  setup_node(dap)
  setup_ui(dap)
  setup_attach_tracking(dap)

  local map = function(lhs, callback, description)
    vim.keymap.set("n", lhs, callback, {
      noremap = true,
      silent = true,
      desc = description,
    })
  end

  map("<leader>ds", function()
    start(dap)
  end, "Start Xcode or Node.js debugging")
  map("<leader>dd", function()
    start(dap)
  end, "Start Xcode or Node.js debugging")
  map("<leader>db", dap.toggle_breakpoint, "Toggle DAP breakpoint")
  map("<leader>dc", active_action(dap, dap.continue), "Continue active DAP session")
  map("<leader>dn", active_action(dap, dap.step_over), "DAP step over")
  map("<leader>di", active_action(dap, dap.step_into), "DAP step in")
  map("<leader>do", active_action(dap, dap.step_out), "DAP step out")
  map("<leader>dp", active_action(dap, dap.pause), "Pause active DAP session")
  map("<leader>dx", function()
    disconnect(dap)
  end, "Stop Xcode target or disconnect remote DAP")
  map("<leader>dv", function()
    evaluate(dap)
  end, "Evaluate expression at cursor")
  map("<leader>dV", function()
    if active_session(dap) then
      require("dapui").float_element("scopes", { enter = true })
    end
  end, "Show DAP scopes and variables")
  map("<leader>de", function()
    if not active_session(dap) then
      return
    end
    prompt_input("Evaluate expression: ", "", function(expression)
      if expression and expression ~= "" then
        evaluate(dap, expression)
      end
    end)
  end, "Evaluate a DAP expression")
  map("<leader>du", function()
    require("dapui").toggle()
  end, "Toggle shared DAP UI")
  map("<leader>dr", function()
    if active_session(dap) then
      dap.repl.open()
    end
  end, "Open DAP REPL")

  return M
end

return M
