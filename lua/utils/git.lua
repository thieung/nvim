local M = {}

function M.is_inside_work_tree()
  local result = vim.system({ "git", "rev-parse", "--is-inside-work-tree" }, { text = true }):wait()
  return result.code == 0 and vim.trim(result.stdout or "") == "true"
end

return M
