-- Enable ESLint LSP + eslint_d linter for JavaScript/TypeScript/web projects.
--
-- Enable by adding "nvim-eslint" to vim.g.enable_extra_plugins in .nvim-config.lua:
--   vim.g.enable_extra_plugins = {
--     "nvim-eslint",
--   }
--
-- Requires:
--   npm i -g vscode-langservers-extracted  (ESLint LSP)
--   npm i -g eslint_d                      (faster linter for nvim-lint)

local eslint_filetypes = {
  "javascript",
  "javascriptreact",
  "javascript.jsx",
  "typescript",
  "typescriptreact",
  "typescript.tsx",
  "vue",
  "svelte",
  "astro",
}

return {
  -- Extend nvim-lint to add eslint_d for JS/TS/web files.
  {
    "mfussenegger/nvim-lint",
    optional = true,
    opts = function(_, opts)
      opts.linters_by_ft = opts.linters_by_ft or {}
      opts.linters = opts.linters or {}
      opts.linters.eslint_d = {
        args = {
          "--no-warn-ignored",
          "--format",
          "json",
          "--stdin",
          "--stdin-filename",
          function()
            return vim.api.nvim_buf_get_name(0)
          end,
        },
      }

      for _, ft in ipairs(eslint_filetypes) do
        local current = opts.linters_by_ft[ft] or {}
        if not vim.tbl_contains(current, "eslint_d") then
          table.insert(current, "eslint_d")
        end
        opts.linters_by_ft[ft] = current
      end
    end,
  },
  -- Enable ESLint LSP server.
  {
    "folke/which-key.nvim",
    optional = true,
    init = function()
      vim.lsp.enable "eslint"
    end,
  },
}
