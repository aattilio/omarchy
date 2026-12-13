local paths = require("default.hypr.paths")

local available = {}
local configured = os.getenv("OMARCHY_WORKSPACE_LAYOUTS") or "scrolling"
for mode in configured:gmatch("[^,]+") do
  if mode == "dwindle" or mode == "scrolling" or mode == "floating" then
    available[mode] = true
  end
end
if not next(available) then available.scrolling = true end

local selected = {}
local file = io.open(paths.state_home .. "/omarchy/workspace-layout-cycle", "r")
if file then
  for mode in file:lines() do
    if available[mode] then selected[mode] = true end
  end
  file:close()
end

if not next(selected) then
  if available.scrolling then
    selected.scrolling = true
  else
    for _, mode in ipairs({ "dwindle", "scrolling", "floating" }) do
      if available[mode] then
        selected[mode] = true
        break
      end
    end
  end
end

local M = { fallback = nil }

for _, mode in ipairs({ "dwindle", "scrolling", "floating" }) do
  if selected[mode] then
    M.fallback = mode
    break
  end
end

M.fallback = M.fallback or "scrolling"

function M.allows(mode)
  return selected[mode] == true
end

return M
