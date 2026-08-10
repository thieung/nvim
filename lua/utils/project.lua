local M = {}

local config_filename = ".nvim-config.lua"

local function scan_directory(directory)
  local files = {}
  for _, path in ipairs(vim.fn.glob(directory .. "/*.lua", false, true)) do
    files[#files + 1] = vim.fn.fnamemodify(path, ":t:r")
  end
  table.sort(files)
  return files
end

local function to_set(items)
  local set = {}
  for _, item in ipairs(items) do
    set[item] = true
  end
  return set
end

local available_plugins = scan_directory(vim.fn.stdpath "config" .. "/lua/plugins/extra")
local available_lsp = scan_directory(vim.fn.stdpath "config" .. "/lsp")
local plugin_allowlist = to_set(available_plugins)
local lsp_allowlist = to_set(available_lsp)

local function validate_names(items, allowlist, label)
  if type(items) ~= "table" then
    return {}
  end

  local selected = {}
  local rejected = {}
  local seen = {}

  for _, item in ipairs(items) do
    if type(item) == "string" and item ~= "" and not seen[item] then
      seen[item] = true
      if allowlist[item] then
        selected[#selected + 1] = item
      else
        rejected[#rejected + 1] = item
      end
    end
  end

  if #rejected > 0 then
    vim.notify(
      ("Ignoring unknown %s: %s"):format(label, table.concat(rejected, ", ")),
      vim.log.levels.WARN
    )
  end

  return selected
end

function M.filter_available_plugins(items)
  return validate_names(items, plugin_allowlist, "plugins")
end

function M.filter_available_lsp(items)
  return validate_names(items, lsp_allowlist, "LSP servers")
end

---@param path? string
---@return boolean loaded
function M.load(path)
  path = path or vim.fs.joinpath(vim.fn.getcwd(), config_filename)
  if not vim.uv.fs_stat(path) then
    return false
  end

  local read_ok, contents = pcall(vim.secure.read, path)
  if not read_ok then
    vim.notify(("Failed to read project settings %s: %s"):format(path, contents), vim.log.levels.ERROR)
    return false
  end
  if type(contents) ~= "string" then
    return false
  end

  local chunk, compile_error = load(contents, "@" .. path, "t", _G)
  if not chunk then
    vim.notify(("Failed to compile project settings %s: %s"):format(path, compile_error), vim.log.levels.ERROR)
    return false
  end

  local run_ok, runtime_error = xpcall(chunk, debug.traceback)
  if not run_ok then
    vim.notify(("Failed to execute project settings %s:\n%s"):format(path, runtime_error), vim.log.levels.ERROR)
    return false
  end

  return true
end

local function open_floating_help(text, opts)
  local lines = vim.split(text, "\n", { plain = true })
  local width_ratio = (opts and opts.width) or 0.6
  local height_ratio = (opts and opts.height) or 0.6
  local width = math.min(math.max(1, vim.o.columns - 4), math.max(20, math.floor(vim.o.columns * width_ratio)))
  local height = math.min(math.max(1, vim.o.lines - 4), math.max(8, math.floor(vim.o.lines * height_ratio)))
  local row = math.max(0, math.floor((vim.o.lines - height) / 2))
  local col = math.max(0, math.floor((vim.o.columns - width) / 2))

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "markdown"

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = row,
    col = col,
    style = "minimal",
    border = "rounded",
  })

  vim.wo[win].wrap = false
  vim.wo[win].spell = false
  vim.wo[win].signcolumn = "yes"
  vim.wo[win].statuscolumn = " "
  vim.wo[win].conceallevel = 3

  vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf, silent = true, nowait = true })
end

local function show_help()
  local lines = {
    "Setup plugins and LSP servers for project-specific settings.",
    "",
    "Available plugins:",
  }

  for _, plugin in ipairs(available_plugins) do
    lines[#lines + 1] = "  - " .. plugin
  end

  lines[#lines + 1] = ""
  lines[#lines + 1] = "Available LSP servers:"
  for _, lsp in ipairs(available_lsp) do
    lines[#lines + 1] = "  - " .. lsp
  end

  vim.list_extend(lines, {
    "",
    "Example .nvim-config.lua:",
    "",
    "```lua",
    'vim.g.lsp_typescript_server = "vtsls"',
    'vim.g.lsp_python_server = "basedpyright"',
    "",
    "-- Optional override; default JS lint is nearest biome > oxlint > eslint.",
    '-- vim.g.lsp_js_linter = "biome"',
    "",
    "vim.g.lsp_on_demands = {",
    '  "oxlint",',
    "}",
    "",
    "vim.g.enable_extra_plugins = {",
    '  "no-neck-pain",',
    "}",
    "```",
    "",
    "Review the file, then run :trust while it is open.",
  })

  open_floating_help(table.concat(lines, "\n"), { width = 0.6, height = 0.6 })
end

local function parse_input(input, allowlist, label)
  local items = {}
  for item in (input or ""):gmatch "([^,]+)" do
    local trimmed = vim.trim(item)
    if trimmed ~= "" then
      items[#items + 1] = trimmed
    end
  end
  return validate_names(items, allowlist, label)
end

local function append_setting(lines, name, values)
  lines[#lines + 1] = "vim.g." .. name .. " = {"
  for _, value in ipairs(values) do
    lines[#lines + 1] = ("  %q,"):format(value)
  end
  lines[#lines + 1] = "}"
end

local function build_config(selected_plugins, selected_lsp)
  local lines = {
    "-- Project-specific Neovim configuration",
    "",
    '-- TypeScript LSP: "vtsls" (default) or legacy "ts_ls".',
    'vim.g.lsp_typescript_server = "vtsls"',
    "",
    '-- Python type checker: "basedpyright" (default) or "ty".',
    'vim.g.lsp_python_server = "basedpyright"',
    "",
    "-- Optional JS lint override; omit for nearest biome > oxlint > eslint.",
    '-- vim.g.lsp_js_linter = "biome"',
    "",
    "-- Enable additional LSP servers.",
  }

  append_setting(lines, "lsp_on_demands", selected_lsp)
  lines[#lines + 1] = ""
  lines[#lines + 1] = "-- Enable optional plugins."
  append_setting(lines, "enable_extra_plugins", selected_plugins)
  lines[#lines + 1] = ""
  lines[#lines + 1] = "-- Add other project-specific settings below."
  lines[#lines + 1] = "-- vim.opt.tabstop = 2"
  lines[#lines + 1] = "-- vim.opt.shiftwidth = 2"

  return table.concat(lines, "\n") .. "\n"
end

local function write_atomic(path, contents)
  if vim.uv.fs_stat(path) then
    return nil, "file already exists"
  end

  local temporary = ("%s.tmp.%d.%s"):format(path, vim.uv.os_getpid(), vim.uv.hrtime())
  local fd, open_error = vim.uv.fs_open(temporary, "w", 420)
  if not fd then
    return nil, open_error
  end

  local offset = 0
  local write_error
  while offset < #contents do
    local written, err = vim.uv.fs_write(fd, contents:sub(offset + 1), offset)
    if not written or written == 0 then
      write_error = err or "short write"
      break
    end
    offset = offset + written
  end

  local close_ok, close_error = vim.uv.fs_close(fd)
  if write_error or not close_ok then
    pcall(vim.uv.fs_unlink, temporary)
    return nil, write_error or close_error
  end

  if vim.uv.fs_stat(path) then
    pcall(vim.uv.fs_unlink, temporary)
    return nil, "file was created concurrently"
  end

  local renamed, rename_error = vim.uv.fs_rename(temporary, path)
  if not renamed then
    pcall(vim.uv.fs_unlink, temporary)
    return nil, rename_error
  end

  return true
end

local function open_for_review(path, message)
  vim.cmd.edit(vim.fn.fnameescape(path))
  vim.notify(message, vim.log.levels.INFO)
end

local function create_nvim_config()
  local path = vim.fs.joinpath(vim.fn.getcwd(), config_filename)
  if vim.uv.fs_stat(path) then
    open_for_review(path, config_filename .. " already exists. Review it, then run :trust if needed.")
    return
  end

  vim.ui.input({
    prompt = "Enter plugins to enable (comma-separated): ",
    default = "no-neck-pain",
  }, function(plugin_input)
    if plugin_input == nil then
      return
    end
    local selected_plugins = parse_input(plugin_input, plugin_allowlist, "plugins")

    vim.ui.input({
      prompt = "Enter additional LSP servers (comma-separated): ",
      default = "",
    }, function(lsp_input)
      if lsp_input == nil then
        return
      end
      local selected_lsp = parse_input(lsp_input, lsp_allowlist, "LSP servers")
      local written, write_error = write_atomic(path, build_config(selected_plugins, selected_lsp))
      if not written then
        vim.notify(("Failed to create %s: %s"):format(config_filename, write_error), vim.log.levels.ERROR)
        return
      end

      open_for_review(path, "Created " .. config_filename .. ". Review it, then run :trust to enable it.")
    end)
  end)
end

function M.setup()
  vim.api.nvim_create_user_command("ProjectSettings", create_nvim_config, {
    desc = "Create a reviewed project configuration",
  })

  vim.api.nvim_create_user_command("ProjectSettingsHelp", show_help, {
    desc = "Show available project plugins and LSP servers",
  })
end

return M
