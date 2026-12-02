-- =========================================================
-- games/flap/logic.lua – le regole di Flap, senza disegno né suoni
-- (così i test in tests/flap possono provarle da sole).
--
-- Un punto vola a x fissa; la gravità lo tira giù, ogni battito
-- (flap) gli dà una spinta in su. Le porte scorrono da destra a
-- sinistra: passare in mezzo a una porta = 1 punto. Toccare una
-- colonna o la terra = fine. Il cielo invece ferma e basta.
--
--   local g = Logic.new(S.SPEEDS[2], rng)
--   Logic.flap(g)                      -- battito (parte anche la partita)
--   local ev = Logic.update(g, dt, rng) -- lista di eventi: "score", "hit"
-- =========================================================

local S = require("games.flap.settings")

local M = {}

local function floorY() return S.FIELD_H - S.GROUND end

-- Il centro del varco di una nuova porta: a caso, ma non troppo
-- lontano dal varco precedente (altrimenti sarebbe impossibile)
local function gapCenter(g, rng)
  local half = g.speed.gap / 2
  local lo, hi = S.GAP_MARGIN + half, floorY() - S.GAP_MARGIN - half
  if g.lastGap then
    lo = math.max(lo, g.lastGap - S.MAX_SHIFT)
    hi = math.min(hi, g.lastGap + S.MAX_SHIFT)
  end
  local y = lo + (hi - lo) * rng()
  g.lastGap = y
  return y
end

local function addGate(g, x, rng)
  g.gates[#g.gates + 1] = { x = x, y = gapCenter(g, rng), passed = false }
end

function M.new(speed, rng)
  local g = {
    speed = speed,
    y = floorY() * 0.45, vy = 0,
    phase = "ready",          -- "ready" -> "play" -> "fall" -> "over"
    score = 0, time = 0,
    gates = {}, lastGap = nil,
    scroll = 0,               -- quanto è scorso il mondo (per lo sfondo)
  }
  local x = S.FIELD_W + S.FIRST_GATE - S.GATE_EVERY
  while x < S.FIELD_W + S.GATE_EVERY * 2 do
    addGate(g, x, rng)
    x = x + S.GATE_EVERY
  end
  return g
end

-- Velocità di scorrimento adesso (cresce piano con le porte)
function M.scrollSpeed(g)
  local steps = math.floor(g.score / S.RAMP_EVERY)
  return g.speed.scroll * math.min(S.MAX_RAMP, S.RAMP ^ steps)
end

function M.flap(g)
  if g.phase == "ready" then g.phase = "play" end
  if g.phase ~= "play" then return false end
  g.vy = S.FLAP_V
  return true
end

-- Il punto tocca questa porta? (quadrato contro due rettangoli)
function M.hits(g, gate)
  local r = S.BIRD_R
  if S.BIRD_X + r <= gate.x or S.BIRD_X - r >= gate.x + S.GATE_W then return false end
  local half = g.speed.gap / 2
  return g.y - r < gate.y - half or g.y + r > gate.y + half
end

-- La prossima porta davanti al punto (per la demo e il disegno)
function M.nextGate(g)
  for _, gate in ipairs(g.gates) do
    if gate.x + S.GATE_W >= S.BIRD_X - S.BIRD_R then return gate end
  end
  return nil
end

function M.update(g, dt, rng)
  local events = {}
  g.time = g.time + dt
  if g.phase == "ready" then
    g.y = floorY() * 0.45 + math.sin(g.time * 4) * 6   -- galleggia, aspetta
    return events
  end
  if g.phase == "over" then return events end

  -- Gravità
  g.vy = math.min(S.MAX_FALL, g.vy + S.GRAVITY * dt)
  g.y = g.y + g.vy * dt
  if g.y - S.BIRD_R < 0 then g.y, g.vy = S.BIRD_R, 0 end
  if g.y + S.BIRD_R >= floorY() then
    g.y = floorY() - S.BIRD_R
    if g.phase == "play" then events[#events + 1] = "hit" end
    g.phase = "over"
    events[#events + 1] = "ground"
    return events
  end
  if g.phase == "fall" then return events end

  -- Scorrimento delle porte
  local dx = M.scrollSpeed(g) * dt
  g.scroll = g.scroll + dx
  for _, gate in ipairs(g.gates) do
    gate.x = gate.x - dx
    if not gate.passed and gate.x + S.GATE_W < S.BIRD_X - S.BIRD_R then
      gate.passed = true
      g.score = g.score + 1
      events[#events + 1] = "score"
    end
  end
  if g.gates[1] and g.gates[1].x + S.GATE_W < -4 then table.remove(g.gates, 1) end
  local last = g.gates[#g.gates]
  if last.x < S.FIELD_W + S.GATE_EVERY then addGate(g, last.x + S.GATE_EVERY, rng) end

  -- Urti: la partita finisce, il punto cade a terra
  for _, gate in ipairs(g.gates) do
    if M.hits(g, gate) then
      g.phase = "fall"
      g.vy = math.max(g.vy, 0)
      events[#events + 1] = "hit"
      break
    end
  end
  return events
end

-- ---------------------------------------------------------
-- Demo: batte le ali quando sta sotto il centro del varco e scende.
-- aim (facoltativo) sposta il bersaglio (la demo "sbaglia apposta").
-- Restituisce true se in questo passo deve battere.
-- ---------------------------------------------------------
function M.demoWants(g, aim)
  local gate = M.nextGate(g)
  local target = gate and gate.y + g.speed.gap * 0.18 or floorY() * 0.5
  target = target + (aim or 0)
  return g.y > target and g.vy > -40
end

return M
