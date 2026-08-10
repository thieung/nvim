local function linter_command(lint, name)
  local config = lint.linters[name]
  if type(config) == "function" then
    config = config()
  end

  local command = config and config.cmd or name
  if type(command) == "function" then
    command = command()
  end
  if type(command) == "table" then
    command = command[1]
  end

  return type(command) == "string" and command or name
end

local function deduplicate(items)
  local result = {}
  local seen = {}
  for _, item in ipairs(items) do
    if not seen[item] then
      seen[item] = true
      result[#result + 1] = item
    end
  end
  return result
end

return {
  "mfussenegger/nvim-lint",
  event = "VeryLazy",
  opts = {
    linters_by_ft = {
      ["*"] = { "cspell", "codespell" },
      javascript = { "oxlint" },
      typescript = { "oxlint" },
      javascriptreact = { "oxlint" },
      typescriptreact = { "oxlint" },
    },
    linters = {},
  },
  config = function(_, opts)
    local lint = require "lint"
    local missing_commands = {}

    lint.linters_by_ft = opts.linters_by_ft
    for name, config in pairs(opts.linters or {}) do
      local base = lint.linters[name]
      if type(base) == "function" then
        base = base()
      end
      lint.linters[name] = vim.tbl_deep_extend("force", base or {}, config)
    end

    if lint.linters.eslint_d then
      lint.linters.eslint_d = require("lint.util").wrap(lint.linters.eslint_d, function(diagnostic)
        if diagnostic.message and diagnostic.message:find("Error: Could not find config file", 1, true) then
          return nil
        end
        return diagnostic
      end)
    end

    vim.api.nvim_create_autocmd({ "BufWritePost", "BufReadPost", "InsertLeave" }, {
      group = vim.api.nvim_create_augroup("my_nvim_lint", { clear = true }),
      callback = function()
        local names = vim.list_extend({}, lint._resolve_linter_by_ft(vim.bo.filetype))
        if #names == 0 then
          vim.list_extend(names, lint.linters_by_ft["_"] or {})
        end
        vim.list_extend(names, lint.linters_by_ft["*"] or {})

        for _, name in ipairs(deduplicate(names)) do
          local command = linter_command(lint, name)
          if vim.fn.executable(command) == 1 then
            lint.try_lint(name)
          elseif not missing_commands[command] then
            missing_commands[command] = true
            vim.notify(("Linter command %q is not available"):format(command), vim.log.levels.INFO)
          end
        end
      end,
    })
  end,
}
