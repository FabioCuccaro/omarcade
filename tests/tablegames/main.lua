-- =========================================================
-- tests/tablegames – i giochi di core/tablegame.lua:
--   * partite intere computer contro computer, fino alla fine, con
--     il salvataggio (core/serial) controllato a ogni mossa
--   * lo schermo di gioco toccando punti a caso, senza errori
-- Avvio dalla cartella della repo:  love tests/tablegames [id]
-- =========================================================
package.path = "./game/?.lua;./game/?/init.lua;" .. package.path
io.stdout:setvbuf("no")
local realNew = love.filesystem.newFileData
love.filesystem.newFileData = function(path, ...)
  local f = io.open("game/" .. path, "rb")
  if f then
    local data = f:read("*a"); f:close()
    return realNew(data, path)
  end
  return realNew(path, ...)
end
function love.errorhandler(msg)
  print(debug.traceback("ERRORE: " .. tostring(msg), 2))
  return function() return 1 end
end

function love.load(args)
  love.filesystem.setIdentity("omarcade-test-table")
  local ok = true
  local function check(cond, msg) if not cond then ok = false; print("FAIL: " .. msg) end end
  local Screen       = require("core.screen")
  local StateManager = require("core.state_manager")
  local Serial       = require("core.serial")
  require("core.fonts").load(1)
  require("core.sfx").load()
  Screen.update()
  math.randomseed(tonumber(args[2]) or 7)

  local ids = {}
  for id in io.open("game/main.lua"):read("*a"):gmatch('require%("games%.([%w_]+)"%)') do
    local src = io.open("game/games/" .. id .. "/init.lua"):read("*a")
    if src:find('core.tablegame', 1, true) and (not args[1] or args[1] == id) then ids[#ids + 1] = id end
  end
  check(#ids > 0, "nessun gioco da tavolo")

  for _, id in ipairs(ids) do
    local Game = require("games." .. id)
    local Logic = Game.logic
    local t0 = love.timer.getTime()
    for _, levels in ipairs(Logic.testLevels or { { 1, 1 }, { 2, 1 }, { 3, 2 } }) do
      local s = Logic.new("cpu")
      local plies = 0
      while not Logic.result(s) and plies < 3000 do
        local mv = Logic.ai(s, levels[s.turn])
        check(mv ~= nil, id .. ": il computer non ha una mossa")
        if not mv then break end
        s = Logic.play(s, mv)
        plies = plies + 1
        if plies % 7 == 0 then
          local back = Serial.decode(Serial.encode(s))
          check(back ~= nil, id .. ": salvataggio")
          s = back
        end
      end
      local r = Logic.result(s)
      check(r ~= nil, id .. ": partita senza fine")
      print(string.format("%s livelli %d-%d: %d mosse, vince %s  (%s)", id, levels[1], levels[2], plies,
        r and r.winner or "?", r and r.why or ""))
    end
    print(string.format("%s: %.1fs", id, love.timer.getTime() - t0))

    -- lo schermo: tocchi e tasti a caso
    Game.load()
    local Play = Game.Play
    for _, mode in ipairs({ "2p", "cpu" }) do
      StateManager.switch(Play, { mode = mode, level = 1 })
      Screen.update()
      local moved = 0
      for i = 1, 500 do
        for _ = 1, 4 do Play.update(0.3) end
        love.graphics.push(); Play.draw(); love.graphics.pop()
        local d = Play.debug()
        if #d.spots > 0 then
          local p = d.spots[math.random(#d.spots)]
          if d.phase == "over" then break end
          -- NEW e MENU no: la partita deve andare avanti
          if not (p.x > 700 and p.y > 250 and p.h == 44) then
            Play.mousepressed(p.x + p.w / 2, p.y + p.h / 2, 1, i % 2 == 0)
            if i % 2 == 0 then Play.mousepressed(p.x + p.w / 2, p.y + p.h / 2, 1, true) end
          end
          if Play.debug().s ~= d.s then moved = moved + 1 end
        end
        if i % 50 == 0 then Play.keypressed("z"); Play.keypressed("right"); Play.keypressed("return") end
      end
      check(moved > 2, id .. " " .. mode .. ": coi tocchi si muove poco (" .. moved .. ")")
      Play.keypressed("p"); love.graphics.push(); Play.draw(); love.graphics.pop(); Play.keypressed("p")
    end
  end
  print(ok and "TABLEGAMES OK" or "TABLEGAMES FAIL")
  love.event.quit(ok and 0 or 1)
end
