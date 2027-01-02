-- =========================================================
-- tests/arcade – prova automatica dei giochi d'azione fatti su
-- core/arcade.lua: la demo gioca a lungo senza errori, fa punti,
-- avanza, e le regole di base tengono.
-- Avvio dalla cartella della repo:  love tests/arcade
-- =========================================================
package.path = "./game/?.lua;" .. package.path

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(5)
  local function rnd(a, b) if a then return gen:random(a, b) end return gen:random() end
  local DT = 1 / 60

  -- La demo gioca per `seconds`; restituisce il punteggio e lo stage più alti
  local function play(id, level, seconds)
    local Logic = require("games." .. id .. ".logic")
    local g = Logic.new(level, rnd)
    local best, stage, games = 0, 1, 1
    for _ = 1, seconds * 60 do
      local input = { hit = {} }
      Logic.bot(g, input)
      Logic.step(g, DT, input, {})
      best, stage = math.max(best, g.score), math.max(stage, g.stage)
      if g.over then g, games = Logic.new(level, rnd), games + 1 end
    end
    print(string.format("%-10s level %d: best %d, stage %d, games %d", id, level, best, stage, games))
    return best, stage, games
  end

  -- minimo richiesto: { punti, stage } al livello NORMAL
  local WANT = {
    skyguard = { 500, 2 }, touchdown = { 150, 2 }, skyhop = { 600, 1 },
  }
  for id, want in pairs(WANT) do
    for level = 1, 3 do
      local best, stage = play(id, level, 180)
      if level == 2 then check(best >= want[1] and stage >= want[2], id .. ": la demo va poco avanti") end
    end
  end

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
