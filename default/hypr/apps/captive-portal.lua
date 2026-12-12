-- Keep captive portal sign-in out of the browser category; it closes once the
-- internet is reachable.
local captive_portal = "^chrome-ping\\.omacom\\.io__.*$"
o.window(captive_portal, { tag = "-chromium-based-browser" })
