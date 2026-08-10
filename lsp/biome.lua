local Lsp = require "utils.lsp"

local function run_biome(bufnr, unsafe)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end

  local file = vim.api.nvim_buf_get_name(bufnr)
  if file == "" then
    vim.notify("Biome fix requires a saved file", vim.log.levels.WARN)
    return
  end
  if vim.bo[bufnr].modified then
    vim.notify("Save the buffer before running Biome fix", vim.log.levels.WARN)
    return
  end

  local command = { "biome", "lint", "--write" }
  if unsafe then
    command[#command + 1] = "--unsafe"
  end
  command[#command + 1] = file

  local started, start_error = pcall(vim.system, command, { text = true }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        local detail = vim.trim(result.stderr or "")
        if detail == "" then
          detail = vim.trim(result.stdout or "")
        end
        if detail == "" then
          detail = "exit code " .. tostring(result.code)
        end
        vim.notify("Biome fix failed: " .. detail, vim.log.levels.ERROR)
        return
      end

      if vim.api.nvim_buf_is_valid(bufnr) then
        pcall(vim.api.nvim_buf_call, bufnr, function()
          vim.cmd "checktime"
        end)
      end
    end)
  end)

  if not started then
    vim.notify("Failed to start Biome: " .. tostring(start_error), vim.log.levels.ERROR)
  end
end

return {
  cmd = { "biome", "lsp-proxy" },
  -- Shared LSP keymaps come from global LspAttach; only Biome-specific maps live here.
  on_attach = function(_, bufnr)
    vim.keymap.set("n", "<leader>cb", function()
      run_biome(bufnr, false)
    end, { buffer = bufnr, silent = true, desc = "Biome: Fix" })

    vim.keymap.set("n", "<leader>cB", function()
      run_biome(bufnr, true)
    end, { buffer = bufnr, silent = true, desc = "Biome: Fix unsafe" })
  end,
  filetypes = {
    "astro",
    "css",
    "graphql",
    "javascript",
    "javascriptreact",
    "json",
    "jsonc",
    "svelte",
    "typescript",
    "typescriptreact",
    "vue",
  },
  root_markers = Lsp.biome_root_markers,
}
