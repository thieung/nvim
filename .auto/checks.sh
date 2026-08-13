#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

bash -n install.sh scripts/install-tools.sh

parsed=0
if command -v luac >/dev/null 2>&1; then
  while IFS= read -r file; do
    luac -p "$file"
  done < <(find init.lua lua lsp -type f -name '*.lua' -print)
  parsed=1
fi

NVIM="${NVIM_BIN:-$(command -v nvim 2>/dev/null || true)}"
if [[ -n "$NVIM" && -x "$NVIM" ]]; then
  "$NVIM" --headless -u NONE \
    +"lua local root=[[$ROOT]]; local bad=0; for _,pat in ipairs({root..'/init.lua', root..'/lua/**/*.lua', root..'/lsp/*.lua'}) do for _,path in ipairs(vim.fn.glob(pat, false, true)) do local ok,err=loadfile(path); if not ok then bad=bad+1; io.stderr:write('LOAD_FAIL '..path..' :: '..tostring(err)..'\\n') end end end; if bad>0 then os.exit(1) end" \
    +qa
  parsed=1
fi

if [[ "$parsed" -ne 1 ]]; then
  printf '%s\n' "Neither luac nor nvim is available for Lua syntax checks" >&2
  exit 1
fi

require_pattern() {
  local pattern="$1"
  local file="$2"
  local description="$3"
  if ! rg -q -- "$pattern" "$file"; then
    printf 'Missing invariant: %s (%s)\n' "$description" "$file" >&2
    exit 1
  fi
}

forbid_pattern() {
  local pattern="$1"
  local file="$2"
  local description="$3"
  if rg -q -- "$pattern" "$file"; then
    printf 'Forbidden invariant: %s (%s)\n' "$description" "$file" >&2
    exit 1
  fi
}

require_pattern 'nvim-0\.13' init.lua 'Neovim 0.13 guard'
require_pattern 'require\("utils\.project"\)\.load' init.lua 'project settings loader'
require_pattern 'vim\.secure\.read' lua/utils/project.lua 'trusted project loader'
require_pattern 'filter_available_plugins' lua/config/lazy.lua 'validated optional plugin imports'
require_pattern 'lock\["lazy\.nvim"\]' lua/config/lazy.lua 'locked lazy.nvim bootstrap'
require_pattern 'tracked_lockpath' lua/config/lazy.lua 'tracked lazy.nvim lock source'
require_pattern 'stdpath "state"' lua/config/lazy.lua 'writable runtime lazy.nvim lockfile'
require_pattern 'lockfile = lockpath' lua/config/lazy.lua 'lazy.nvim runtime lockfile override'
require_pattern 'checkout", "--detach", locked\.commit' lua/config/lazy.lua 'exact lazy.nvim checkout'
require_pattern 'core\.hooksPath=/dev/null' lua/config/lazy.lua 'disabled lazy.nvim Git hooks'
require_pattern 'remote", "get-url", "origin"' lua/config/lazy.lua 'validated lazy.nvim origin'
require_pattern 'status", "--porcelain"' lua/config/lazy.lua 'clean lazy.nvim worktree guard'
require_pattern 'rocks = \{ enabled = false \}' lua/config/lazy.lua 'disabled unused LuaRocks support'
forbid_pattern 'branch=stable' lua/config/lazy.lua 'moving lazy.nvim bootstrap branch'
forbid_pattern 'io\.popen|os\.execute' lua/utils/project.lua 'shell-based project discovery'
require_pattern 'vim\.system' lsp/biome.lua 'argument-array Biome execution'
forbid_pattern 'fnameescape|silent !biome' lsp/biome.lua 'shell-string Biome execution'
require_pattern 'nvim-treesitter/nvim-treesitter-textobjects' lua/plugins/ui.lua 'Treesitter textobject queries'
require_pattern 'TS\.setup' lua/plugins/ui.lua 'Treesitter main-branch setup API'
require_pattern 'dependencies = \{ "nvim-treesitter/nvim-treesitter-textobjects" \}' lua/plugins/coding.lua 'mini.ai textobject dependency'
require_pattern 'require\("refactoring"\)\.extract_func' lua/plugins/coding.lua 'refactoring.nvim v2 mappings'
require_pattern 'starter\.refresh\(buf\)' lua/plugins/starter.lua 'buffer-aware mini.starter refresh'
require_pattern 'mode \.\. ":" \.\. keymap\.keys' lua/utils/lsp.lua 'stable LSP keymap identifier'
require_pattern 'resolve_python_server' init.lua 'filetype-driven Python LSP selection'
require_pattern 'basedpyright-langserver' lsp/basedpyright.lua 'BasedPyright support'
require_pattern 'ruby_lsp' init.lua 'Ruby LSP support'
forbid_pattern 'curl|mise use -g|npm install -g|git clone' install.sh 'active nested bootstrap installer'
forbid_pattern 'curl|mise use -g|npm install -g|git clone' scripts/install-tools.sh 'active nested tool installer'

project_match="$(rg -n -m1 'require\("utils\.project"\)\.load' init.lua)"
lazy_match="$(rg -n -m1 'require "config\.lazy"' init.lua)"
project_line="${project_match%%:*}"
lazy_line="${lazy_match%%:*}"
if ((project_line >= lazy_line)); then
  printf '%s\n' 'Project settings must load before lazy specs' >&2
  exit 1
fi

if [[ -n "$(find .auto -type f -not -name checks.sh -print -quit)" ]]; then
  printf '%s\n' 'Unexpected generated files remain under .auto' >&2
  exit 1
fi
