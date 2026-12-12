-- Steam and its windows use the regular scrolling layout.
o.window("steam", { idle_inhibit = "fullscreen" })

-- Native Linux Steam games keep their own window class rather than
-- steam_app_<appid>.
-- Steam exports SteamGameId to every game it launches (never to the Steam
-- client itself), so fullscreen game windows as they open and
-- tag them as games (see games.lua, which also keeps them from idling).

local function steam_game_id(pid)
  local file = pid and pid > 0 and io.open("/proc/" .. tostring(pid) .. "/environ", "rb")
  if not file then
    return nil
  end
  local env = "\0" .. (file:read("*a") or "")
  file:close()
  local id = env:match("%zSteamGameId=(%d+)%z")
  return id ~= "0" and id or nil
end

hl.on("window.open", function(window)
  local class = window.class or ""
  -- steam_app_* has its own rules above; skip the client without a /proc read.
  if class == "steam" or class:match("^steam_app_") then
    return
  end

  -- Steam game dialogs can inherit SteamGameId too. Scrolling.lua tiles them,
  -- but they are not game windows and must not be forced fullscreen.
  if window.floating then
    return
  end

  -- Ignore browsers and terminals cold-started from a game (they inherit SteamGameId).
  if o.has_tag(window, "chromium-based-browser") or o.has_tag(window, "firefox-based-browser") or o.has_tag(window, "terminal") then
    return
  end

  if not steam_game_id(window.pid) then
    return
  end

  hl.dispatch(hl.dsp.window.tag({ tag = "+steam-game", window = window }))
  hl.dispatch(hl.dsp.window.tag({ tag = "+game", window = window }))
  if (window.fullscreen or 0) == 0 then
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = window }))
  end
end)
