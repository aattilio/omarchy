-- See https://wiki.hypr.land/Configuring/Basics/Window-Rules/

-- Chromium browsers and their web apps request maximize after leaving fullscreen,
-- which would maximize a regular window after leaving fullscreen.
o.window(o.chromium_browsers, { suppress_event = "maximize" })
o.window("(chrome|brave|msedge|vivaldi|opera|helium)-(.+__.*|_?[a-p]{32}-.+)", { suppress_event = "maximize" })

-- Fix some dragging issues with XWayland.
o.window(
  {
    class = "^$",
    title = "^$",
    xwayland = true,
    fullscreen = false,
    pin = false,
  },
  { no_focus = true }
)

-- App-specific tweaks and terminal tags.
require("default.hypr.apps")

-- Terminals (including TUIs) and these desktop apps opt in to transparency.
o.transparent_window({ tag = "terminal" })
o.transparent_window("(omawrite|1[pP]assword|com\\.onepassword\\.OnePassword|folio)")

-- The transparency hotkey opts otherwise opaque windows in with this tag.
o.transparent_window({ tag = "transparent" })

-- Pure scrolling WM: keep every window (including dialogs) tiled in the scrolling layout.
o.window(".*", { float = false })
