-- =========================================================
-- tests/rules – controlla le regole di TUTTI i giochi
-- (la schermata RULES, vedi game/core/rules.lua):
--   - ogni gioco ha rules non vuoto, sezioni con titolo e righe
--   - ogni riga sta in Rules.TEXT_W pixel con il font della schermata
--   - nessuna sezione troppo lunga (Rules.MAX_LINES)
--   - le pagine bastano sia in orizzontale sia in verticale
--   - il menu di ogni gioco ha la voce RULES, la pausa il pulsante
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/rules
package.path = "./game/?.lua;./game/?/init.lua;" .. package.path
-- I font stanno in game/assets: la cartella del test non li vede,
-- quindi li leggiamo dal disco e li passiamo a LÖVE come FileData
local realNew = love.filesystem.newFileData
love.filesystem.newFileData = function(path, ...)
  local f = io.open("game/" .. path, "rb")
  if f then
    local data = f:read("*a"); f:close()
    return realNew(data, path)
  end
  return realNew(path, ...)
end

function love.load()
  local ok = true
  local maxW = 0
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end

  local Fonts  = require("core.fonts")
  local Theme  = require("core.theme")
  for _, name in ipairs(Theme.NAMES) do
    for k in pairs(Theme.SETS.light) do check(Theme.SETS[name][k], "tema " .. name .. ": manca il colore " .. k) end
  end
  local L      = require("core.layout")
  local Screen = require("core.screen")
  Fonts.load(1)
  local Rules = require("core.rules")
  local Pause = require("core.pause")

  -- La lista dei giochi, letta da main.lua (così un gioco nuovo
  -- entra nel test da solo)
  local src = io.open("game/main.lua"):read("*a")
  local ids = {}
  for id in src:gmatch('require%("games%.([%w_]+)"%)') do ids[#ids + 1] = id end
  check(#ids >= 20, "trovati solo " .. #ids .. " giochi in main.lua")

  for _, id in ipairs(ids) do
    -- i giochi dei telai comuni non hanno un menu proprio: RULES sta nel telaio
    local file = io.open("game/games/" .. id .. "/states/menu.lua")
    if not file then
      local init = io.open("game/games/" .. id .. "/init.lua"):read("*a")
      local frames = { cardtable = "cardtable", puzzle = "levelmenu", tablegame = "tablegame" }
      for name, src in pairs(frames) do
        if init:find('require("core.' .. name .. '")', 1, true) then
          file = io.open("game/core/" .. src .. ".lua")
        end
      end
      file = file or io.open("game/games/" .. id .. "/init.lua")
    end
    local menu = file:read("*a")
    file:close()
    check(menu:find('"rules"') or menu:find('Rules.open'), id .. ": il menu non ha RULES")
    -- la scheda, senza caricare suoni e stati
    local Game = require("games." .. id)
    local rules = Game.rules
    check(type(rules) == "table" and #rules > 0, id .. ": rules vuoto")
    for s, sec in ipairs(rules or {}) do
      check(type(sec[1]) == "string" and #sec[1] > 0, id .. ": sezione " .. s .. " senza titolo")
      check(#sec >= 2, id .. ": sezione " .. tostring(sec[1]) .. " senza righe")
      check(#sec - 1 <= Rules.MAX_LINES, id .. ": sezione " .. tostring(sec[1]) .. " troppo lunga")
      check(Fonts.width(Fonts.bold, sec[1]) <= Rules.TEXT_W - 12, id .. ": titolo troppo largo: " .. tostring(sec[1]))
      for i = 2, #sec do
        -- in tutti i temi: cambiano il font e i nomi dei colori
        for _, theme in ipairs(Theme.NAMES) do
          Theme.set(theme); Fonts.load(1)
          local text = Theme.words(sec[i])
          local w = Fonts.width(Fonts.small, text)
          maxW = math.max(maxW, w)
          check(not text:find("[{}]"), id .. ": parola del tema non risolta: " .. text)
          check(w <= Rules.TEXT_W - 12, string.format("%s: riga troppo larga in %s (%d px): %s", id, theme, w, text))
        end
        Theme.set("light"); Fonts.load(1)
      end
    end
    -- pagine: al massimo 3 in orizzontale, 5 in verticale
    for _, shape in ipairs({ "landscape", "desktop", "portrait" }) do
      L.use(shape)
      Screen.mx, Screen.my = 0, 0
      local n = Rules.pageCount(Game)
      check(n >= 1 and n <= (shape == "portrait" and 5 or 3),
        string.format("%s: %d pagine in %s", id, n, shape))
    end
  end

  -- Una scheda finta con tante regole: più pagine, frecce, swipe, ESC
  L.use("portrait")
  local big = { title = "TEST", rules = {} }
  for k = 1, 8 do big.rules[k] = { "PART " .. k, "a", "b", "c", "d", "e", "f" } end
  check(Rules.pageCount(big) >= 2, "la scheda finta dovrebbe avere più pagine")
  local SM = require("core.state_manager")
  Rules.open(big)
  check(SM.overlay == Rules and Rules.isOpen(), "Rules.open non apre la schermata")
  Rules.draw()
  local p, n = Rules.page()
  check(p == 1 and n >= 2, "pagine sbagliate dopo open")
  SM.keypressed("right")
  check(Rules.page() == 2, "→ non gira pagina")
  SM.keypressed("left")
  check(Rules.page() == 1, "← non torna indietro")
  -- swipe a sinistra: il dito scende a x=300 e si alza a x=200
  Screen.fakeFinger = { x = 300, y = 400 }
  SM.mousepressed(300, 400, 1, true)
  Screen.fakeFinger, Screen.lastFinger = nil, { x = 200, y = 400 }
  SM.update(1 / 60)
  check(Rules.page() == 2, "lo swipe non gira pagina")
  Screen.lastFinger = nil
  SM.keypressed("escape")   -- anche il tasto BACK del telefono arriva così
  check(not Rules.isOpen() and SM.overlay == nil, "ESC non chiude la schermata")

  local hasRules = false
  for _, item in ipairs(Pause.ITEMS) do hasRules = hasRules or item.id == "rules" end
  check(hasRules, "la pausa comune non ha RULES")

  print(string.format("riga più larga: %d px su %d", maxW, Rules.TEXT_W - 12))
  print(ok and "RULES OK" or "RULES FAIL")
  love.event.quit(ok and 0 or 1)
end
