-- Battle.net launches under Proton; all its windows share class steam_app_battlenet.

-- Battle.net asks to go fullscreen, which fights the scrolling layout on small
-- or scaled panels, so the close bind looks like a resize. Ignore that request.
-- The maximize suppression in windows.lua is scoped to Chromium browsers, so
-- maximize stays listed here to keep Battle.net's behavior unchanged.
o.window({ class = "^steam_app_battlenet$", title = "^Battle\\.net$" }, {
  suppress_event = "fullscreen maximize",
})

-- Installer: drop decorations and backdrop blur/shadow so the Blizzard chrome
-- isn't framed by the WM.
o.window({ class = "^steam_app_battlenet$", title = "^Battle\\.net Setup$" }, {
  decorate = false,
  no_blur = true,
  no_shadow = true,
})
