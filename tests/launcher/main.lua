-- =========================================================
-- tests/launcher – la griglia dei giochi (game/launcher):
--   - ogni gioco ha la sua anteprima nei quattro temi
--   - 15 quadrati per pagina su PC e telefono dritto, 12 di traverso
--   - tasti, tocchi, trascinamento e pulsanti delle categorie
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/launcher
package.path = "./game/?.lua;./game/?/init.lua;" .. package.path
local realNew = love.filesystem.newFileData
love.filesystem.newFileData = function(path, ...)
  local f = io.open("game/" .. path, "rb")
  if not f then return realNew(path, ...) end
  local data = f:read("*a"); f:close()
  return realNew(data, path)
end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end

  -- Le anteprime: la lista dei giochi viene da main.lua
  local ids = {}
  for id in io.open("game/main.lua"):read("*a"):gmatch('require%("games%.([%w_]+)"%)') do ids[#ids + 1] = id end
  check(#ids >= 60, "trovati solo " .. #ids .. " giochi in main.lua")
  for _, theme in ipairs(require("core.theme").NAMES) do
    for _, id in ipairs(ids) do
      local f = io.open("game/assets/tiles/" .. theme .. "/" .. id .. ".jpg", "rb")
      check(f, "manca l'anteprima " .. theme .. "/" .. id .. " (tools/make-tiles.py " .. id .. ")")
      if f then f:close() end
    end
  end

  -- Una raccolta finta: 21 arcade, 19 logic, 13 cards, 13 board
  local Registry = require("core.registry")
  local opened
  Registry.games = {}
  for _, c in ipairs({ { "arcade", 21 }, { "logic", 19 }, { "cards", 13 }, { "board", 13 } }) do
    for i = 1, c[2] do
      local title = c[1] .. i
      Registry.games[#Registry.games + 1] = { id = title, title = title, category = c[1],
        start = function() opened = title end, icon = function() end }
    end
  end

  local Platform = require("core.platform")
  local L        = require("core.layout")
  local Screen   = require("core.screen")
  local mx, my, down, field = 0, 0, false, {}
  Screen.field = function() return field[1], field[2], field[3], field[4] end
  Screen.mouse = function() return mx, my end
  Screen.down  = function() return down end
  local function shape(name, portrait)
    L.use(name)
    Screen.portrait = portrait
    field = { L.FIELD_X, L.FIELD_Y, L.FIELD_W, L.FIELD_H }
  end
  local quit = false
  local realQuit = love.event.quit
  love.event.quit = function() quit = true end

  shape("desktop", false)
  require("core.fonts").load(1)
  local M = require("launcher.launcher")
  local function last() opened = nil; M.keypressed("return"); return opened end
  local function keys(...) for _, k in ipairs({ ... }) do M.keypressed(k) end return last() end
  local function wait(n) for _ = 1, n or 1 do M.update(1 / 60) end end
  -- dito giù in (x, y), spostato di dx, su
  local function finger(x, y, dx)
    opened = nil
    mx, my, down = x, y, true
    M.mousepressed(x, y, 1); wait()
    mx = x + (dx or 0); wait()
    down = false; wait(60)
    return opened
  end

  -- PC: 5 x 3
  M.enter()
  check(last() == "arcade1", "si parte dal primo gioco")
  check(keys("down") == "arcade6", "giù = una riga da 5")
  check(keys("up", "right") == "arcade2", "destra")
  check(keys("pagedown", "home", "pagedown") == "arcade16", "seconda pagina dal 16")
  check(keys("pagedown") == "logic1", "dopo l'ultima pagina viene LOGIC")
  check(keys("left") == "arcade20", "a sinistra si torna alla riga della pagina prima")
  check(keys("tab") == "logic1", "TAB = categoria dopo")
  check(keys("tab", "tab", "tab") == "arcade1", "TAB fa il giro")
  check(keys("end") == "board13", "END = ultimo gioco")
  check(keys("right") == "board13", "oltre la fine non c'è niente")
  M.keypressed("escape")
  check(not quit and last() == "arcade1", "ESC torna prima all'inizio")
  M.keypressed("escape")
  check(quit, "ESC dalla prima pagina chiude")

  -- Clic sulle categorie, poi il gioco scelto resta scelto cambiando forma
  finger(L.FIELD_X + 40, L.FIELD_Y + L.FIELD_H / 2 + 50)
  check(last() == "cards1", "clic su CARDS")
  check(keys("end") == "board13", "END")
  shape("phone", false); wait()
  check(last() == "board13", "telefono girato: stesso gioco")
  check(keys("home", "pagedown") == "arcade13", "telefono girato: 12 per pagina")

  -- Telefono dritto: 3 x 5, col dito
  Platform.fakePhone()
  shape("tallphone", true); wait()
  check(keys("home", "down") == "arcade4", "telefono dritto: 3 colonne")
  check(keys("home", "pagedown") == "arcade16", "telefono dritto: 15 per pagina")
  M.keypressed("home"); wait(120)
  local cx, cy = L.FIELD_X + L.FIELD_W / 2, L.FIELD_Y + L.FIELD_H / 2
  check(finger(cx, cy) == "arcade8", "un tocco apre il quadrato al centro")
  check(finger(cx, cy, -120) == nil, "un trascinamento non apre")
  check(last() == "arcade21", "trascinando a sinistra si va alla pagina dopo")
  finger(cx, cy, 120)
  check(last() == "arcade6", "e a destra alla pagina prima")
  finger(cx, cy, -20)
  check(last() == "arcade8", "un trascinamento corto non cambia pagina")
  finger(L.FIELD_X + L.FIELD_W - 40, L.FIELD_Y + 30)
  check(last() == "board1", "tocco su BOARD")

  print(ok and "LAUNCHER OK" or "LAUNCHER FAIL")
  realQuit(ok and 0 or 1)
end
