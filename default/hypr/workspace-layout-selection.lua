local M = {}
M.fallback = "scrolling"

function M.allows(mode)
  return mode == "scrolling"
end

return M
