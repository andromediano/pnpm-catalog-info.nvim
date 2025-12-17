local state = require("pnpm-catalog-info.state")
local config = require("pnpm-catalog-info.config")

local M = {}

local function clean_version(version)
  if version == nil then return nil end
  return version:gsub("^[%^~>=<]+", ""):gsub("[\"']", ""):gsub("^%s*(.-)%s*$", "%1")
end

local function get_dependency_from_line(line_content)
  if line_content == nil or line_content == "" then return nil end
  if line_content:match(config.PATTERNS.comment) then return nil end

  local pkg_name = line_content:match(config.PATTERNS.dependency_default)
  if not pkg_name then
    pkg_name = line_content:match(config.PATTERNS.dependency_named)
  end

  if pkg_name and state.dependencies.installed[pkg_name] then
    return pkg_name
  end
  return nil
end

M.__display_on_line = function(line_number, dependency_name)
  local installed = state.dependencies.installed[dependency_name]
  if not installed then return nil end

  local virtual_text = {
    group = config.HIGHLIGHT_GROUPS.up_to_date,
    icon = config.options.icons.up_to_date,
    version = installed.clean_version,
  }

  if config.options.hide_up_to_date then
    virtual_text.version = ""
    virtual_text.icon = ""
  end

  local outdated = state.dependencies.outdated[dependency_name]
  if outdated and outdated.latest then
    local latest_clean = clean_version(outdated.latest)
    if installed.clean_version ~= latest_clean then
      virtual_text = {
        group = config.HIGHLIGHT_GROUPS.outdated,
        icon = config.options.icons.outdated,
        version = latest_clean,
      }
    end
  end

  vim.api.nvim_buf_set_extmark(state.buffer.id, state.namespace.id, line_number - 1, 0, {
    virt_text = { { virtual_text.icon .. (virtual_text.version or ""), virtual_text.group } },
    virt_text_pos = "eol",
    priority = 200,
  })

  return virtual_text
end

M.clear = function()
  if state.buffer.id and vim.api.nvim_buf_is_valid(state.buffer.id) and state.namespace.id then
    vim.api.nvim_buf_clear_namespace(state.buffer.id, state.namespace.id, 0, -1)
  end
  state.is_virtual_text_displayed = false
end

M.display = function()
  if not state.is_loaded or not state.buffer.id then return end
  if not vim.api.nvim_buf_is_valid(state.buffer.id) then return end

  -- Always clear before display to prevent duplicates
  M.clear()

  for line_number, line_content in ipairs(state.buffer.lines) do
    local dependency_name = get_dependency_from_line(line_content)
    if dependency_name then
      M.__display_on_line(line_number, dependency_name)
    end
  end

  state.is_virtual_text_displayed = true
end

return M
