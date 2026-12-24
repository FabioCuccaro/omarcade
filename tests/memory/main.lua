-- =========================================================
-- tests/memory – prova automatica delle regole di MEMORY
-- (games/memory/logic.lua): mazzo, coppie, turni, vittoria e la
-- memoria del computer (sa solo quello che ha visto).
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/memory
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.memory.logic")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local rng = love.math.newRandomGenerator(7)
  local function random(n) return rng:random(n) end
  local function rnd() return rng:random() end

  -- 1) Il mazzo: ogni carta diversa, ogni chiave due volte
  for _, n in ipairs({ 8, 12, 18, 26 }) do
    for _ = 1, 50 do
      local cards = Logic.deal(n, random)
      local seen, keys, ranks = {}, {}, {}
      for _, c in ipairs(cards) do
        local id = c.r .. "/" .. c.s
        check(not seen[id], "carta doppia")
        seen[id] = true
        keys[Logic.key(c)] = (keys[Logic.key(c)] or 0) + 1
        ranks[c.r] = (ranks[c.r] or 0) + 1
      end
      check(#cards == 2 * n, "numero di carte")
      for _, k in pairs(keys) do check(k == 2, "ogni coppia ha due carte") end
      if n <= 13 then for _, k in pairs(ranks) do check(k == 2, "fino a 13 coppie i numeri sono tutti diversi") end end
    end
  end
  check(Logic.isPair({ r = 7, s = 1 }, { r = 7, s = 2 }), "7 di cuori e 7 di quadri")
  check(not Logic.isPair({ r = 7, s = 1 }, { r = 7, s = 3 }), "colori diversi: niente coppia")
  check(not Logic.isPair({ r = 6, s = 4 }, { r = 7, s = 3 }), "numeri diversi: niente coppia")

  -- 2) I turni
  local g = Logic.new(2, 2, random)
  g.cards = { { r = 1, s = 1 }, { r = 5, s = 3 }, { r = 1, s = 2 }, { r = 5, s = 4 } }
  check(Logic.flip(g, 1) == "first" and Logic.flip(g, 1) == nil, "la stessa carta non si gira due volte")
  check(Logic.flip(g, 2) == "miss" and Logic.flip(g, 3) == nil, "con due carte girate si aspetta")
  check(Logic.cover(g) and g.turn == 2 and #g.open == 0, "errore: tocca all'altro")
  Logic.flip(g, 1)
  check(Logic.flip(g, 3) == "match" and g.turn == 2 and g.score[2] == 1, "coppia: si gioca ancora")
  check(Logic.flip(g, 1) == nil and Logic.winner(g) == nil, "carta presa")
  Logic.flip(g, 2)
  check(Logic.flip(g, 4) == "match" and Logic.over(g) and Logic.winner(g) == 2 and g.tries == 3, "fine e vincitore")

  -- 3) Il computer ricorda solo ciò che ha visto: con più memoria fa meno tentativi
  local function average(recall, slip)
    local total = 0
    for _ = 1, 150 do
      local t = Logic.new(12, 1, random)
      local mind = Logic.newMind(recall, slip)
      while not Logic.over(t) do
        local i = Logic.choose(mind, t, rnd)
        local r = Logic.flip(t, i)
        check(r ~= nil, "mossa valida")
        Logic.watch(mind, t, i, rnd)
        if r == "miss" then Logic.cover(t); Logic.fade(mind, t, rnd) end
        if t.tries > 2000 then check(false, "partita infinita") break end
      end
      total = total + t.tries
    end
    return total / 150
  end
  -- senza aver visto niente le scelte sono le stesse qualunque siano le carte
  local a, b = Logic.new(12, 1, random), Logic.new(12, 1, random)
  for k = 1, 20 do
    local v = k / 21
    check(Logic.choose(Logic.newMind(1), a, function() return v end) == Logic.choose(Logic.newMind(1), b, function() return v end),
      "il computer non guarda le carte coperte")
  end
  local weak, mid, perfect = average(0.35, 0.3), average(0.7, 0.1), average(1, 0)
  print(string.format("  12 coppie, tentativi medi: %.1f / %.1f / %.1f", weak, mid, perfect))
  check(weak > mid and mid > perfect and perfect < 24, "più memoria, meno tentativi")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
