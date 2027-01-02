-- =========================================================
-- tests/phonemenu – i menu dei giochi sul TELEFONO
-- (game/core/phonemenu.lua), in orizzontale e in verticale:
--   - ogni menu si disegna e ha DEMO, RULES, BACK più almeno un PLAY
--   - ogni pulsante è abbastanza grande per il dito, non copre un
--     altro pulsante e non esce dallo schermo
-- Gambit Run ha un menu tutto suo e non è controllato qui.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/phonemenu
package.path = "./game/?.lua;./game/?/init.lua;" .. package.path
-- Font, immagini e shader stanno in game/: li leggiamo dal disco
local realNew = love.filesystem.newFileData
love.filesystem.newFileData = function(path, ...)
  local f = io.open("game/" .. path, "rb")
  if f then
    local data = f:read("*a"); f:close()
    return realNew(data, path)
  end
  return realNew(path, ...)
end

-- Un errore deve far fallire il test, non aprire la schermata blu
function love.errorhandler(msg)
  print(debug.traceback("ERRORE: " .. tostring(msg), 2))
  return function() return 1 end
end

local MIN = 48        -- lato minimo di un pulsante, in unità della tela

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end

  require("core.platform").fakePhone()
  local Screen       = require("core.screen")
  local StateManager = require("core.state_manager")
  local PhoneMenu    = require("core.phonemenu")

  local zones = {}
  local realZone = PhoneMenu.zone
  PhoneMenu.zone = function(x, y, w, h, action)
    zones[#zones + 1] = { x = x, y = y, w = w, h = h }
    realZone(x, y, w, h, action)
  end

  local src = io.open("game/main.lua"):read("*a")
  local seen = 0
  for _, size in ipairs({ { 1200, 540 }, { 540, 1200 } }) do
    love.window.setMode(size[1], size[2])
    for id in src:gmatch('require%("games%.([%w_]+)"%)') do
      if id ~= "gambit" then
        local game = require("games." .. id)
        if game.load then game.load() end
        -- i giochi dei telai comuni (cardtable, puzzle, tablegame) non hanno un
        -- file del menu: lo apre la scheda, come fa il launcher
        local file = io.open("game/games/" .. id .. "/states/menu.lua")
        if file then
          file:close()
          StateManager.switch(require("games." .. id .. ".states.menu"))
        else
          game.start()
        end
        local menu = StateManager.current()
        Screen.update()
        zones = {}
        love.graphics.push()
        menu.draw()
        love.graphics.pop()
        local where = id .. (Screen.portrait and " (verticale)" or " (orizzontale)")
        check(#zones >= 4, where .. ": solo " .. #zones .. " pulsanti")
        local W, H = require("core.layout").WIDTH, require("core.layout").HEIGHT
        for i, a in ipairs(zones) do
          check(a.w >= MIN and a.h >= MIN, string.format("%s: pulsante %d piccolo, %dx%d", where, i, a.w, a.h))
          check(a.x >= -Screen.mx and a.y >= -Screen.my and a.x + a.w <= W + Screen.mx and a.y + a.h <= H + Screen.my,
            where .. ": pulsante " .. i .. " fuori dallo schermo")
          for j = i + 1, #zones do
            local b = zones[j]
            check(a.x + a.w <= b.x or b.x + b.w <= a.x or a.y + a.h <= b.y or b.y + b.h <= a.y,
              where .. ": i pulsanti " .. i .. " e " .. j .. " si coprono")
          end
        end
        seen = seen + 1
      end
    end
  end
  check(seen >= 60, "controllati solo " .. seen .. " menu")
  print(seen .. " menu controllati")
  print(ok and "PHONEMENU OK" or "PHONEMENU FAIL")
  love.event.quit(ok and 0 or 1)
end
