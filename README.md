# pnpm-catalog-info.nvim

Display version information for [pnpm workspace catalog](https://pnpm.io/catalogs) dependencies directly in Neovim.

## Features

- Display latest version info as virtual text in `pnpm-workspace.yaml` / `pnpm-workspace.yml`
- Highlight outdated dependencies
- Update dependencies to latest version
- Change dependency to specific version
- Support for both default `catalog:` and named `catalogs:` sections
- **Zero dependencies** - uses only Neovim built-in APIs

## Requirements

- Neovim >= 0.9.0
- [npm](https://www.npmjs.com/) (for version lookups)

## Installation

### [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
    "andromediano/pnpm-catalog-info.nvim",
    ft = { "yaml" },
    config = function()
        require("pnpm-catalog-info").setup()
    end,
}
```

### [packer.nvim](https://github.com/wbthomason/packer.nvim)

```lua
use {
    "andromediano/pnpm-catalog-info.nvim",
    config = function()
        require("pnpm-catalog-info").setup()
    end,
}
```

### [vim-plug](https://github.com/junegunn/vim-plug)

```vim
Plug 'andromediano/pnpm-catalog-info.nvim'

lua require("pnpm-catalog-info").setup()
```

## Configuration

```lua
require("pnpm-catalog-info").setup({
    -- Automatically show version info when opening pnpm-workspace.yaml
    autostart = true,

    -- Hide virtual text for up-to-date dependencies
    hide_up_to_date = false,

    -- Hide unstable versions (alpha, beta, rc, canary) from version select
    hide_unstable_versions = false,

    -- Highlight colors
    highlights = {
        up_to_date = { fg = "#3C4048" },
        outdated = { fg = "#d19a66" },
    },

    -- Icons displayed before version text
    icons = {
        up_to_date = "|  ",
        outdated = "|  ",
    },
})
```

## Usage

### Automatic

When `autostart = true` (default), version information is automatically displayed when you open a `pnpm-workspace.yaml` or `pnpm-workspace.yml` file.

### Keymaps

```lua
local pnpm = require("pnpm-catalog-info")

vim.keymap.set("n", "<leader>pt", pnpm.toggle, { desc = "Toggle catalog versions" })
vim.keymap.set("n", "<leader>pu", pnpm.update, { desc = "Update dependency" })
vim.keymap.set("n", "<leader>pc", pnpm.change_version, { desc = "Change version" })
```

## Commands

| Command | Description |
|---------|-------------|
| `:PnpmCatalogToggle` | Toggle version info display |
| `:PnpmCatalogUpdate` | Update dependency at cursor to latest |
| `:PnpmCatalogChangeVersion` | Change dependency version |

## API

```lua
local pnpm = require("pnpm-catalog-info")

-- Setup with options
pnpm.setup(opts)

-- Show version info
pnpm.show()

-- Hide version info
pnpm.hide()

-- Toggle version info display
pnpm.toggle()

-- Update dependency at cursor to latest version
pnpm.update()

-- Change version of dependency at cursor
pnpm.change_version()
```

## Highlight Groups

| Group | Default | Description |
|-------|---------|-------------|
| `PnpmCatalogUpToDate` | `#3C4048` | Up-to-date dependencies |
| `PnpmCatalogOutdated` | `#d19a66` | Outdated dependencies |

## Supported Catalog Format

```yaml
# Default catalog
catalog:
  react: ^18.3.1
  typescript: ^5.0.0

# Named catalogs
catalogs:
  react16:
    react: ^16.7.0
    react-dom: ^16.7.0
  react18:
    react: ^18.3.1
    react-dom: ^18.3.1
```

## Related

- [package-info.nvim](https://github.com/vuki656/package-info.nvim) - Shows version info in `package.json`
- [pnpm Catalogs](https://pnpm.io/catalogs) - Official pnpm documentation

## License

MIT
