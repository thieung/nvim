if vim.fn.has "nvim-0.13" ~= 1 then
  local version = vim.version()
  vim.api.nvim_err_writeln(
    ("This configuration requires Neovim 0.13 or newer; found %d.%d.%d."):format(
      version.major,
      version.minor,
      version.patch
    )
  )
  return
end

require "config.options"

-- Project settings must load before lazy.nvim builds its plugin specs.
require("utils.project").load()

require "config.autocmds"
require "config.lazy"
require "config.keymaps"
require "config.project"

if vim.g.vscode then
  vim.api.nvim_exec_autocmds("User", { pattern = "NvimIdeKeymaps", modeline = false })
else
  local theme = require "config.theme"
  theme.setup()
  theme.apply()

  local Lsp = require "utils.lsp"
  local ts_server = Lsp.resolve_typescript_server()
  local python_server = Lsp.resolve_python_server()

  -- Enable servers only after a matching filetype is opened. JS lint is selected
  -- per buffer from the nearest project markers (biome > oxlint > eslint).
  local lsp_by_ft = {
    lua = { "lua_ls" },
    json = { "json" },
    jsonc = { "json" },
    json5 = { "json" },
    python = { python_server, "ruff" },
    ruby = { "ruby_lsp" },
    eruby = { "ruby_lsp", "tailwindcss" },
    go = { "gopls" },
    gomod = { "gopls" },
    gowork = { "gopls" },
    gotmpl = { "gopls" },
    rust = { "rust-analyzer" },
    javascript = { ts_server, "tailwindcss" },
    javascriptreact = { ts_server, "tailwindcss" },
    typescript = { ts_server, "tailwindcss" },
    typescriptreact = { ts_server, "tailwindcss" },
    astro = { "tailwindcss" },
    svelte = { "tailwindcss" },
    vue = { "tailwindcss" },
    html = { "tailwindcss" },
    css = { "tailwindcss" },
    scss = { "tailwindcss" },
    sass = { "tailwindcss" },
    less = { "tailwindcss" },
    postcss = { "tailwindcss" },
  }

  local enabled_lsp = {}
  local on_demands = Lsp.filter_known_servers(vim.g.lsp_on_demands)
  local lint_filetypes = {
    astro = true,
    javascript = true,
    javascriptreact = true,
    json = true,
    jsonc = true,
    json5 = true,
    svelte = true,
    typescript = true,
    typescriptreact = true,
    vue = true,
  }

  local function enable_lsp(servers)
    if not servers or #servers == 0 then
      return
    end

    for _, server in ipairs(servers) do
      if not enabled_lsp[server] then
        enabled_lsp[server] = true
        vim.lsp.enable(server)
      end
    end
  end

  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("my_nvim_lsp_by_ft", { clear = true }),
    callback = function(event)
      local filetype = vim.bo[event.buf].filetype
      local servers = vim.list_extend({}, lsp_by_ft[filetype] or {})

      if lint_filetypes[filetype] then
        local linter = Lsp.detect_js_linter(event.buf)
        if linter then
          table.insert(servers, linter)
        end
      end

      for _, server in ipairs(on_demands) do
        table.insert(servers, server)
      end

      enable_lsp(servers)
    end,
  })
end
