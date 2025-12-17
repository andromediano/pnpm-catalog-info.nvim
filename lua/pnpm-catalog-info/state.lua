local M = {
  is_loaded = false,
  is_virtual_text_displayed = false,
  is_loading = false,
}

M.dependencies = {
  installed = {},
  outdated = {},
}

M.buffer = {
  id = nil,
  lines = {},
  save = function()
    M.buffer.id = vim.fn.bufnr()
  end,
}

M.last_run = {
  time = nil,
  update = function()
    M.last_run.time = os.time()
  end,
  should_skip = function()
    if M.last_run.time == nil then
      return false
    end
    return os.time() < M.last_run.time + 3600
  end,
}

M.namespace = {
  id = nil,
  create = function()
    M.namespace.id = vim.api.nvim_create_namespace("pnpm-catalog-info")
  end,
}

M.reset = function()
  M.is_loaded = false
  M.is_virtual_text_displayed = false
  M.is_loading = false
  M.dependencies = { installed = {}, outdated = {} }
  M.buffer.lines = {}
end

return M
