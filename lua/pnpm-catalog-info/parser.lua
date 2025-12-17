local state = require("pnpm-catalog-info.state")
local config = require("pnpm-catalog-info.config")

local M = {}

local function clean_version(version)
  if version == nil then return nil end
  return version:gsub("^[%^~>=<]+", ""):gsub("[\"']", ""):gsub("^%s*(.-)%s*$", "%1")
end

M.parse_buffer = function()
  local lines = state.buffer.lines
  if lines == nil or #lines == 0 then return end

  state.dependencies.installed = {}

  local current_section = nil
  local current_catalog_name = nil

  for line_num, line in ipairs(lines) do
    if line:match("^%s*$") or line:match(config.PATTERNS.comment) then
      goto continue
    end

    if line:match(config.PATTERNS.catalog_section) then
      current_section = "catalog"
      current_catalog_name = "default"
      goto continue
    end

    if line:match(config.PATTERNS.catalogs_section) then
      current_section = "catalogs"
      current_catalog_name = nil
      goto continue
    end

    if current_section == "catalogs" then
      local named_catalog = line:match(config.PATTERNS.named_catalog)
      if named_catalog then
        current_catalog_name = named_catalog
        goto continue
      end
    end

    if line:match(config.PATTERNS.top_level) and not line:match("^catalog") then
      current_section = nil
      current_catalog_name = nil
      goto continue
    end

    if current_section and current_catalog_name then
      local pkg_name, version

      if current_section == "catalog" then
        pkg_name, version = line:match(config.PATTERNS.dependency_default)
      elseif current_section == "catalogs" then
        pkg_name, version = line:match(config.PATTERNS.dependency_named)
      end

      if pkg_name and version then
        state.dependencies.installed[pkg_name] = {
          version = version,
          clean_version = clean_version(version),
          line = line_num,
          catalog = current_catalog_name,
        }
      end
    end

    ::continue::
  end

  state.is_loaded = true
end

M.get_dependency_at_line = function(line_num)
  for pkg_name, dep_info in pairs(state.dependencies.installed) do
    if dep_info.line == line_num then
      return pkg_name, dep_info
    end
  end
  return nil, nil
end

return M
