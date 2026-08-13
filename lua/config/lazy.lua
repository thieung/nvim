-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath "data" .. "/lazy/lazy.nvim"
local lazyrepo = "https://github.com/folke/lazy.nvim.git"
local tracked_lockpath = vim.fs.joinpath(vim.fn.stdpath "config", "lazy-lock.json")
local lockpath = vim.fs.joinpath(vim.fn.stdpath "state", "lazy-lock.json")

local function bootstrap_error(message, detail)
  vim.api.nvim_echo({
    { message .. "\n", "ErrorMsg" },
    { detail or "", "WarningMsg" },
  }, true, {})
  os.exit(1)
end

local function run_git(args)
  local command = { "git", "-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false" }
  vim.list_extend(command, args)
  local output = vim.fn.system(command)
  return vim.v.shell_error == 0, output
end

local function read_file(path)
  local file, open_error = io.open(path, "r")
  if not file then
    bootstrap_error("Failed to read lazy.nvim lockfile:", open_error)
  end

  local contents = file:read "*a"
  file:close()
  return contents
end

local function seed_runtime_lock()
  local contents = read_file(tracked_lockpath)
  vim.fn.mkdir(vim.fs.dirname(lockpath), "p")
  local file, open_error = io.open(lockpath, "w")
  if not file then
    bootstrap_error("Failed to seed runtime lazy.nvim lockfile:", open_error)
  end
  file:write(contents)
  file:close()
  return contents
end

local function lazy_lock()
  local contents = seed_runtime_lock()
  local decoded, lock = pcall(vim.json.decode, contents)
  local entry = decoded and lock["lazy.nvim"] or nil
  if type(entry) ~= "table" or type(entry.branch) ~= "string" or type(entry.commit) ~= "string" then
    bootstrap_error("Invalid lazy.nvim lock entry:", tracked_lockpath)
  end
  if #entry.commit ~= 40 or not entry.commit:match "^%x+$" then
    bootstrap_error("Invalid lazy.nvim commit:", entry.commit)
  end

  return entry
end

local locked = lazy_lock()
if not vim.uv.fs_stat(lazypath) then
  local cloned, clone_output = run_git {
    "clone",
    "--filter=blob:none",
    "--branch=" .. locked.branch,
    lazyrepo,
    lazypath,
  }
  if not cloned then
    bootstrap_error("Failed to clone lazy.nvim:", clone_output)
  end
end

local origin_ok, origin = run_git { "-C", lazypath, "remote", "get-url", "origin" }
if not origin_ok then
  bootstrap_error("Failed to resolve lazy.nvim origin:", origin)
end
if vim.trim(origin) ~= lazyrepo then
  bootstrap_error("Refusing unexpected lazy.nvim origin:", origin)
end

local resolved, current = run_git { "-C", lazypath, "rev-parse", "HEAD" }
if not resolved then
  bootstrap_error("Failed to resolve lazy.nvim HEAD:", current)
end
if vim.trim(current) ~= locked.commit then
  local checked_out, checkout_output = run_git { "-C", lazypath, "checkout", "--detach", locked.commit }
  if not checked_out then
    bootstrap_error("Failed to restore locked lazy.nvim commit:", checkout_output)
  end
end

local clean, changes = run_git { "-C", lazypath, "status", "--porcelain", "--untracked-files=all" }
if not clean then
  bootstrap_error("Failed to inspect lazy.nvim worktree:", changes)
end
if vim.trim(changes) ~= "" then
  bootstrap_error("Refusing to load modified lazy.nvim files:", changes)
end
vim.opt.rtp:prepend(lazypath)

local specs = { { import = "plugins" }, { import = "langs" } }
local extra_plugins = require("utils.project").filter_available_plugins(vim.g.enable_extra_plugins)
for _, plugin in ipairs(extra_plugins) do
  table.insert(specs, {
    import = "plugins.extra." .. plugin,
  })
end

-- Setup lazy.nvim
require("lazy").setup {
  spec = specs,
  lockfile = lockpath,
  -- Configure any other settings here. See the documentation for more details.
  -- colorscheme that will be used when installing plugins.
  install = { colorscheme = { "habamax" } },
  rocks = { enabled = false },
  -- automatically check for plugin updates
  checker = { enabled = true },
}
