-- =========================================================
-- games/breakout/logic.lua – le regole e la fisica di Breakout,
-- senza grafica né suoni: nessuna chiamata a love.*
--
-- Il campo è S.FIELD_W x S.FIELD_H (y verso il basso). Lo stato:
--   bricks  lista di mattoni { c, r, x, y, w, h, kind, hp }
--   paddle  { x (centro), w }
--   balls   lista di palle { x, y, dx, dy } (dx, dy = direzione lunga 1)
--   powers  capsule che cadono { x, y, kind }
--   phase   "serve" (palla sulla racchetta) | "play" | "lost" | "clear" | "over"
--   score, lives, stage, loop, combo, hits, wide, slow (secondi rimasti)
--
-- update() restituisce gli EVENTI di quel passo (per suoni ed
-- effetti), così chi disegna non deve capire la fisica:
--   { "paddle" } { "wall" } { "brick", brick, broken, combo }
--   { "steel", brick } { "power", kind } { "drop", brick } { "lost" }
--   { "serve" } { "clear" } { "over" }
-- =========================================================

local S      = require("games.breakout.settings")
local Stages = require("games.breakout.stages")

local M = {}

M.STAGES = Stages
local FW, FH = S.FIELD_W, S.FIELD_H
local R = S.BALL_R

-- ---------------------------------------------------------
-- I mattoni di un livello
-- ---------------------------------------------------------
function M.buildStage(n)
  local rows = Stages[(n - 1) % #Stages + 1]
  local out = {}
  for r, line in ipairs(rows) do
    for c = 1, S.COLS do
      local ch = line:sub(c, c)
      if ch ~= "." and ch ~= "" then
        local kind = tonumber(ch) or ch       -- 1, 2, 3, "P", "#"
        out[#out + 1] = {
          c = c, r = r,
          x = S.BRICK_LEFT + (c - 1) * (S.BRICK_W + S.BRICK_GAP),
          y = S.BRICK_TOP + (r - 1) * (S.BRICK_H + S.BRICK_GAP),
          w = S.BRICK_W, h = S.BRICK_H,
          kind = kind,
          hp = (kind == "P" or kind == "#") and 1 or kind,
        }
      end
    end
  end
  return out
end

-- Quanti mattoni da rompere restano (l'acciaio non conta)
function M.left(g)
  local n = 0
  for _, b in ipairs(g.bricks) do
    if b.kind ~= "#" then n = n + 1 end
  end
  return n
end

local function resetBall(g)
  g.balls = { { x = g.paddle.x, y = S.PADDLE_Y - R - 1, dx = 0, dy = -1 } }
  g.stuck = 0                 -- offset della palla sulla racchetta
  g.phase, g.timer = "serve", 0
  g.combo = 0
  g.slip = false
end

function M.newGame(speed)
  local g = {
    speed = speed or S.DEFAULT_SPEED,
    score = 0, lives = S.LIVES, stage = 1, loop = 0,
    combo = 0, bestCombo = 0, hits = 0,
    wide = 0, slow = 0,
    powers = {},
    paddle = { x = FW / 2, w = S.PADDLE_W },
    aim = 0,
  }
  g.bricks = M.buildStage(1)
  resetBall(g)
  return g
end

-- Il numero del livello "assoluto" (dopo un giro: 9, 10...)
function M.stageNumber(g)
  return g.loop * #Stages + g.stage
end

-- Velocità della palla adesso (pixel al secondo)
function M.ballSpeed(g)
  local v = S.SPEEDS[g.speed].ball
  v = v * S.LOOP_SPEEDUP ^ g.loop
  v = v * math.min(S.MAX_SPEEDUP, S.SPEEDUP ^ math.floor(g.hits / S.SPEEDUP_EVERY))
  if g.slow > 0 then v = v * S.SLOW_FACTOR end
  return v
end

-- Moltiplicatore della combo: 1 al primo mattone, poi +1 ogni 2
function M.multiplier(combo)
  return math.min(S.COMBO_CAP, 1 + math.floor(math.max(0, combo - 1) / 2))
end

-- ---------------------------------------------------------
-- La racchetta: verso target (x del campo) a velocità massima
-- maxSpeed (nil = subito, come il dito), oppure con dir (-1/0/1)
-- ---------------------------------------------------------
local function movePaddle(g, dt, input)
  local p = g.paddle
  p.w = g.wide > 0 and S.PADDLE_WIDE or S.PADDLE_W
  if input.target then
    local d = input.target - p.x
    if input.speed then
      local step = input.speed * dt
      d = math.max(-step, math.min(step, d))
    end
    p.x = p.x + d
  elseif input.dir and input.dir ~= 0 then
    p.x = p.x + input.dir * S.PADDLE_SPEED * dt
  end
  p.x = math.max(p.w / 2, math.min(FW - p.w / 2, p.x))
end

-- La palla rimbalza sulla racchetta: l'angolo dipende da DOVE la
-- colpisce (al centro va dritta in su, sui bordi parte di lato)
local function bounceOnPaddle(g, ball)
  local p = g.paddle
  local rel = (ball.x - p.x) / (p.w / 2 + R)
  rel = math.max(-1, math.min(1, rel))
  local a = rel * S.MAX_ANGLE
  ball.dx, ball.dy = math.sin(a), -math.cos(a)
  ball.y = S.PADDLE_Y - R - 0.01
end

-- I mattoni che toccano la palla (cerchio come quadrato: basta qui)
local function brickAt(g, x, y)
  for k, b in ipairs(g.bricks) do
    if x + R > b.x and x - R < b.x + b.w and y + R > b.y and y - R < b.y + b.h then
      return b, k
    end
  end
  return nil
end

local function hitBrick(g, b, k, events, random)
  if b.kind == "#" then
    events[#events + 1] = { "steel", b }
    return
  end
  b.hp = b.hp - 1
  g.combo = g.combo + 1
  g.bestCombo = math.max(g.bestCombo, g.combo)
  local broken = b.hp <= 0
  if broken then
    table.remove(g.bricks, k)
    g.hits = g.hits + 1
    g.score = g.score + S.POINTS[b.kind] * M.multiplier(g.combo)
    if b.kind == "P" then
      local list = S.POWERS
      local kind = list[math.floor(random() * #list) + 1]
      g.powers[#g.powers + 1] = { x = b.x + b.w / 2, y = b.y + b.h / 2, kind = kind }
      events[#events + 1] = { "drop", b }
    end
  else
    g.score = g.score + 1
  end
  events[#events + 1] = { "brick", b, broken, g.combo }
end

-- ---------------------------------------------------------
-- Una palla avanza di "dist" pixel, a passettini (mai più di 2 px:
-- così non attraversa un mattone). Si muove prima in x poi in y:
-- se tocca qualcosa muovendosi in x rimbalza di lato, in y in alto/basso.
-- Restituisce false se la palla è caduta sotto il campo.
-- ---------------------------------------------------------
local function moveBall(g, ball, dist, events, random)
  local steps = math.max(1, math.ceil(dist / 2))
  local s = dist / steps
  for _ = 1, steps do
    -- asse x
    ball.x = ball.x + ball.dx * s
    if ball.x - R < 0 then ball.x, ball.dx = R, math.abs(ball.dx); events[#events + 1] = { "wall" }
    elseif ball.x + R > FW then ball.x, ball.dx = FW - R, -math.abs(ball.dx); events[#events + 1] = { "wall" } end
    local b, k = brickAt(g, ball.x, ball.y)
    if b then
      ball.x = ball.x - ball.dx * s
      ball.dx = -ball.dx
      hitBrick(g, b, k, events, random)
    end
    -- asse y
    local oldY = ball.y
    ball.y = ball.y + ball.dy * s
    if ball.y - R < 0 then ball.y, ball.dy = R, math.abs(ball.dy); events[#events + 1] = { "wall" } end
    b, k = brickAt(g, ball.x, ball.y)
    if b then
      ball.y = ball.y - ball.dy * s
      ball.dy = -ball.dy
      hitBrick(g, b, k, events, random)
    end
    -- racchetta: solo scendendo, e solo se prima era sopra
    local p = g.paddle
    if ball.dy > 0 and oldY + R <= S.PADDLE_Y + 1 and ball.y + R >= S.PADDLE_Y
      and ball.x + R >= p.x - p.w / 2 and ball.x - R <= p.x + p.w / 2 then
      bounceOnPaddle(g, ball)
      g.combo = 0
      g.aim = (random() * 2 - 1) * 0.6        -- (la demo mira un po' a caso...
      g.slip = random() < S.DEMO_SLIP          --  ...e ogni tanto sbaglia)
      events[#events + 1] = { "paddle" }
    end
    if ball.y - R > FH then return false end
  end
  return true
end

local function applyPower(g, kind, events)
  if kind == "W" then g.wide = S.POWER_TIME
  elseif kind == "S" then g.slow = S.POWER_TIME
  elseif kind == "L" then g.lives = math.min(S.MAX_LIVES, g.lives + 1)
  elseif kind == "M" then
    local src = g.balls[1]
    if src then
      for _, a in ipairs({ -0.45, 0.45 }) do
        local ca, sa = math.cos(a), math.sin(a)
        local dx, dy = src.dx * ca - src.dy * sa, src.dx * sa + src.dy * ca
        if dy > -0.3 and dy < 0.3 then dy = dy < 0 and -0.3 or 0.3 end
        local n = math.sqrt(dx * dx + dy * dy)
        g.balls[#g.balls + 1] = { x = src.x, y = src.y, dx = dx / n, dy = dy / n }
      end
    end
  end
  events[#events + 1] = { "power", kind }
end

-- ---------------------------------------------------------
-- Un passo di gioco.
--   input = { dir = -1/0/1, target = x o nil, speed = nil o px/s,
--             launch = true per lanciare la palla }
--   random = funzione 0..1 (per i bonus)
-- =========================================================
function M.update(g, dt, input, random)
  random = random or math.random
  local events = {}
  if g.phase == "over" then return events end
  g.timer = g.timer + dt
  input = input or {}

  if g.phase == "clear" then
    if g.timer >= S.CLEAR_TIME then
      g.stage = g.stage + 1
      if g.stage > #Stages then g.stage, g.loop = 1, g.loop + 1 end
      g.bricks = M.buildStage(g.stage)
      g.powers, g.wide, g.slow = {}, 0, 0
      g.paddle.x = FW / 2
      resetBall(g)
    end
    return events
  end
  if g.phase == "lost" then
    if g.timer >= S.LOST_TIME then resetBall(g) end
    return events
  end

  movePaddle(g, dt, input)
  g.wide = math.max(0, g.wide - dt)
  g.slow = math.max(0, g.slow - dt)

  if g.phase == "serve" then
    local ball = g.balls[1]
    ball.x, ball.y = g.paddle.x + g.stuck, S.PADDLE_Y - R - 1
    if input.launch or g.timer >= S.AUTO_SERVE then
      -- parte un po' di lato, verso il centro del campo
      local a = (g.paddle.x < FW / 2 and 1 or -1) * math.rad(20)
      ball.dx, ball.dy = math.sin(a), -math.cos(a)
      g.phase, g.timer = "play", 0
      events[#events + 1] = { "serve" }
    end
    return events
  end

  -- Palle
  local dist = M.ballSpeed(g) * dt
  for k = #g.balls, 1, -1 do
    if not moveBall(g, g.balls[k], dist, events, random) then table.remove(g.balls, k) end
  end

  -- Capsule dei bonus
  local p = g.paddle
  for k = #g.powers, 1, -1 do
    local c = g.powers[k]
    c.y = c.y + S.POWER_FALL * dt
    if c.y + 5 >= S.PADDLE_Y and c.y - 5 <= S.PADDLE_Y + S.PADDLE_H
      and c.x + 9 >= p.x - p.w / 2 and c.x - 9 <= p.x + p.w / 2 then
      table.remove(g.powers, k)
      applyPower(g, c.kind, events)
    elseif c.y - 6 > FH then
      table.remove(g.powers, k)
    end
  end

  if M.left(g) == 0 then
    g.score = g.score + S.CLEAR_BONUS * g.lives
    g.phase, g.timer = "clear", 0
    events[#events + 1] = { "clear" }
  elseif #g.balls == 0 then
    g.lives = g.lives - 1
    g.powers, g.wide, g.slow, g.combo = {}, 0, 0, 0
    if g.lives <= 0 then
      g.phase, g.timer = "over", 0
      events[#events + 1] = { "over" }
    else
      g.phase, g.timer = "lost", 0
      events[#events + 1] = { "lost" }
    end
  end
  return events
end

-- ---------------------------------------------------------
-- Dove arriverà la palla all'altezza della racchetta, se non tocca
-- mattoni (rimbalzi sui muri compresi). Serve alla demo.
-- ---------------------------------------------------------
function M.landingX(ball)
  if ball.dy <= 0 then return nil end
  local t = (S.PADDLE_Y - R - ball.y) / ball.dy
  local x = ball.x + ball.dx * t
  local span = FW - 2 * R
  local u = (x - R) % (2 * span)
  if u > span then u = 2 * span - u end
  return u + R
end

-- La "mano" della demo: segue la palla più bassa che scende e mira
-- con un pezzo di racchetta un po' a caso (g.aim)
function M.demoInput(g)
  local target, lowest = nil, -1
  for _, b in ipairs(g.balls) do
    if b.dy > 0 and b.y > lowest then lowest, target = b.y, M.landingX(b) end
  end
  if not target then
    -- nessuna palla scende: c'è un bonus da prendere? altrimenti al centro
    target = (g.powers[1] and g.powers[1].x) or (g.balls[1] and g.balls[1].x) or FW / 2
  else
    target = target - g.aim * g.paddle.w / 2
    if g.slip then target = target + (g.aim < 0 and -1 or 1) * g.paddle.w * 0.9 end
  end
  return { target = target, speed = S.DEMO_PADDLE, launch = g.phase == "serve" and g.timer > 1.2 }
end

return M
