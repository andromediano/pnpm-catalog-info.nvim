local state = require("pnpm-catalog-info.state")

local M = {}

-- Debounce timer for TextChanged
M.debounce_timer = nil

M.HIGHLIGHT_GROUPS = {
  up_to_date = "PnpmCatalogUpToDate",
  outdated = "PnpmCatalogOutdated",
}

M.PATTERNS = {
  catalog_section = "^catalog:%s*$",
  catalogs_section = "^catalogs:%s*$",
  named_catalog = "^  ([%w%-_]+):%s*$",
  -- Support: package, @scope/package, "@types/node", '@org/pkg-name'
  dependency_default = "^  [\"']?(@?[%w%-_%.]+/?[%w%-_%.]*)[\"']?:[ \t]*[\"']?([^\"'%s#]+)[\"']?",
  dependency_named = "^    [\"']?(@?[%w%-_%.]+/?[%w%-_%.]*)[\"']?:[ \t]*[\"']?([^\"'%s#]+)[\"']?",
  comment = "^%s*#",
  top_level = "^([%w%-_]+):",
}

M.__DEFAULT_OPTIONS = {
  autostart = true,
  hide_up_to_date = false,
  hide_unstable_versions = false,
  highlights = {
    up_to_date = { fg = "#808080" },
    -- outdated = { fg = "#C47BE4" },
    outdated = { fg = "#00ffff" },
  },
  icons = {
    up_to_date = "| ✓ ",
    outdated = "| ↻ ",
  },
}

M.options = {}

M.__register_highlight_groups = function()
  vim.api.nvim_set_hl(0, M.HIGHLIGHT_GROUPS.up_to_date, M.options.highlights.up_to_date)
  vim.api.nvim_set_hl(0, M.HIGHLIGHT_GROUPS.outdated, M.options.highlights.outdated)
end

M.__register_commands = function()
  vim.api.nvim_create_user_command("PnpmCatalogToggle", function()
    require("pnpm-catalog-info").toggle()
  end, { desc = "Toggle pnpm catalog version info" })

  vim.api.nvim_create_user_command("PnpmCatalogUpdate", function()
    require("pnpm-catalog-info").update()
  end, { desc = "Update dependency at cursor" })

  vim.api.nvim_create_user_command("PnpmCatalogChangeVersion", function()
    require("pnpm-catalog-info").change_version()
  end, { desc = "Change dependency version" })
end

M.is_pnpm_workspace = function()
  local filename = vim.fn.expand("%:t")
  return filename == "pnpm-workspace.yaml" or filename == "pnpm-workspace.yml"
end

M.__register_autocmds = function()
  local group = vim.api.nvim_create_augroup("PnpmCatalogInfo", { clear = true })
  local pattern = { "pnpm-workspace.yaml", "pnpm-workspace.yml" }

  vim.api.nvim_create_autocmd("BufEnter", {
    group = group,
    pattern = pattern,
    callback = function()
      if M.options.autostart then
        vim.defer_fn(function()
          require("pnpm-catalog-info").show()
        end, 100)
      end
    end,
  })

  vim.api.nvim_create_autocmd("BufLeave", {
    group = group,
    pattern = pattern,
    callback = function()
      require("pnpm-catalog-info").hide()
    end,
  })

  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = group,
    pattern = pattern,
    callback = function()
      if state.is_virtual_text_displayed then
        -- Cancel previous timer if exists (debounce)
        if M.debounce_timer then
          vim.fn.timer_stop(M.debounce_timer)
        end
        M.debounce_timer = vim.fn.timer_start(300, function()
          M.debounce_timer = nil
          vim.schedule(function()
            if not state.buffer.id or not vim.api.nvim_buf_is_valid(state.buffer.id) then
              return
            end
            local parser = require("pnpm-catalog-info.parser")
            local virtual_text = require("pnpm-catalog-info.virtual_text")
            state.buffer.lines = vim.api.nvim_buf_get_lines(state.buffer.id, 0, -1, false)
            parser.parse_buffer()
            virtual_text.display()
          end)
        end)
      end
    end,
  })
end

M.setup = function(user_options)
  M.options = vim.tbl_deep_extend("force", M.__DEFAULT_OPTIONS, user_options or {})
  state.namespace.create()
  M.__register_highlight_groups()
  M.__register_commands()
  M.__register_autocmds()
end

return M
