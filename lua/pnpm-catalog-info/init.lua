local state = require("pnpm-catalog-info.state")
local config = require("pnpm-catalog-info.config")
local parser = require("pnpm-catalog-info.parser")
local virtual_text = require("pnpm-catalog-info.virtual_text")
local job = require("pnpm-catalog-info.job")

local M = {}

local function clean_version(version)
  if version == nil then return nil end
  return version:gsub("^[%^~>=<]+", ""):gsub("[\"']", ""):gsub("^%s*(.-)%s*$", "%1")
end

local function fetch_latest_version(pkg_name, callback)
  job({
    command = "npm view " .. pkg_name .. " version 2>/dev/null",
    pkg_name = pkg_name,
    ignore_error = true,
    on_success = function(result)
      local version = result:gsub("%s+", "")
      callback(version ~= "" and clean_version(version) or nil)
    end,
    on_error = function()
      callback(nil)
    end,
  })
end

local function fetch_all_versions(packages, on_complete)
  local total = #packages
  local completed = 0
  local is_done = false
  local global_timeout_timer = nil

  local function finish()
    if is_done then return end
    is_done = true
    if global_timeout_timer then
      vim.fn.timer_stop(global_timeout_timer)
      global_timeout_timer = nil
    end
    on_complete()
  end

  if total == 0 then
    finish()
    return
  end

  -- Global timeout: 30 seconds for all packages
  global_timeout_timer = vim.fn.timer_start(30000, function()
    vim.schedule(finish)
  end)

  for _, pkg_name in ipairs(packages) do
    fetch_latest_version(pkg_name, function(latest)
      if is_done then return end
      if latest then
        state.dependencies.outdated[pkg_name] = { latest = latest }
      end
      completed = completed + 1
      if completed == total then
        finish()
      end
    end)
  end
end

local function fetch_versions_list(pkg_name, callback)
  job({
    command = "npm view " .. pkg_name .. " versions --json 2>/dev/null",
    pkg_name = pkg_name,
    json = true,
    ignore_error = true,
    on_success = function(versions)
      if type(versions) == "table" then
        callback(versions)
      elseif type(versions) == "string" then
        callback({ versions })
      else
        callback({})
      end
    end,
    on_error = function()
      callback({})
    end,
  })
end

local function update_version_in_buffer(pkg_name, new_version)
  local dep_info = state.dependencies.installed[pkg_name]
  if not dep_info then return false end

  if not state.buffer.id or not vim.api.nvim_buf_is_valid(state.buffer.id) then
    return false
  end

  local lines = vim.api.nvim_buf_get_lines(state.buffer.id, 0, -1, false)
  local line = lines[dep_info.line]
  if not line then return false end

  local prefix = dep_info.version:match("^([%^~>=<]+)") or "^"
  local indent = line:match("^(%s*)")

  -- Extract quote style for package name and version from original line
  local pkg_quote = line:match("^%s*([\"'])") or ""
  local ver_quote = line:match(":%s*([\"'])") or ""

  local new_line = indent .. pkg_quote .. pkg_name .. pkg_quote .. ": " .. ver_quote .. prefix .. new_version .. ver_quote

  vim.api.nvim_buf_set_lines(state.buffer.id, dep_info.line - 1, dep_info.line, false, { new_line })
  return true
end

M.setup = function(options)
  config.setup(options)
end

M.show = function(options)
  options = options or {}

  if not config.is_pnpm_workspace() then return end

  if not options.force and state.last_run.should_skip() and state.is_loaded then
    virtual_text.display()
    return
  end

  -- Cancel any pending debounce timer to prevent double display
  if config.debounce_timer then
    vim.fn.timer_stop(config.debounce_timer)
    config.debounce_timer = nil
  end

  state.reset()
  state.buffer.save()
  state.buffer.lines = vim.api.nvim_buf_get_lines(state.buffer.id, 0, -1, false)

  if #state.buffer.lines == 0 then return end

  parser.parse_buffer()

  local packages = vim.tbl_keys(state.dependencies.installed)
  if #packages == 0 then return end

  state.is_loading = true
  vim.notify("Fetching versions...", vim.log.levels.INFO)

  fetch_all_versions(packages, function()
    state.is_loading = false
    state.is_loaded = true
    state.last_run.update()
    virtual_text.display()
    vim.notify("Version check complete", vim.log.levels.INFO)
  end)
end

M.hide = function()
  virtual_text.clear()
end

M.toggle = function()
  if state.is_virtual_text_displayed then
    M.hide()
  else
    M.show()
  end
end

M.update = function()
  if not config.is_pnpm_workspace() or not state.is_loaded then return end

  local line_num = vim.fn.line(".")
  local pkg_name, dep_info = parser.get_dependency_at_line(line_num)

  if not pkg_name then
    vim.notify("No dependency at cursor", vim.log.levels.WARN)
    return
  end

  local outdated = state.dependencies.outdated[pkg_name]
  if not outdated or not outdated.latest then
    vim.notify("No version info for " .. pkg_name, vim.log.levels.WARN)
    return
  end

  if dep_info.clean_version == outdated.latest then
    vim.notify(pkg_name .. " is already up to date", vim.log.levels.INFO)
    return
  end

  vim.ui.select({ "Yes", "No" }, {
    prompt = string.format("Update %s: %s → %s?", pkg_name, dep_info.clean_version, outdated.latest),
  }, function(choice)
    if choice == "Yes" then
      if update_version_in_buffer(pkg_name, outdated.latest) then
        vim.notify("Updated " .. pkg_name .. " to " .. outdated.latest, vim.log.levels.INFO)
        M.show({ force = true })
      end
    end
  end)
end

M.change_version = function()
  if not config.is_pnpm_workspace() or not state.is_loaded then return end

  local line_num = vim.fn.line(".")
  local pkg_name, _ = parser.get_dependency_at_line(line_num)

  if not pkg_name then
    vim.notify("No dependency at cursor", vim.log.levels.WARN)
    return
  end

  vim.notify("Fetching versions for " .. pkg_name .. "...", vim.log.levels.INFO)

  fetch_versions_list(pkg_name, function(versions)
    if #versions == 0 then
      vim.notify("No versions found", vim.log.levels.ERROR)
      return
    end

    if config.options.hide_unstable_versions then
      local filtered = {}
      for _, v in ipairs(versions) do
        if not v:match("%-") then
          table.insert(filtered, v)
        end
      end
      versions = filtered
    end

    local reversed = {}
    for i = #versions, 1, -1 do
      table.insert(reversed, versions[i])
    end

    vim.ui.select(reversed, {
      prompt = "Select version for " .. pkg_name,
    }, function(choice)
      if choice then
        if update_version_in_buffer(pkg_name, choice) then
          vim.notify("Changed " .. pkg_name .. " to " .. choice, vim.log.levels.INFO)
          M.show({ force = true })
        end
      end
    end)
  end)
end

return M
