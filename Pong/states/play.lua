-- =========================================================
-- Stato: PLAY
-- Scopo: la partita vera e propria.
-- Riceve in params.mode:
--   "cpu"  -> giocatore (sinistra) contro computer (destra)
--   "2p"   -> due giocatori sulla stessa tastiera
--   "demo" -> computer contro computer (per test e curiosità)
--
-- Concetti chiave:
--   - collisione AABB (rettangolo contro rettangolo)
--   - angolo di rimbalzo che dipende da DOVE la palla tocca la racchetta
--   - una piccola "AI" che insegue la palla
-- =========================================================

local Registry     = require("registry")
local StateManager = require("state_manager")
local S            = require("settings")
local Fonts        = require("fonts")
local Sfx          = require("sfx")

local M = {}

local mode
local left, right    -- le due racchette
local ball
local score1, score2
local serveTimer     -- secondi che mancano al servizio
local serveDir       -- 1 = la palla parte verso destra, -1 verso sinistra
local paused

-- ---------------------------------------------------------
-- Crea una racchetta alla coordinata x data, centrata in verticale.
-- ---------------------------------------------------------
local function newPaddle(x)
  return {
    x = x,
    y = (S.HEIGHT - S.PADDLE_H) / 2,
    w = S.PADDLE_W,
    h = S.PADDLE_H,
  }
end

-- ---------------------------------------------------------
-- Rimette la palla al centro, ferma, in attesa del servizio.
-- ---------------------------------------------------------
local function resetBall()
  ball = {
    x = (S.WIDTH - S.BALL_SIZE) / 2,
    y = (S.HEIGHT - S.BALL_SIZE) / 2,
    w = S.BALL_SIZE,
    h = S.BALL_SIZE,
    vx = 0,
    vy = 0,
    speed = S.BALL_START_SPEED,
  }
  serveTimer = S.SERVE_DELAY
end

-- ---------------------------------------------------------
-- Lancia la palla con un angolo casuale (al massimo 30 gradi).
-- love.math.random è già inizializzato a caso da LÖVE.
-- ---------------------------------------------------------
local function serve()
  local angle = (love.math.random() * 2 - 1) * math.rad(30)
  ball.vx = serveDir * ball.speed * math.cos(angle)
  ball.vy = ball.speed * math.sin(angle)
end

-- ---------------------------------------------------------
-- Collisione AABB: due rettangoli si toccano se si sovrappongono
-- sia sull'asse X sia sull'asse Y.
-- ---------------------------------------------------------
local function overlaps(a, b)
  return a.x < b.x + b.w and b.x < a.x + a.w
     and a.y < b.y + b.h and b.y < a.y + a.h
end

-- ---------------------------------------------------------
-- Muove una racchetta: dir = -1 su, 1 giù, 0 ferma.
-- ---------------------------------------------------------
local function movePaddle(p, dir, speed, dt)
  p.y = p.y + dir * speed * dt
  -- Resta dentro lo schermo
  p.y = math.max(0, math.min(S.HEIGHT - p.h, p.y))
end

-- ---------------------------------------------------------
-- Input da tastiera: -1, 0 oppure 1.
-- ---------------------------------------------------------
local function keyDir(upKey, downKey)
  local dir = 0
  if love.keyboard.isDown(upKey) then dir = dir - 1 end
  if love.keyboard.isDown(downKey) then dir = dir + 1 end
  return dir
end

-- ---------------------------------------------------------
-- "AI" del computer: segue la palla quando viene verso di lei,
-- altrimenti torna piano verso il centro.
-- side = 1 per la racchetta destra, -1 per la sinistra.
-- ---------------------------------------------------------
local function cpuDir(p, side)
  local targetY
  if ball.vx * side > 0 then
    targetY = ball.y + ball.h / 2           -- la palla arriva: inseguila
  else
    targetY = S.HEIGHT / 2                  -- la palla si allontana: torna al centro
  end

  local center = p.y + p.h / 2
  if targetY < center - S.CPU_DEADZONE then return -1 end
  if targetY > center + S.CPU_DEADZONE then return 1 end
  return 0
end

-- ---------------------------------------------------------
-- Rimbalzo sulla racchetta.
-- offset va da -1 (bordo alto) a +1 (bordo basso): più colpisci
-- vicino al bordo, più la palla esce angolata. Questo dà controllo
-- al giocatore ed è il "segreto" che rende Pong divertente.
-- ---------------------------------------------------------
local function bounceOff(p, dir)
  local ballCenter = ball.y + ball.h / 2
  local paddleCenter = p.y + p.h / 2
  local offset = (ballCenter - paddleCenter) / (p.h / 2)
  offset = math.max(-1, math.min(1, offset))

  local angle = offset * S.MAX_BOUNCE_ANGLE
  ball.speed = math.min(ball.speed * S.BALL_SPEEDUP, S.BALL_MAX_SPEED)
  ball.vx = dir * ball.speed * math.cos(angle)
  ball.vy = ball.speed * math.sin(angle)

  -- Sposta la palla fuori dalla racchetta, così non la tocca due volte
  if dir > 0 then
    ball.x = p.x + p.w
  else
    ball.x = p.x - ball.w
  end

  Sfx.play("paddle")
end

-- ---------------------------------------------------------
-- Assegna un punto e controlla se qualcuno ha vinto.
-- scorer = 1 o 2
-- ---------------------------------------------------------
local function pointTo(scorer)
  if scorer == 1 then score1 = score1 + 1 else score2 = score2 + 1 end
  print(string.format("Punto al giocatore %d (%d - %d)", scorer, score1, score2))
  Sfx.play("score")

  if score1 >= S.WIN_SCORE or score2 >= S.WIN_SCORE then
    StateManager.switch(Registry.gameover, {
      winner = scorer, mode = mode, score1 = score1, score2 = score2,
    })
    return
  end

  -- Il servizio va verso chi ha appena subito il punto
  serveDir = (scorer == 1) and 1 or -1
  resetBall()
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "cpu"
  print("Entered state: play (" .. mode .. ")")

  left = newPaddle(S.PADDLE_MARGIN)
  right = newPaddle(S.WIDTH - S.PADDLE_MARGIN - S.PADDLE_W)
  score1, score2 = 0, 0
  serveDir = (love.math.random() < 0.5) and -1 or 1
  paused = false
  resetBall()
end

function M.update(dt)
  if paused then return end

  -- 1) Racchette ---------------------------------------
  if mode == "demo" then
    movePaddle(left, cpuDir(left, -1), S.CPU_SPEED, dt)
  elseif mode == "cpu" then
    -- Contro il computer puoi usare sia W/S sia le frecce
    local dir = keyDir("w", "s") + keyDir("up", "down")
    dir = math.max(-1, math.min(1, dir))
    movePaddle(left, dir, S.PADDLE_SPEED, dt)
  else
    movePaddle(left, keyDir("w", "s"), S.PADDLE_SPEED, dt)
  end

  if mode == "2p" then
    movePaddle(right, keyDir("up", "down"), S.PADDLE_SPEED, dt)
  else
    movePaddle(right, cpuDir(right, 1), S.CPU_SPEED, dt)
  end

  -- 2) Attesa del servizio -----------------------------
  if serveTimer > 0 then
    serveTimer = serveTimer - dt
    if serveTimer <= 0 then serve() end
    return
  end

  -- 3) Movimento della palla ---------------------------
  ball.x = ball.x + ball.vx * dt
  ball.y = ball.y + ball.vy * dt

  -- 4) Rimbalzo su muro alto e basso -------------------
  if ball.y < 0 then
    ball.y = 0
    ball.vy = math.abs(ball.vy)
    Sfx.play("wall")
  elseif ball.y + ball.h > S.HEIGHT then
    ball.y = S.HEIGHT - ball.h
    ball.vy = -math.abs(ball.vy)
    Sfx.play("wall")
  end

  -- 5) Racchette (solo se la palla va verso di loro) ---
  if ball.vx < 0 and overlaps(ball, left) then
    bounceOff(left, 1)
  elseif ball.vx > 0 and overlaps(ball, right) then
    bounceOff(right, -1)
  end

  -- 6) Punto: la palla è uscita a sinistra o a destra --
  if ball.x + ball.w < 0 then
    pointTo(2)
  elseif ball.x > S.WIDTH then
    pointTo(1)
  end
end

function M.draw()
  love.graphics.setColor(1, 1, 1)

  -- Linea tratteggiata centrale
  for y = 0, S.HEIGHT, 30 do
    love.graphics.rectangle("fill", S.WIDTH / 2 - 2, y + 5, 4, 15)
  end

  -- Punteggio
  love.graphics.setFont(Fonts.large)
  love.graphics.printf(tostring(score1), 0, 30, S.WIDTH / 2 - 40, "right")
  love.graphics.printf(tostring(score2), S.WIDTH / 2 + 40, 30, S.WIDTH / 2, "left")

  -- Racchette e palla
  love.graphics.rectangle("fill", left.x, left.y, left.w, left.h)
  love.graphics.rectangle("fill", right.x, right.y, right.w, right.h)
  love.graphics.rectangle("fill", ball.x, ball.y, ball.w, ball.h)

  -- Suggerimenti in basso
  love.graphics.setFont(Fonts.small)
  love.graphics.setColor(1, 1, 1, 0.5)
  local hint
  if mode == "2p" then
    hint = "Sinistra: W/S    Destra: frecce    P: pausa    Esc: menu"
  elseif mode == "cpu" then
    hint = "W/S o frecce per muoverti    P: pausa    Esc: menu"
  else
    hint = "DEMO    Esc: menu"
  end
  love.graphics.printf(hint, 0, S.HEIGHT - 30, S.WIDTH, "center")
  love.graphics.setColor(1, 1, 1)

  if paused then
    love.graphics.setFont(Fonts.medium)
    love.graphics.printf("PAUSA", 0, S.HEIGHT / 2 - 60, S.WIDTH, "center")
  end
end

function M.keypressed(key)
  if key == "escape" then
    StateManager.switch(Registry.menu)
  elseif key == "p" and mode ~= "demo" then
    paused = not paused
  end
end

return M
