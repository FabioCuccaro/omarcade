-- =========================================================
-- games/burst/logic.lua – le REGOLE di Burst (senza love.*)
-- Si spara una bolla verso l'alto: si attacca dove tocca. Tre o più
-- uguali vicine scoppiano, e quello che resta senza appiglio cade.
--
-- Le tre idee:
--   * la griglia ESAGONALE: file sfalsate, ogni bolla ha 6 vicine
--     (M.neighbors), diverse secondo la fila pari o dispari;
--   * la strada del tiro si calcola TUTTA quando parte (M.trace), quindi
--     la linea di mira, la bolla in volo e la demo vedono la stessa cosa;
--   * "gruppo uguale" e "chi è ancora appeso" sono lo stesso algoritmo:
--     si parte da una bolla e ci si allarga alle vicine (flood fill).
--
-- g.grid[fila][colonna] = { k = forma } o nil. Forme 1..6.
-- g.phase: "aim" · "fly" · "clear" · "over"
-- Eventi: { "shoot" } { "wall" } { "stick", x, y } { "pop", lista } { "drop", lista, punti }
--   { "blast", x, y, lista } { "bomb" } { "press" } { "clear", punti } { "round" } { "over" }
--   (le liste sono di { x, y, k })
-- =========================================================

local S = require("games.burst.settings")

local M = {}

local floor, abs, min, max, sqrt = math.floor, math.abs, math.min, math.max, math.sqrt
local sin, cos = math.sin, math.cos

M.BOMB = "bomb"

-- ---------------------------------------------------------
-- La griglia
-- ---------------------------------------------------------
function M.cols(r) return r % 2 == 1 and S.COLS or S.COLS - 1 end

-- Il centro di una cella; drop = di quante file è sceso il soffitto
function M.pos(g, r, c)
  return S.R + (c - 1) * S.D + (r % 2 == 1 and 0 or S.R), S.R + (r - 1 + g.drop) * S.ROW_H
end

function M.get(g, r, c) return g.grid[r] and g.grid[r][c] end

local ODD  = { { 0, -1 }, { 0, 1 }, { -1, -1 }, { -1, 0 }, { 1, -1 }, { 1, 0 } }
local EVEN = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { -1, 1 }, { 1, 0 }, { 1, 1 } }
function M.neighbors(r, c)
  local out = {}
  for _, d in ipairs(r % 2 == 1 and ODD or EVEN) do
    local nr, nc = r + d[1], c + d[2]
    if nr >= 1 and nc >= 1 and nc <= M.cols(nr) then out[#out + 1] = { nr, nc } end
  end
  return out
end

function M.each(g, fn)
  for r, row in pairs(g.grid) do
    for c = 1, S.COLS do
      if row[c] then fn(r, c, row[c]) end
    end
  end
end

-- Da (r, c) alle vicine, finché ok(bolla) dice di sì. Segna in seen.
local function flood(g, r, c, seen, ok)
  local list, k = { { r, c } }, 1
  seen[r * 100 + c] = true
  while list[k] do
    for _, n in ipairs(M.neighbors(list[k][1], list[k][2])) do
      local key, b = n[1] * 100 + n[2], M.get(g, n[1], n[2])
      if b and not seen[key] and ok(b) then
        seen[key] = true
        list[#list + 1] = n
      end
    end
    k = k + 1
  end
  return list
end

function M.group(g, r, c)
  local kind = g.grid[r][c].k
  return flood(g, r, c, {}, function(b) return b.k == kind end)
end

-- Le celle che non sono più appese al soffitto
function M.loose(g)
  local seen = {}
  for c = 1, S.COLS do
    if M.get(g, 1, c) and not seen[100 + c] then
      flood(g, 1, c, seen, function() return true end)
    end
  end
  local out = {}
  M.each(g, function(r, c) if not seen[r * 100 + c] then out[#out + 1] = { r, c } end end)
  return out
end

-- Toglie le celle della lista e restituisce { x, y, k } per gli effetti
local function take(g, cells)
  local out = {}
  for _, q in ipairs(cells) do
    local x, y = M.pos(g, q[1], q[2])
    out[#out + 1] = { x = x, y = y, k = g.grid[q[1]][q[2]].k }
    g.grid[q[1]][q[2]] = nil
  end
  return out
end

local function counts(g)
  local n, total = {}, 0
  M.each(g, function(_, _, b) n[b.k] = (n[b.k] or 0) + 1; total = total + 1 end)
  return n, total
end
function M.count(g) local _, total = counts(g); return total end

-- La fila più bassa occupata, contando quanto è sceso il soffitto
function M.lowest(g)
  local low = 0
  M.each(g, function(r) low = max(low, r) end)
  return low > 0 and low + g.drop or 0
end

-- ---------------------------------------------------------
-- I round: disegni simmetrici, con macchie della stessa forma
-- ---------------------------------------------------------
-- u = -1..1 (da sinistra a destra), v = 0..1 (dall'alto in basso)
local SHAPES = {
  function() return true end,                                        -- pieno
  function(u, v) return abs(u) < 1.05 - 0.75 * v end,                -- triangolo
  function(u, v) return v < 0.35 or abs(u) > 0.45 end,               -- arco
  function(u, v) return v < 0.25 or abs(abs(u) - 0.5) < 0.3 end,     -- due colonne
  function(u, v) return v < 0.3 or abs(u) < 0.35 or abs(u) > 0.8 end, -- tridente
  function(u, v) return abs(abs(u) - v) < 0.42 end,                  -- V rovesciata
}

function M.kindsFor(g)
  return min(S.LEVELS[g.level].kinds, S.FIRST_KINDS + floor(g.round / 2))
end

function M.buildRound(g, rnd)
  g.grid, g.drop = {}, 0
  g.misses, g.shots, g.streak = 0, 0, 0
  local kinds = M.kindsFor(g)
  local rows = min(S.LAST_ROWS, S.FIRST_ROWS + floor((g.round - 1) / 2))
  local shape = SHAPES[(g.round - 1) % #SHAPES + 1]
  for r = 1, rows do
    g.grid[r] = {}
    local n = M.cols(r)
    for c = 1, math.ceil(n / 2) do
      local u = (c - (n + 1) / 2) / (n / 2)
      if shape(u, (r - 1) / (rows - 1)) then
        -- spesso si copia una vicina: nascono gruppi da due o tre
        local k
        local near = {}
        for _, q in ipairs(M.neighbors(r, c)) do
          local b = M.get(g, q[1], q[2])
          if b then near[#near + 1] = b.k end
        end
        if #near > 0 and rnd() < 0.35 then
          k = near[floor(rnd() * #near) + 1]
        else
          k = floor(rnd() * kinds) + 1
        end
        g.grid[r][c] = { k = k }
        g.grid[r][n + 1 - c] = { k = k }
      end
    end
  end
  take(g, M.loose(g))
  g.cur, g.next = M.pick(g, rnd), M.pick(g, rnd)
end

-- La prossima bolla: solo forme che ci sono ancora sul campo
function M.pick(g, rnd)
  local n, list = counts(g), {}
  for k = 1, 6 do if n[k] then list[#list + 1] = k end end
  if #list == 0 then return 1 end
  return list[floor(rnd() * #list) + 1]
end

function M.newGame(level, rnd, round)
  local g = { level = level or S.DEFAULT_LEVEL, round = round or 1, score = 0,
    angle = 0, phase = "aim", phaseT = 0 }
  M.buildRound(g, rnd)
  return g
end

-- ---------------------------------------------------------
-- La strada del tiro
-- ---------------------------------------------------------
local function clampAngle(a) return max(-S.MAX_ANGLE, min(S.MAX_ANGLE, a)) end
M.clampAngle = clampAngle

local function touches(g, x, y)
  local reach = (S.D * S.TOUCH) ^ 2
  local mid = floor((y - S.R) / S.ROW_H + 0.5) + 1 - g.drop
  for r = max(1, mid - 1), mid + 1 do
    local row = g.grid[r]
    if row then
      local c0 = floor((x - S.R - (r % 2 == 1 and 0 or S.R)) / S.D) + 1
      for c = c0, c0 + 1 do
        if row[c] then
          local bx, by = M.pos(g, r, c)
          if (bx - x) ^ 2 + (by - y) ^ 2 < reach then return true end
        end
      end
    end
  end
  return false
end

-- La cella libera più vicina a (x, y) che abbia un appiglio
local function nearestCell(g, x, y)
  local best, br, bc
  local mid = floor((y - S.R) / S.ROW_H + 0.5) + 1 - g.drop
  for r = max(1, mid - 1), max(1, mid + 1) do
    for c = 1, M.cols(r) do
      if not M.get(g, r, c) then
        local cx, cy = M.pos(g, r, c)
        local d = (cx - x) ^ 2 + (cy - y) ^ 2
        if not best or d < best then
          local held = r == 1
          if not held then
            for _, n in ipairs(M.neighbors(r, c)) do
              if M.get(g, n[1], n[2]) then held = true break end
            end
          end
          if held then best, br, bc = d, r, c end
        end
      end
    end
  end
  return br, bc
end

-- Dove va una bolla sparata con questo angolo:
-- { points = { x1, y1, x2, y2... } (partenza, rimbalzi, arrivo), len, r, c }
function M.trace(g, angle)
  local x, y = S.GUN_X, S.GUN_Y
  local dx, dy = sin(angle) * S.STEP, -cos(angle) * S.STEP
  local points, len = { x, y }, 0
  local top = S.R + g.drop * S.ROW_H
  while true do
    x, y, len = x + dx, y + dy, len + S.STEP
    if x < S.R or x > S.FIELD_W - S.R then
      x = x < S.R and 2 * S.R - x or 2 * (S.FIELD_W - S.R) - x
      dx = -dx
      points[#points + 1], points[#points + 2] = x, y
    end
    if y <= top or touches(g, x, y) then break end
  end
  points[#points + 1], points[#points + 2] = x, y
  local r, c = nearestCell(g, x, y)
  return { points = points, len = len, r = r, c = c }
end

-- Il punto a distanza d lungo la strada, e quanti rimbalzi ha già fatto
function M.along(path, d)
  local p = path.points
  for i = 1, #p - 3, 2 do
    local dx, dy = p[i + 2] - p[i], p[i + 3] - p[i + 1]
    local seg = sqrt(dx * dx + dy * dy)
    if d <= seg or i == #p - 3 then
      local k = seg > 0 and min(1, d / seg) or 1
      return p[i] + dx * k, p[i + 1] + dy * k, (i - 1) / 2
    end
    d = d - seg
  end
end

-- ---------------------------------------------------------
-- Il gioco
-- ---------------------------------------------------------
local function setPhase(g, phase) g.phase, g.phaseT = phase, 0 end

function M.shoot(g, ev)
  if g.phase ~= "aim" then return false end
  g.shot = { k = g.cur, path = M.trace(g, g.angle), d = 0, walls = 0 }
  g.shots = g.shots + 1
  g.cur = nil
  setPhase(g, "fly")
  ev[#ev + 1] = { "shoot" }
  return true
end

function M.swap(g)
  if g.phase ~= "aim" or g.cur == M.BOMB then return false end
  g.cur, g.next = g.next, g.cur
  return true
end

local function dropLoose(g, ev)
  local fallen = take(g, M.loose(g))
  if #fallen == 0 then return end
  local points = #fallen * S.DROP_POINTS * min(#fallen, S.DROP_CAP)
  g.score = g.score + points
  ev[#ev + 1] = { "drop", fallen, points }
end

-- La bolla è arrivata: si attacca, scoppia, fa cadere
local function settle(g, rnd, ev)
  local shot, r, c = g.shot, g.shot.path.r, g.shot.path.c
  g.shot = nil
  g.grid[r] = g.grid[r] or {}
  g.grid[r][c] = { k = shot.k }
  local x, y = M.pos(g, r, c)
  local popped = false
  if shot.k == M.BOMB then
    local cells = {}
    M.each(g, function(br, bc)
      local bx, by = M.pos(g, br, bc)
      if (bx - x) ^ 2 + (by - y) ^ 2 <= S.BLAST ^ 2 then cells[#cells + 1] = { br, bc } end
    end)
    g.score = g.score + S.POP_POINTS * (#cells - 1)
    ev[#ev + 1] = { "blast", x, y, take(g, cells) }
    dropLoose(g, ev)
    popped = true
  else
    local cells = M.group(g, r, c)
    if #cells >= S.MATCH then
      g.score = g.score + S.POP_POINTS * #cells
      ev[#ev + 1] = { "pop", take(g, cells), S.POP_POINTS * #cells }
      dropLoose(g, ev)
      popped = true
      g.streak = g.streak + 1
    else
      ev[#ev + 1] = { "stick", x, y }
      g.streak = 0
    end
  end

  if M.count(g) == 0 then
    local bonus = max(S.CLEAR_MIN, S.CLEAR_POINTS - S.SHOT_COST * g.shots)
    g.score = g.score + bonus
    ev[#ev + 1] = { "clear", bonus }
    setPhase(g, "clear")
    return
  end
  if not popped then
    g.misses = g.misses + 1
    if g.misses >= S.LEVELS[g.level].misses then
      g.misses, g.drop = 0, g.drop + 1
      ev[#ev + 1] = { "press" }
    end
  end
  if M.lowest(g) > S.MAX_ROWS then
    setPhase(g, "over")
    ev[#ev + 1] = { "over" }
    return
  end

  -- La prossima: chi non serve più (forma sparita dal campo) si cambia
  local n = counts(g)
  if g.streak >= S.STREAK then
    g.streak = 0
    g.cur = M.BOMB
    ev[#ev + 1] = { "bomb" }
  else
    g.cur, g.next = g.next, M.pick(g, rnd)
  end
  if g.cur ~= M.BOMB and not n[g.cur] then g.cur = M.pick(g, rnd) end
  if not n[g.next] then g.next = M.pick(g, rnd) end
  setPhase(g, "aim")
end

function M.update(g, dt, rnd, ev)
  ev = ev or {}
  g.phaseT = g.phaseT + dt
  if g.phase == "fly" then
    local shot = g.shot
    shot.d = shot.d + S.SPEED * dt
    if shot.d >= shot.path.len then
      settle(g, rnd, ev)
    else
      local _, _, walls = M.along(shot.path, shot.d)
      if walls > shot.walls then shot.walls = walls; ev[#ev + 1] = { "wall" } end
    end
  elseif g.phase == "clear" and g.phaseT >= S.CLEAR_TIME then
    g.round = g.round + 1
    M.buildRound(g, rnd)
    setPhase(g, "aim")
    ev[#ev + 1] = { "round" }
  end
  return ev
end

-- =========================================================
-- La DEMO: prova tutti gli angoli e dà un voto a ogni arrivo
-- =========================================================
local function rate(g, kind, path)
  local r, c = path.r, path.c
  g.grid[r] = g.grid[r] or {}
  g.grid[r][c] = { k = kind }
  local vote = -r * 2
  if kind == M.BOMB then
    vote = vote + 15 * #M.neighbors(r, c)
    for _, n in ipairs(M.neighbors(r, c)) do if M.get(g, n[1], n[2]) then vote = vote + 15 end end
  else
    local cells = M.group(g, r, c)
    if #cells >= S.MATCH then
      local saved = {}
      for _, q in ipairs(cells) do
        saved[#saved + 1] = { q[1], q[2], g.grid[q[1]][q[2]] }
        g.grid[q[1]][q[2]] = nil
      end
      vote = vote + 40 + 10 * #cells + 25 * #M.loose(g)
      for _, q in ipairs(saved) do g.grid[q[1]][q[2]] = q[3] end
    else
      -- niente scoppio: meglio accanto a una uguale, e senza coprire le altre
      vote = vote + 14 * (#cells - 1)
      for _, n in ipairs(M.neighbors(r, c)) do
        local b = M.get(g, n[1], n[2])
        if b and b.k ~= kind then vote = vote - 3 end
      end
      if r + g.drop > S.MAX_ROWS - 1 then vote = vote - 200 end
    end
  end
  g.grid[r][c] = nil
  return vote
end

-- Restituisce l'angolo migliore, il suo voto e se conviene scambiare
function M.bestShot(g)
  local best, angle, swap = -1e9, 0, false
  for i = -52, 52 do
    local a = i / 52 * S.MAX_ANGLE * 0.97
    local path = M.trace(g, a)
    if path.r then
      local v = rate(g, g.cur, path) - abs(a) * 2
      if v > best then best, angle, swap = v, a, false end
      if g.cur ~= M.BOMB and g.next ~= g.cur then
        v = rate(g, g.next, path) - abs(a) * 2 - 8
        if v > best then best, angle, swap = v, a, true end
      end
    end
  end
  return angle, best, swap
end

return M
