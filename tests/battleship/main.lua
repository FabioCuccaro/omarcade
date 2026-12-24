-- =========================================================
-- tests/battleship – prova automatica delle regole di BATTLESHIP
-- (games/battleship/logic.lua): piazzare, girare, sparare, affondare,
-- e i tre livelli del computer (che vede solo il risultato dei colpi).
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/battleship
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.battleship.logic")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local rng = love.math.newRandomGenerator(11)
  local function random(n) return rng:random(n) end
  local function rnd() return rng:random() end

  -- 1) Caselle e piazzamento
  check(Logic.name(1) == "A1" and Logic.name(100) == "J10" and Logic.name(11) == "B1", "nomi delle caselle")
  check(Logic.span(6, 0, 5, false) == nil and Logic.span(5, 0, 5, false) ~= nil, "la nave non esce dal mare")
  local sea = Logic.newSea()
  check(Logic.place(sea, 1, 0, 0, false) and not Logic.place(sea, 2, 4, 0, true), "niente navi sovrapposte")
  check(Logic.place(sea, 1, 1, 0, false) and sea.at[1] == nil and sea.at[6] == 1, "spostare libera le caselle vecchie")
  check(Logic.place(sea, 5, 9, 8, true), "in un angolo")
  check(Logic.rotate(sea, 5) and not sea.ships[5].down and sea.ships[5].x == 8, "girata vicino al bordo: si sposta")
  check(Logic.rotate(sea, 5) and sea.ships[5].down, "girata di nuovo")
  -- circondata: non si può girare, e resta com'era
  local tight = Logic.newSea()
  Logic.place(tight, 5, 0, 0, false)
  Logic.place(tight, 1, 0, 1, false)
  check(not Logic.rotate(tight, 5) and tight.at[1] == 5 and tight.at[2] == 5, "senza posto resta ferma")

  -- 2) Flotte a caso: sempre 17 caselle
  for _ = 1, 300 do
    local s = Logic.shuffleFleet(random)
    local n = 0
    for _ in pairs(s.at) do n = n + 1 end
    check(n == Logic.CELLS and #s.ships == 5, "flotta completa")
  end

  -- 3) Sparare
  local s = Logic.newSea()
  for i = 1, 5 do Logic.place(s, i, 0, (i - 1) * 2, false) end
  check(Logic.fire(s, 11) == "miss" and Logic.fire(s, 11) == nil and s.fired == 1, "mancato, e non due volte")
  check(Logic.fire(s, 81) == "hit" and Logic.view(s).mark[81] == "hit", "colpito")
  local r, i = Logic.fire(s, 82)
  check(r == "sunk" and i == 5 and Logic.afloat(s) == 4, "affondata")
  local v = Logic.view(s)
  check(v.mark[81] == "sunk" and v.mark[1] == nil and #v.sizes == 4, "da fuori si vede solo quello che si deve")
  for c = 1, 100 do Logic.fire(s, c) end
  check(Logic.afloat(s) == 0 and Logic.hits(s) == Logic.CELLS, "tutta la flotta")

  -- 4) Il computer: mosse valide, e ogni livello meglio del precedente
  local avg = {}
  for _, level in ipairs({ "easy", "medium", "hard" }) do
    local total, games = 0, 80
    for _ = 1, games do
      local t = Logic.shuffleFleet(random)
      while Logic.afloat(t) > 0 do
        local c = Logic.choose(Logic.view(t), level, rnd)
        if not Logic.fire(t, c) then check(false, level .. ": casella già colpita") break end
      end
      total = total + t.fired
    end
    avg[level] = total / games
  end
  print(string.format("  colpi per vincere: easy %.1f, medium %.1f, hard %.1f", avg.easy, avg.medium, avg.hard))
  check(avg.easy > avg.medium + 5 and avg.medium > avg.hard + 5, "i livelli sono davvero diversi")

  -- due colpi in fila: HARD continua la fila
  local w = { mark = { [45] = "hit", [46] = "hit" }, sizes = { 5, 4, 3 } }
  local c = Logic.choose(w, "hard", rnd)
  check(c == 44 or c == 47, "continua la fila")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
