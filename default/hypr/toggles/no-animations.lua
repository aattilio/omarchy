-- Draw nothing just for show, for machines that render on the CPU, like a VM:
-- no animations, blur or shadows. How see-through windows are is left to
-- Appearance > Windows > Window Opacity. Rounded corners are composited work
-- too, so a lighter session squares the theme's corners unless the user has
-- chosen a corners mode explicitly; that choice loads later, after this file.
local paths = require("default.hypr.paths")
local toggles_dir = paths.state_home .. "/omarchy/toggles/hypr"

local function chosen(name)
  local file = io.open(toggles_dir .. "/" .. name .. ".lua", "r")
  if not file then
    return false
  end
  file:close()
  return true
end

local decoration = {
  blur = {
    enabled = false,
  },

  shadow = {
    enabled = false,
  },
}
if not (chosen("corners-sharp") or chosen("corners-rounded")) then
  decoration.rounding = 0
end

hl.config({
  animations = {
    enabled = false,
  },

  decoration = decoration,
})
