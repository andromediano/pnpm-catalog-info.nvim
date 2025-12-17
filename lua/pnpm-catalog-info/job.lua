local function validate_package_name(pkg_name)
  if not pkg_name or pkg_name == "" then
    return false
  end
  -- Allow: alphanumeric, @, /, -, _, .
  -- Disallow: shell metacharacters like ; | & $ ` etc.
  if pkg_name:match("[^%w@/%-_%.%^~]") then
    return false
  end
  return true
end

return function(props)
  local value = ""
  local job_id = nil
  local timeout_timer = nil
  local completed = false

  local function cleanup()
    if timeout_timer then
      vim.fn.timer_stop(timeout_timer)
      timeout_timer = nil
    end
  end

  local function on_error()
    if completed then return end
    completed = true
    cleanup()
    if props.on_error then
      props.on_error()
    end
  end

  local function on_timeout()
    if completed then return end
    completed = true
    cleanup()
    if job_id then
      vim.fn.jobstop(job_id)
    end
    if props.on_error then
      props.on_error()
    end
  end

  -- Validate package name if provided
  if props.pkg_name and not validate_package_name(props.pkg_name) then
    vim.schedule(function()
      vim.notify("Invalid package name: " .. tostring(props.pkg_name), vim.log.levels.WARN)
    end)
    on_error()
    return
  end

  local cwd = props.cwd or vim.fn.getcwd()
  local file_path = vim.fn.expand("%:p")
  if file_path:match("pnpm%-workspace%.ya?ml$") then
    cwd = vim.fn.fnamemodify(file_path, ":h")
  end

  -- Set timeout (default 10 seconds)
  local timeout_ms = props.timeout or 10000
  timeout_timer = vim.fn.timer_start(timeout_ms, function()
    vim.schedule(on_timeout)
  end)

  job_id = vim.fn.jobstart(props.command, {
    cwd = cwd,
    on_exit = function(_, exit_code)
      if completed then return end
      completed = true
      cleanup()

      vim.schedule(function()
        if exit_code ~= 0 then
          if props.on_error then
            props.on_error()
          end
          return
        end

        if props.json then
          local ok, json_value = pcall(vim.json.decode, value)
          if ok then
            props.on_success(json_value)
            return
          end
          if props.on_error then
            props.on_error()
          end
        else
          props.on_success(value)
        end
      end)
    end,
    on_stdout = function(_, stdout)
      value = value .. table.concat(stdout)
    end,
  })
end
