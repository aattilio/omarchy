-- Frosted glass from the glassy Starship (#14726): whatever is behind a
-- see-through window or shell surface is blurred. omarchy-theme-set-glass has
-- the terminals and GTK apps that must ask for that blur do so.
require("default.hypr.glass")()

-- Every window fades as a whole, since most apps draw their backgrounds solid.
-- GTK apps get their blur from the backdrop-filter Glassy
-- adds to the user's gtk.css. Window opacity remains controlled here. Keep
-- the fade subtle: 0.75 made most solid backgrounds read as see-through glass.
o.window(".*", { opacity = "0.95 0.95" })

-- Zed glitches under a compositor-forced fade: its renderer assumes opaque
-- frames, so the 0.95 rule leaves scrolling artifacts and stale damage behind.
-- Zed stays out of the compositor fade and asks for the glass itself, through
-- window_background_opacity in its settings, which omarchy-theme-set-glass
-- writes while glassy is on.
o.window("^zed$", { opacity = "1 1" })

hl.layer_rule({
  match = { namespace = "^(omarchy-bar|omarchy-menu|omarchy-notifications|omarchy-osd|omarchy-polkit|omarchy-reminders|omarchy-clipboard|omarchy-emojis|omarchy-image-selector|omarchy-keyboard-panel|omarchy-network-qr)$" },
  blur = true,
  ignore_alpha = 0.3,
})
