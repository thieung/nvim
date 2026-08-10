local Lsp = require "utils.lsp"
-- Astral ty: optional type-checking server selected with vim.g.lsp_python_server = "ty".
local cmd = Lsp.ty_cmd() or { "tiny-nvim-ty-unavailable" }
return {
  cmd = cmd,
  filetypes = { "python" },
  root_markers = Lsp.python_root_markers { "ty.toml" },
  settings = {
    ty = {
      -- openFilesOnly keeps editor noise low; set workspace for full-project checks
      diagnosticMode = "openFilesOnly",
    },
  },
}
