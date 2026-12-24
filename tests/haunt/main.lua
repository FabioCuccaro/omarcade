-- =========================================================
-- tests/haunt – prova automatica delle regole di Haunt
--   - i labirinti: misura, specchio, tutto collegato, niente vicoli ciechi
--   - svolta in memoria, dietrofront, passaggio segreto
--   - scintille, batteria, fantasmi presi, gemma, vita in più
--   - i quattro caratteri (M.target) e l'uscita dalla stanza
--   - la demo finisce qualche casa senza mai entrare in un muro
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/haunt
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.haunt.logic")
local Mazes = require("games.haunt.mazes")
local S     = require("games.haunt.settings")

local DT = 1 / 60

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(5)
  local function rng() return gen:random() end
  local function has(events, name)
    for _, e in ipairs(events) do if e[1] == name then return e end end
  end
  local function started(stage)
    local g = Logic.newGame(2, stage)
    g.phase, g.timer = "play", 0
    return g
  end
  -- senza fantasmi: fermi nella stanza per sempre
  local function alone(stage)
    local g = started(stage)
    for _, gh in ipairs(g.ghosts) do gh.state, gh.wait, gh.x, gh.y = "wait", 1e9, 10, 10 end
    return g
  end
  local function put(e, x, y) e.x, e.y, e.t, e.dx, e.dy = x, y, 0, 0, 0 end

  -- Labirinti
  for i = 1, #Mazes do
    local rows, m = Mazes[i].rows, Logic.maze(i)
    check(#rows == S.ROWS, "labirinto " .. i .. ": righe")
    local batteries = 0
    for y, row in ipairs(rows) do
      check(#row == S.COLS and row == row:reverse(), "labirinto " .. i .. ": riga " .. y)
      batteries = batteries + select(2, row:gsub("o", ""))
      if y ~= 10 then check(row:sub(1, 1) == "#", "labirinto " .. i .. ": bordo aperto a riga " .. y) end
    end
    check(batteries == 4, "labirinto " .. i .. ": 4 batterie")
    check(rows[9]:sub(10, 10) == "=" and rows[10]:sub(9, 11) == "HHH", "labirinto " .. i .. ": stanza")
    check(m.open[Logic.key(Logic.GEM_X, Logic.GEM_Y)], "labirinto " .. i .. ": posto della gemma")
    for _, info in ipairs(Logic.GHOSTS) do
      check(m.open[Logic.key(info.corner[1], info.corner[2])], "labirinto " .. i .. ": angolo di " .. info.id)
    end
    local dist = Logic.distances(m, m.startX, m.startY)
    for _, c in ipairs(m.cells) do
      check(dist[Logic.key(c[1], c[2])], ("labirinto %d: %d,%d isolata"):format(i, c[1], c[2]))
      local exits = 0
      for _, d in pairs(Logic.DIRS) do
        if Logic.canEnter(m, Logic.neighbor(c[1], c[2], d)) then exits = exits + 1 end
      end
      check(exits >= 2, ("labirinto %d: vicolo cieco in %d,%d"):format(i, c[1], c[2]))
    end
  end

  -- Svolta in memoria: chiesta prima dell'incrocio, fatta all'incrocio
  local g = alone(1)
  put(g.player, 4, 5)
  Logic.update(g, DT, "right", rng)
  for _ = 1, 4 do Logic.update(g, DT, nil, rng) end
  Logic.update(g, DT, "up", rng)
  check(g.player.dx == 1, "non deve girare nel muro")
  for _ = 1, 12 do Logic.update(g, DT, nil, rng) end
  check(g.player.x == 5 and g.player.dy == -1, "svolta in memoria all'incrocio")
  -- Dietrofront a metà casella, senza salti
  local _, y0 = Logic.position(g.player)
  Logic.update(g, DT, "down", rng)
  local _, y1 = Logic.position(g.player)
  check(g.player.dy == 1 and math.abs(y1 - y0) < 0.2, "dietrofront immediato")

  -- Passaggio segreto
  g = alone(1)
  put(g.player, 2, 10)
  Logic.update(g, DT, "left", rng)
  for _ = 1, 30 do Logic.update(g, DT, nil, rng) end
  check(g.player.x > 15 and g.player.y == 10, "il passaggio segreto porta dall'altra parte")

  -- Scintille e gemma
  g = alone(1)
  put(g.player, 2, 2)
  Logic.update(g, DT, "right", rng)
  for _ = 1, 10 do Logic.update(g, DT, nil, rng) end
  check(g.score == S.SPARK and g.left == g.maze.total - 1, "una scintilla: 10 punti")
  g.gem = 5
  put(g.player, Logic.GEM_X, Logic.GEM_Y)
  local before = g.score
  check(has(Logic.update(g, DT, nil, rng), "gem") and g.score == before + S.GEM, "gemma raccolta")

  -- Batteria: paura, catena di punti, occhi che tornano a casa ed escono
  g = started(1)
  put(g.player, 2, 5)
  local ev
  Logic.update(g, DT, "up", rng)
  for _ = 1, 12 do
    ev = Logic.update(g, DT, nil, rng)
    if has(ev, "battery") then break end
  end
  check(has(ev, "battery") and g.ghosts[1].scared, "la batteria spaventa i fantasmi")
  g.ghosts[1].state, g.ghosts[2].state = "roam", "roam"
  put(g.ghosts[1], g.player.x, g.player.y)
  local e1 = has(Logic.update(g, DT, nil, rng), "catch")
  check(e1 and e1[2] == S.CATCH[1] and g.ghosts[1].state == "eyes" and g.lives == S.LIVES, "primo fantasma preso")
  g.freeze = 0
  put(g.ghosts[2], g.player.x, g.player.y)
  local e2 = has(Logic.update(g, DT, nil, rng), "catch")
  check(e2 and e2[2] == S.CATCH[2], "il secondo vale il doppio")
  local home, out
  for _ = 1, 60 * 6 do
    Logic.update(g, DT, nil, rng)
    if g.ghosts[1].state == "leave" then home = true end
    if home and g.ghosts[1].state == "roam" then out = true break end
  end
  check(home and out and not g.ghosts[1].scared, "gli occhi tornano nella stanza e il fantasma riesce")

  -- Senza batteria: vita persa, tutti al loro posto, poi fine
  g = started(1)
  for life = S.LIVES - 1, 0, -1 do
    g.phase = "play"
    put(g.ghosts[1], g.player.x, g.player.y)
    check(has(Logic.update(g, DT, nil, rng), "hit") and g.lives == life, "vita persa")
    for _ = 1, math.ceil(S.HIT_TIME / DT) + 1 do Logic.update(g, DT, nil, rng) end
  end
  check(g.phase == "over", "finite le vite: fine")

  -- Vita in più, una volta sola
  g = alone(1)
  g.score, g.gem = S.EXTRA_AT - 10, 5
  put(g.player, Logic.GEM_X, Logic.GEM_Y)
  check(has(Logic.update(g, DT, nil, rng), "extra") and g.lives == S.LIVES + 1, "vita in più")

  -- I caratteri, in caccia
  g = started(1)
  g.phaseIdx = 2
  put(g.player, 5, 5); g.player.face = "right"
  put(g.ghosts[1], 5, 2)
  local function target(i) return table.concat({ Logic.target(g, g.ghosts[i]) }, ",") end
  check(target(1) == "5,5", "HUNTER mira a te")
  check(target(2) == "9,5", "SLY mira davanti a te: " .. target(2))
  local tx, ty = Logic.target(g, g.ghosts[3])
  check(tx and ty > 5, "TWIN arriva dal lato opposto a HUNTER")
  put(g.ghosts[4], 18, 20)
  check(target(4) == "2,4", "GUARD va alla batteria più vicina a te: " .. target(4))
  put(g.ghosts[4], 7, 5)
  check(target(4) == "5,5", "GUARD ti insegue da vicino")
  g.phaseIdx = 1
  check(target(1) == "18,2" and target(4) == "2,20", "in ronda ognuno al suo angolo")

  -- Tutti escono dalla stanza
  g = started(1)
  put(g.player, 2, 20)
  local left = {}
  for _ = 1, 60 * 20 do
    Logic.update(g, DT, nil, rng)
    if g.phase == "hit" then   -- (non ci interessa essere presi: si scappa all'angolo opposto)
      g.phase = "play"
      put(g.player, 20 - g.player.x, 22 - g.player.y)
    end
    for i, gh in ipairs(g.ghosts) do if gh.state == "roam" then left[i] = true end end
  end
  check(left[1] and left[2] and left[3] and left[4], "tutti i fantasmi escono")

  -- La demo: partite intere a ogni velocità, sempre dentro i corridoi
  for speed = 1, #S.SPEEDS do
    local stages, scores, games, secs = 0, 0, 12, 0
    for _ = 1, games do
      g = Logic.newGame(speed)
      for _ = 1, 60 * 60 * 10 do
        Logic.update(g, DT, Logic.demoDir(g), rng)
        secs = secs + DT
        local p = g.player
        if not g.maze.open[Logic.key(p.x, p.y)] then check(false, "demo nel muro") break end
        for _, gh in ipairs(g.ghosts) do
          if not Logic.canEnter(g.maze, gh.x, gh.y, gh.state ~= "roam") then check(false, gh.id .. " nel muro") end
        end
        if g.phase == "over" then break end
      end
      stages, scores = stages + g.stage, scores + g.score
    end
    print(("demo %-6s casa media %.1f, punti medi %d, %d s a partita"):format(
      S.SPEEDS[speed].id, stages / games, scores / games, secs / games))
    check(stages / games >= 1.5, "la demo deve finire almeno qualche casa")
  end

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
