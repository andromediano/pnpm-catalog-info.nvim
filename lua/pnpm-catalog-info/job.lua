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

  local function on_error()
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

  vim.fn.jobstart(props.command, {
    cwd = cwd,
    on_exit = function(_, exit_code)
      vim.schedule(function()
        if exit_code ~= 0 then
          if props.ignore_error then
            -- Even with ignore_error, call on_error to handle callback
            on_error()
          else
            on_error()
          end
          return
        end

        if props.json then
          local ok, json_value = pcall(vim.json.decode, value)
          if ok then
            props.on_success(json_value)
            return
          end
          on_error()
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
