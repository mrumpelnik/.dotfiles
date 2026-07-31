local function xcode_scheme()
  local ok, state = pcall(require, "xcode.state")
  if ok then
    local workspace = state.get().workspace
    if workspace and workspace.scheme and workspace.scheme ~= "" then
      return workspace.scheme
    end
  end
  return ""
end

local function xcode_destination()
  local ok, state = pcall(require, "xcode.state")
  if ok then
    local workspace = state.get().workspace
    if workspace and workspace.destination and workspace.destination ~= "" then
      return workspace.destination
    end
  end
  return ""
end

local function xcode_recovery()
  local ok, state = pcall(require, "xcode.state")
  if not ok then
    return ""
  end

  local uncertain = {}
  for name, operation in pairs(state.get().operations or {}) do
    if type(operation) == "table"
      and (operation.uncertain == true or operation.phase == "uncertain")
    then
      table.insert(uncertain, {
        id = operation.id,
        name = name,
      })
    end
  end

  table.sort(uncertain, function(left, right)
    return (tonumber(left.id) or math.huge) < (tonumber(right.id) or math.huge)
  end)

  if #uncertain == 0 then
    return ""
  end
  if #uncertain == 1 then
    return "Xcode? " .. uncertain[1].name .. " #" .. tostring(uncertain[1].id or "?")
  end
  return "Xcode? " .. #uncertain .. " uncertain"
end

return {
  {
    "nvim-lualine/lualine.nvim",
    opts = {
      options = {
        theme = "auto",
        globalstatus = true,
        section_separators = { left = "", right = "" },
        component_separators = { left = "", right = "" },
      },
      sections = {
        lualine_b = {
          { "branch", icon = "" },
          "diff",
          {
            "diagnostics",
            sources = { "nvim_diagnostic" },
            symbols = { error = "E ", warn = "W ", info = "I ", hint = "H " },
          },
        },
        lualine_c = { { "filename", path = 1 } },
        lualine_x = {
          {
            xcode_recovery,
            cond = function()
              return xcode_recovery() ~= ""
            end,
          },
          {
            xcode_scheme,
            cond = function()
              return xcode_scheme() ~= ""
            end,
            icon = "",
          },
          {
            xcode_destination,
            cond = function()
              return xcode_destination() ~= ""
            end,
            icon = "",
          },
        },
      },
    },
    config = function(_, opts)
      require("lualine").setup(opts)

      local group = vim.api.nvim_create_augroup("user_xcode_lualine", { clear = true })
      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = "XcodeStateChanged",
        callback = function()
          require("lualine").refresh({ place = { "statusline" }, force = true, trigger = "autocmd" })
        end,
      })
    end,
  },
}
