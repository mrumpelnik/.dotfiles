local project_markers = function(name)
  return name == ".swift-format"
    or name == ".swiftlint.yml"
    or name == "Package.swift"
    or name == ".git"
    or name:match("%.xcodeproj$") ~= nil
    or name:match("%.xcworkspace$") ~= nil
end

local ignored_source_directories = {
  [".build"] = true,
  [".git"] = true,
  [".swiftpm"] = true,
  ["Carthage"] = true,
  ["DerivedData"] = true,
  ["Pods"] = true,
  ["build"] = true,
  ["node_modules"] = true,
  ["vendor"] = true,
  ["xcuserdata"] = true,
}

local function root_for_buffer(bufnr)
  local filename = vim.api.nvim_buf_get_name(bufnr or 0)
  if filename == "" then
    return vim.fn.getcwd()
  end
  return vim.fs.root(filename, project_markers) or vim.fn.getcwd()
end

local function relative_path(root, filename)
  local prefix = root .. "/"
  if vim.startswith(filename, prefix) then
    return filename:sub(#prefix + 1)
  end
  return filename
end

local function contains_swift_source(path)
  return #vim.fs.find(function(name)
    return name:match("%.swift$") ~= nil
  end, { path = path, type = "file", limit = 1 }) > 0
end

local function swift_source_paths(root)
  local paths = {}
  for name, kind in vim.fs.dir(root) do
    if kind == "file" and name:match("%.swift$") then
      table.insert(paths, name)
    elseif kind == "directory" and not ignored_source_directories[name] then
      local path = root .. "/" .. name
      if contains_swift_source(path) then
        table.insert(paths, name)
      end
    end
  end
  table.sort(paths)
  return paths
end

local function swift_filename()
  local filename = vim.api.nvim_buf_get_name(0)
  if filename == "" then
    vim.notify("The current buffer has no file", vim.log.levels.WARN)
    return nil
  end
  return filename
end

local function notify_result(label, result)
  if result.code == 0 then
    vim.notify(label .. " passed", vim.log.levels.INFO)
  else
    vim.notify(label .. " failed (exit " .. result.code .. ")", vim.log.levels.ERROR)
  end
end

local function run_project_format()
  if vim.fn.executable("swift") ~= 1 then
    vim.notify("Project formatting requires a Swift toolchain with swift format", vim.log.levels.WARN)
    return
  end
  local root = root_for_buffer(0)
  local paths = swift_source_paths(root)
  if #paths == 0 then
    vim.notify("No Swift source paths found in the current project", vim.log.levels.WARN)
    return
  end
  vim.system({
    "swift", "format", "format", "-i", "--no-color-diagnostics", "-r",
    unpack(paths),
  }, { cwd = root }, function(result)
    vim.schedule(function()
      notify_result("Project Swift format", result)
      if result.code == 0 then
        vim.cmd("checktime")
      end
    end)
  end)
end

local function parse_diagnostics(output)
  local items = {}
  for line in vim.gsplit(output or "", "\n", { plain = true, trimempty = true }) do
    local filename, lnum, col, severity, message = line:match("^(.-):(%d+):(%d+):%s*(%w+):%s*(.*)$")
    if filename and lnum and col and message then
      table.insert(items, {
        filename = filename,
        lnum = tonumber(lnum),
        col = tonumber(col),
        type = severity:sub(1, 1):upper(),
        text = message,
      })
    end
  end
  return items
end

local function run_lint_commands(root, swift_format_args, swiftlint_args, on_done)
  if vim.fn.executable("swift") ~= 1 or vim.fn.executable("swiftlint") ~= 1 then
    vim.notify("Project linting requires swift format and swiftlint on PATH", vim.log.levels.WARN)
    return
  end
  local commands = {
    { "swift", "format", "lint", "--no-color-diagnostics", unpack(swift_format_args) },
    { "swiftlint", "lint", "--strict", "--quiet", "--config", ".swiftlint.yml", unpack(swiftlint_args) },
  }
  local output = {}
  local index = 1

  local function next_command()
    if index > #commands then
      on_done(table.concat(output, "\n"))
      return
    end

    local command = commands[index]
    index = index + 1
    vim.system(command, { cwd = root, text = true }, function(result)
      table.insert(output, result.stdout or "")
      table.insert(output, result.stderr or "")
      next_command()
    end)
  end

  next_command()
end

local function show_lint_output(output, root, label)
  local items = parse_diagnostics(output)
  for _, item in ipairs(items) do
    if not vim.startswith(item.filename, "/") then
      item.filename = root .. "/" .. item.filename
    end
  end
  vim.fn.setqflist({}, " ", { title = label, items = items })
  if #items > 0 then
    vim.cmd("copen")
    vim.notify(label .. ": " .. #items .. " issue(s)", vim.log.levels.WARN)
  else
    vim.cmd("cclose")
    vim.notify(label .. " passed", vim.log.levels.INFO)
  end
end

local function run_current_lint()
  local filename = swift_filename()
  if not filename then
    return
  end
  local root = root_for_buffer(0)
  local relative = relative_path(root, filename)
  run_lint_commands(root, { relative }, { relative }, function(output)
    vim.schedule(function()
      show_lint_output(output, root, "Project lint")
    end)
  end)
end

local function run_project_lint()
  local root = root_for_buffer(0)
  local paths = swift_source_paths(root)
  if #paths == 0 then
    vim.notify("No Swift source paths found in the current project", vim.log.levels.WARN)
    return
  end
  run_lint_commands(root, { "-r", unpack(paths) }, {}, function(output)
    vim.schedule(function()
      show_lint_output(output, root, "Project lint")
    end)
  end)
end

vim.api.nvim_create_user_command("ProjectFormat", run_project_format, {
  desc = "Format the current project's Swift sources with Apple's swift format",
})
vim.api.nvim_create_user_command("ProjectLintFile", run_current_lint, {
  desc = "Lint the current Swift file with swift format and SwiftLint",
})
vim.api.nvim_create_user_command("ProjectLint", run_project_lint, {
  desc = "Lint the current project's Swift sources with swift format and SwiftLint",
})

vim.keymap.set("n", "<leader>ml", "<cmd>ProjectLintFile<cr>", { silent = true, desc = "Lint current Swift file" })
