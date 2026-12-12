-- Keep every window in the scrolling layout, including clients whose own
-- window rules or applications ask Hyprland to float them.

hl.config({ general = { layout = "scrolling" } })

local function tile(window)
  if not window or window.floating ~= true then
    return
  end

  hl.dispatch(hl.dsp.window.float({ action = "off", window = window }))
end

function o.enforce_scrolling_window(address)
  tile(hl.get_window(address))
end

hl.on("window.open", function(window)
  tile(window)
end)

hl.on("window.move_to_workspace", function(window)
  hl.timer(function()
    o.enforce_scrolling_window("address:" .. window.address)
  end, { type = "oneshot", timeout = 1 })
end)

for _, window in ipairs(hl.get_windows()) do
  tile(window)
end
