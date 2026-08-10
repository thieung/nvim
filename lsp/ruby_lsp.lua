local function add_ruby_deps_command(client, bufnr)
  pcall(vim.api.nvim_buf_del_user_command, bufnr, "ShowRubyDeps")
  vim.api.nvim_buf_create_user_command(bufnr, "ShowRubyDeps", function(opts)
    local params = vim.lsp.util.make_text_document_params()
    local show_all = opts.args == "all"

    client:request("rubyLsp/workspace/dependencies", params, function(error, result)
      if error then
        local message = type(error) == "table" and error.message or error
        vim.notify("Failed to load Ruby dependencies: " .. tostring(message), vim.log.levels.ERROR)
        return
      end
      if type(result) ~= "table" then
        vim.notify("Ruby LSP returned no dependencies", vim.log.levels.INFO)
        return
      end

      local items = {}
      for _, dependency in ipairs(result) do
        if show_all or dependency.dependency then
          items[#items + 1] = {
            text = ("%s (%s) - %s"):format(
              tostring(dependency.name or "unknown"),
              tostring(dependency.version or "unknown"),
              tostring(dependency.dependency or "direct")
            ),
            filename = dependency.path,
          }
        end
      end

      vim.fn.setqflist({}, " ", { title = "Ruby dependencies", items = items })
      if #items > 0 then
        vim.cmd "copen"
      else
        vim.notify("No Ruby dependencies matched", vim.log.levels.INFO)
      end
    end, bufnr)
  end, {
    nargs = "?",
    desc = "Show Ruby LSP workspace dependencies",
    complete = function()
      return { "all" }
    end,
  })
end

return {
  cmd = { "ruby-lsp" },
  filetypes = { "ruby", "eruby" },
  root_markers = { "Gemfile", ".ruby-version", ".git" },
  init_options = {
    formatter = "none",
  },
  on_attach = function(client, bufnr)
    add_ruby_deps_command(client, bufnr)
  end,
}
