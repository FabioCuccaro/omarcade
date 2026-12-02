-- =========================================================
-- games/invaders/logic.lua – le regole di Invaders, senza grafica
-- né suoni: nessuna chiamata a love.*
--
-- Il campo è S.FIELD_W x S.FIELD_H (y verso il basso). Lo stato:
--   aliens   lista { c, r, x, y, kind, points, alive }
--   dir      +1 / -1: dove va la formazione
--   player   { x (centro) }
--   shot     il colpo del cannone { x, y } o nil (uno alla volta)
--   bombs    i colpi degli alieni { x, y, kind }
--   bunkers  { x, y, cells[r][c] = true } (mattoncini da S.CELL px)
--   ufo      { x, dir, points } o nil
--   phase    "play" | "hit" | "clear" | "over"
--   score, lives, wave, frame (0/1: le zampe degli alieni)
--
-- update(g, dt, input, rng) restituisce gli EVENTI del passo:
--   { "step", n } { "shot" } { "alien", a } { "ufo_on" } { "ufo", points, x }
--   { "bunker" } { "hit" } { "extra" } { "clear" } { "over", why }
-- input = { dir = -1|0|1, target = x | nil, fire = true|nil }
--
-- I colpi sono veloci e i mattoncini piccoli: per non "saltarli" tra
-- un frame e l'altro ogni colpo controlla tutto il tratto percorso
-- (un segmento), non solo dove arriva.
-- =========================================================

local S = require("games.invaders.settings")

local M = {}

local FW = S.FIELD_W

local function between(rng, a, b) return a + (b - a) * rng() end

-- ---------------------------------------------------------
-- Una nuova ondata
-- ---------------------------------------------------------
local function waveTop(wave)
  return S.TOP + math.min(S.MAX_WAVE_DROP, (wave - 1) * S.WAVE_DROP)
end

function M.buildWave(g)
  g.aliens = {}
  local width = (S.COLS - 1) * S.DX + S.ALIEN_W
  local x0 = (FW - width) / 2
  local y0 = waveTop(g.wave)
  for r = 1, S.ROWS do
    for c = 1, S.COLS do
      g.aliens[#g.aliens + 1] = {
        c = c, r = r, x = x0 + (c - 1) * S.DX, y = y0 + (r - 1) * S.DY,
        kind = S.KINDS[r], points = S.POINTS[r], alive = true,
      }
    end
  end
  g.total = #g.aliens
  g.dir, g.stepT, g.beat, g.frame = 1, 0, 0, 0
  g.bombs, g.shot = {}, nil
  g.bombT = 1.2
end

function M.buildBunkers()
  local out = {}
  local bw = #S.BUNKER_SHAPE[1] * S.CELL
  for i = 1, S.BUNKERS do
    local cx = FW * i / (S.BUNKERS + 1)
    local b = { x = math.floor(cx - bw / 2), y = S.BUNKER_Y, cells = {} }
    for r, line in ipairs(S.BUNKER_SHAPE) do
      b.cells[r] = {}
      for c = 1, #line do b.cells[r][c] = line:sub(c, c) == "#" end
    end
    out[i] = b
  end
  return out
end

function M.newGame(speed)
  local g = {
    speed = speed or S.DEFAULT_SPEED,
    score = 0, lives = S.LIVES, wave = 1, extraGiven = false,
    player = { x = FW / 2 },
    phase = "play", timer = 0,
    ufo = nil, ufoT = 12,
    shots = 0, kills = 0,
  }
  g.k = S.SPEEDS[g.speed].k
  g.bunkers = M.buildBunkers()
  M.buildWave(g)
  return g
end

function M.alive(g)
  local n = 0
  for _, a in ipairs(g.aliens) do if a.alive then n = n + 1 end end
  return n
end

-- Quanto dura un passo adesso: meno alieni, più veloce
function M.stepTime(g)
  local left = M.alive(g) / g.total
  local t = S.STEP_TIME * (0.06 + 0.94 * left) * (S.WAVE_SPEEDUP ^ (math.min(g.wave, 8) - 1)) / g.k
  return math.max(S.STEP_MIN, t)
end

-- ---------------------------------------------------------
-- Un passo della formazione: di lato, o giù e si gira al bordo
-- ---------------------------------------------------------
local function bounds(g)
  local minX, maxX, maxY = math.huge, -math.huge, -math.huge
  for _, a in ipairs(g.aliens) do
    if a.alive then
      minX = math.min(minX, a.x); maxX = math.max(maxX, a.x + S.ALIEN_W)
      maxY = math.max(maxY, a.y + S.ALIEN_H)
    end
  end
  return minX, maxX, maxY
end
M.bounds = bounds

function M.march(g)
  local minX, maxX = bounds(g)
  local dx, dy = g.dir * S.STEP_X, 0
  if (g.dir > 0 and maxX + dx > FW - S.MARGIN) or (g.dir < 0 and minX + dx < S.MARGIN) then
    dx, dy = 0, S.STEP_DOWN
    g.dir = -g.dir
  end
  for _, a in ipairs(g.aliens) do a.x, a.y = a.x + dx, a.y + dy end
  g.frame = 1 - g.frame
  g.beat = g.beat % 4 + 1
  return dy > 0
end

-- ---------------------------------------------------------
-- Le protezioni
-- ---------------------------------------------------------
-- Il mattoncino (bunker, r, c) che contiene il punto, se c'è
local function cellAt(g, x, y)
  for _, b in ipairs(g.bunkers) do
    local c = math.floor((x - b.x) / S.CELL) + 1
    local r = math.floor((y - b.y) / S.CELL) + 1
    if b.cells[r] and b.cells[r][c] then return b, r, c end
  end
  return nil
end
M.cellAt = cellAt

-- Un colpo sbriciola un po' attorno al punto colpito
local CHIP = { { 0, 0 }, { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 }, { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 } }
local function crumble(b, r, c, rng)
  for k, d in ipairs(CHIP) do
    local rr, cc = r + d[1], c + d[2]
    if b.cells[rr] and b.cells[rr][cc] ~= nil and (k <= 5 or rng() < 0.5) then b.cells[rr][cc] = false end
  end
end

function M.cellsLeft(b)
  local n = 0
  for _, row in pairs(b.cells) do for _, on in pairs(row) do if on then n = n + 1 end end end
  return n
end

-- Lungo il tratto verticale x, da y0 a y1: il primo mattoncino toccato
local function sweepBunker(g, x, y0, y1)
  local stepY = y1 >= y0 and 1 or -1
  for y = y0, y1, stepY do
    local b, r, c = cellAt(g, x, y)
    if b then return b, r, c end
  end
  return nil
end

-- Gli alieni che scendono sopra le protezioni le cancellano
local function aliensEatBunkers(g)
  for _, a in ipairs(g.aliens) do
    if a.alive and a.y + S.ALIEN_H >= S.BUNKER_Y then
      for _, b in ipairs(g.bunkers) do
        for r, row in pairs(b.cells) do
          for c in pairs(row) do
            local cx, cy = b.x + (c - 1) * S.CELL, b.y + (r - 1) * S.CELL
            if cx + S.CELL > a.x and cx < a.x + S.ALIEN_W and cy + S.CELL > a.y and cy < a.y + S.ALIEN_H then
              row[c] = false
            end
          end
        end
      end
    end
  end
end

-- ---------------------------------------------------------
-- Il colpo del cannone: segmento da y0 a y1 (sale)
-- ---------------------------------------------------------
local function alienOnSegment(g, x, y0, y1)
  local best, bestY
  for _, a in ipairs(g.aliens) do
    if a.alive and x >= a.x and x <= a.x + S.ALIEN_W and a.y <= y0 and a.y + S.ALIEN_H >= y1 then
      -- il primo che incontra salendo: quello più in basso
      if not bestY or a.y > bestY then best, bestY = a, a.y end
    end
  end
  return best
end

local function addScore(g, pts, ev)
  g.score = g.score + pts
  if not g.extraGiven and g.score >= S.EXTRA_AT then
    g.extraGiven = true
    if g.lives < S.MAX_LIVES then g.lives = g.lives + 1 end
    ev[#ev + 1] = { "extra" }
  end
end

-- Le colonne che possono sparare: per ognuna l'alieno più in basso
local function shooters(g)
  local low = {}
  for _, a in ipairs(g.aliens) do
    if a.alive and (not low[a.c] or a.y > low[a.c].y) then low[a.c] = a end
  end
  local list = {}
  for c = 1, S.COLS do if low[c] then list[#list + 1] = low[c] end end
  return list
end

local function fireBomb(g, rng)
  local list = shooters(g)
  if #list == 0 then return end
  local a
  if rng() < S.AIMED then
    -- dalla colonna più vicina al cannone
    local bestD
    for _, s in ipairs(list) do
      local d = math.abs(s.x + S.ALIEN_W / 2 - g.player.x)
      if not bestD or d < bestD then a, bestD = s, d end
    end
  else
    a = list[math.min(#list, math.floor(rng() * #list) + 1)]
  end
  g.bombs[#g.bombs + 1] = { x = math.floor(a.x + S.ALIEN_W / 2), y = a.y + S.ALIEN_H, kind = (a.c % 2) + 1 }
end

-- ---------------------------------------------------------
-- Un passo del gioco
-- ---------------------------------------------------------
function M.update(g, dt, input, rng)
  local ev = {}
  input = input or {}
  g.timer = g.timer + dt

  if g.phase == "over" then return ev end
  if g.phase == "hit" then
    if g.timer >= S.HIT_TIME then
      if g.lives <= 0 then
        g.phase = "over"; ev[#ev + 1] = { "over", "lives" }
      else
        g.phase, g.timer = "play", 0
        g.player.x = FW / 2
      end
    end
    return ev
  end
  if g.phase == "clear" then
    if g.timer >= S.CLEAR_TIME then
      g.wave = g.wave + 1
      M.buildWave(g)
      g.bunkers = M.buildBunkers()
      g.phase, g.timer = "play", 0
    end
    return ev
  end

  -- Il cannone
  local p = g.player
  local dir = input.dir or 0
  if input.target and dir == 0 then
    local d = input.target - p.x
    local maxMove = S.PLAYER_SPEED * dt
    p.x = p.x + math.max(-maxMove, math.min(maxMove, d))
  else
    p.x = p.x + dir * S.PLAYER_SPEED * dt
  end
  local half = S.PLAYER_W / 2
  p.x = math.max(half + 2, math.min(FW - half - 2, p.x))

  if input.fire and not g.shot then
    g.shot = { x = math.floor(p.x), y = S.PLAYER_Y - 1 }
    g.shots = g.shots + 1
    ev[#ev + 1] = { "shot" }
  end

  -- Il colpo sale (s.y = la punta): il tratto coperto in questo
  -- passo va dalla vecchia coda (s.y + SHOT_H) alla nuova punta y1
  if g.shot then
    local s = g.shot
    local y1 = s.y - S.SHOT_SPEED * dt
    -- prima i colpi degli alieni (si annullano a vicenda), poi le protezioni, poi gli alieni
    for k = #g.bombs, 1, -1 do
      local b = g.bombs[k]
      if math.abs(b.x - s.x) <= 2 and b.y + S.BOMB_H >= y1 and b.y <= s.y + S.SHOT_H then
        table.remove(g.bombs, k)
        g.shot = nil
        ev[#ev + 1] = { "cancel", s.x, b.y }
        break
      end
    end
    if g.shot then
      local bk, r, c = sweepBunker(g, s.x, math.floor(s.y + S.SHOT_H), math.floor(y1))
      local a = alienOnSegment(g, s.x, s.y + S.SHOT_H, y1)
      local bunkerY = bk and (bk.y + (r - 1) * S.CELL) or nil
      if bk and (not a or bunkerY > a.y) then
        crumble(bk, r, c, rng)
        g.shot = nil
        ev[#ev + 1] = { "bunker" }
      elseif a then
        a.alive = false
        g.kills = g.kills + 1
        addScore(g, a.points, ev)
        g.shot = nil
        ev[#ev + 1] = { "alien", a }
      elseif g.ufo and s.x >= g.ufo.x and s.x <= g.ufo.x + S.UFO_W and y1 <= S.UFO_Y + S.UFO_H and s.y + S.SHOT_H >= S.UFO_Y then
        addScore(g, g.ufo.points, ev)
        ev[#ev + 1] = { "ufo", g.ufo.points, g.ufo.x + S.UFO_W / 2 }
        g.ufo = nil
        g.shot = nil
      elseif y1 < 0 then
        g.shot = nil
      else
        s.y = y1
      end
    end
  end

  -- Ondata finita?
  if M.alive(g) == 0 then
    g.phase, g.timer = "clear", 0
    g.ufo = nil
    ev[#ev + 1] = { "clear" }
    return ev
  end

  -- La formazione marcia
  g.stepT = g.stepT + dt
  local st = M.stepTime(g)
  if g.stepT >= st then
    g.stepT = g.stepT - st
    M.march(g)
    ev[#ev + 1] = { "step", g.beat }
    aliensEatBunkers(g)
    local _, _, maxY = bounds(g)
    if maxY >= S.PLAYER_Y then
      -- sono arrivati giù: la partita finisce subito
      g.lives = 0
      g.phase, g.timer = "over", 0
      ev[#ev + 1] = { "over", "invaded" }
      return ev
    end
  end

  -- Gli alieni sparano
  g.bombT = g.bombT - dt
  local maxBombs = math.min(S.MAX_BOMBS + math.floor((g.wave - 1) / 2), 6)
  if g.bombT <= 0 then
    if #g.bombs < maxBombs then fireBomb(g, rng) end
    g.bombT = between(rng, S.BOMB_TIME[1], S.BOMB_TIME[2]) / g.k / (1 + 0.08 * (math.min(g.wave, 8) - 1))
  end

  -- I colpi degli alieni scendono
  local px0, px1 = p.x - half, p.x + half
  for k = #g.bombs, 1, -1 do
    local b = g.bombs[k]
    local y1 = b.y + S.BOMB_SPEED * g.k * dt
    local bk, r, c = sweepBunker(g, b.x, math.floor(b.y), math.floor(y1 + S.BOMB_H))
    if bk then
      crumble(bk, r, c, rng)
      table.remove(g.bombs, k)
      ev[#ev + 1] = { "bunker" }
    elseif b.x >= px0 and b.x <= px1 and y1 + S.BOMB_H >= S.PLAYER_Y + 2 and b.y <= S.PLAYER_Y + S.PLAYER_H then
      table.remove(g.bombs, k)
      g.lives = g.lives - 1
      g.phase, g.timer = "hit", 0
      g.bombs, g.shot = {}, nil
      ev[#ev + 1] = { "hit" }
      return ev
    elseif y1 > S.FIELD_H then
      table.remove(g.bombs, k)
    else
      b.y = y1
    end
  end

  -- La nave misteriosa
  if g.ufo then
    g.ufo.x = g.ufo.x + g.ufo.dir * S.UFO_SPEED * dt
    if g.ufo.x < -S.UFO_W - 4 or g.ufo.x > FW + 4 then g.ufo = nil end
  else
    g.ufoT = g.ufoT - dt
    if g.ufoT <= 0 and M.alive(g) >= 8 then
      local dirU = rng() < 0.5 and 1 or -1
      g.ufo = { x = dirU > 0 and -S.UFO_W or FW, dir = dirU,
        points = S.UFO_POINTS[math.min(#S.UFO_POINTS, math.floor(rng() * #S.UFO_POINTS) + 1)] }
      g.ufoT = between(rng, S.UFO_TIME[1], S.UFO_TIME[2])
      ev[#ev + 1] = { "ufo_on" }
    end
  end
  return ev
end

-- ---------------------------------------------------------
-- La demo: si mette sotto un alieno, spara, e scansa i colpi
-- ---------------------------------------------------------
function M.demoInput(g, rng)
  local p = g.player
  rng = rng or math.random
  -- un colpo che sta per arrivare? via di lato
  for _, b in ipairs(g.bombs) do
    if b.y > S.PLAYER_Y - 90 and math.abs(b.x - p.x) < S.PLAYER_W then
      if rng() < S.DEMO_SLIP then return { dir = 0 } end
      local away = (b.x > p.x) and -1 or 1
      if p.x < 20 then away = 1 elseif p.x > FW - 20 then away = -1 end
      return { dir = away }
    end
  end
  -- il bersaglio: la nave, se passa; se no il punto più vicino sotto un
  -- alieno da cui si spara libero (non da sotto le proprie protezioni)
  local function free(x)
    for y = S.BUNKER_Y, S.BUNKER_Y + #S.BUNKER_SHAPE * S.CELL, S.CELL do
      if cellAt(g, math.floor(x), y) then return false end
    end
    return true
  end
  local tx
  if g.ufo and g.ufo.x > 10 and g.ufo.x < FW - 30 then
    tx = g.ufo.x + S.UFO_W / 2 + g.ufo.dir * 16
  else
    local bestD
    for _, a in ipairs(shooters(g)) do
      for x = a.x + 2, a.x + S.ALIEN_W - 2, 2 do
        local d = math.abs(x + g.dir * 2 - p.x)
        if free(x) and (not bestD or d < bestD) then tx, bestD = x + g.dir * 2, d end
      end
    end
    if not tx then
      local a = shooters(g)[1]
      if a then tx = a.x + S.ALIEN_W / 2 end
    end
  end
  -- non mettersi sotto un colpo che scende
  if tx then
    for _, b in ipairs(g.bombs) do
      if math.abs(b.x - tx) < S.PLAYER_W and b.y > S.PLAYER_Y - 160 then tx = tx + (tx < FW / 2 and 30 or -30) end
    end
  end
  -- spara se sopra c'è un alieno (o la nave), non solo il bersaglio
  local above = false
  for _, a in ipairs(g.aliens) do
    if a.alive and p.x >= a.x + 1 and p.x <= a.x + S.ALIEN_W - 1 then above = true break end
  end
  if g.ufo and p.x >= g.ufo.x and p.x <= g.ufo.x + S.UFO_W then above = true end
  -- ...ma non contro le proprie protezioni
  local blocked = false
  for y = S.BUNKER_Y, S.BUNKER_Y + #S.BUNKER_SHAPE * S.CELL, S.CELL do
    if cellAt(g, math.floor(p.x), y) then blocked = true break end
  end
  return { target = tx, fire = not blocked and (above or (tx and math.abs(tx - p.x) < 5)) }
end

return M
