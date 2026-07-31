local function git_lines(args)
  local result = vim.system({ "git", unpack(args) }, { text = true }):wait()

  if result.code ~= 0 then
    return {}
  end

  return vim.split(vim.trim(result.stdout or ""), "\n", { trimempty = true })
end

local function open_diff(args)
  vim.cmd({ cmd = "CodeDiff", args = args })
end

local function diff_entries()
  local entries = {
    { label = "Working tree", args = {} },
    { label = "Working tree against HEAD", args = { "HEAD" } },
    { label = "Staged changes", args = { "--staged" } },
  }

  local branches = git_lines({
    "for-each-ref",
    "--format=%(refname:short)",
    "refs/heads",
    "refs/remotes",
  })

  for _, branch in ipairs(branches) do
    if not branch:match("/HEAD$") then
      table.insert(entries, {
        label = "Branch: " .. branch,
        args = { branch },
      })
    end
  end

  local commits = git_lines({
    "log",
    "--format=%h%x09%s",
    "-n",
    "30",
  })

  for _, commit in ipairs(commits) do
    local hash, subject = commit:match("^(%S+)%s+(.+)$")
    if hash and subject then
      table.insert(entries, {
        label = "Commit: " .. hash .. " " .. subject,
        args = { hash },
      })
    end
  end

  return entries
end

local function open()
  vim.ui.select(diff_entries(), {
    prompt = "Git diff against",
    format_item = function(entry)
      return entry.label
    end,
  }, function(selection)
    if selection then
      open_diff(selection.args)
    end
  end)
end

return {
  open = open,
}
