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
--   - coordinate del CAMPO: (0, 0) è l'angolo del display bianco,
--     non della finestra. In draw() spostiamo tutto con translate().
--   - "juice": scia, lampo sulla racchetta, onde ai rimbalzi.
--     Sono solo effetti grafici: non toccano la fisica.
--
-- In verticale (telefono dritto) il campo è GIRATO: la fisica è
-- sempre la stessa, "da sinistra a destra" (x lungo il campo, y di
-- traverso), ma si disegna ruotata di 90 gradi: P1 in basso, il
-- computer o P2 in alto. Così con il telefono sul tavolo i due
-- giocatori stanno uno di fronte all'altro. Le scritte invece si
-- disegnano dritte (non ruotate), tranne quelle di P2 che guardano
-- verso di lui.
-- =========================================================

local Registry     = require("games.pong.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local S            = require("games.pong.settings")
local Screen       = require("core.screen")
local Platform     = require("core.platform")

local M = {}

-- Questa schermata ha anche il disegno verticale
M.portrait = true

-- Dimensioni del campo nelle coordinate della FISICA:
-- W = lunghezza (da P1 all'avversario), H = larghezza.
-- In orizzontale sono il display di sempre (880x360); in verticale
-- il display alto e stretto, girato. Vedi syncCourt().
local W, H = L.FIELD_W, L.FIELD_H
-- Dove inizia il campo sulla tela (angolo in alto a sinistra)
local OX, OY = L.FIELD_X, L.FIELD_Y
-- In verticale il campo lascia un po' di bordo dentro il display
local PAD = 10

local mode
local left, right    -- le due racchette
local ball
local score1, score2
local serveTimer     -- secondi che mancano al servizio
local serveDir       -- 1 = la palla parte verso destra, -1 verso sinistra
local paused

-- Effetti grafici
local trail = {}     -- ultime posizioni della palla
local ripples = {}   -- onde quadrate che si allargano
local scoreFlash = { 0, 0 }  -- timer del lampo sul punteggio
local rally = 0      -- colpi consecutivi nello scambio

-- ---------------------------------------------------------
-- Crea una racchetta alla coordinata x data, centrata in verticale.
-- ---------------------------------------------------------
-- La racchetta è lunga il 20% della larghezza del campo: 72 px nel
-- campo orizzontale (alto 360), un po' di più in quello verticale.
local function paddleLen() return math.floor(S.PADDLE_H * H / 360) end

local function newPaddle(x)
  local len = paddleLen()
  return {
    x = x,
    y = (H - len) / 2,
    w = S.PADDLE_W,
    h = len,
    flash = 0,       -- > 0 subito dopo un colpo
    aim = 0,         -- errore di mira del computer (solo demo)
  }
end

-- ---------------------------------------------------------
-- Rimette la palla al centro, ferma, in attesa del servizio.
-- ---------------------------------------------------------
local function resetBall()
  ball = {
    x = (W - S.BALL_SIZE) / 2,
    y = (H - S.BALL_SIZE) / 2,
    w = S.BALL_SIZE,
    h = S.BALL_SIZE,
    vx = 0,
    vy = 0,
    speed = S.BALL_START_SPEED,
  }
  serveTimer = S.SERVE_DELAY
  trail = {}
  rally = 0
end

-- ---------------------------------------------------------
-- Aggiunge un'onda quadrata nel punto (x, y).
-- ---------------------------------------------------------
local function addRipple(x, y, color)
  ripples[#ripples + 1] = { x = x, y = y, t = 0, color = color }
end

-- ---------------------------------------------------------
-- Lancia la palla con un angolo casuale (al massimo 30 gradi).
-- love.math.random è già inizializzato a caso da LÖVE.
-- ---------------------------------------------------------
local function serve()
  local angle = (love.math.random() * 2 - 1) * math.rad(30)
  ball.vx = serveDir * ball.speed * math.cos(angle)
  ball.vy = ball.speed * math.sin(angle)
  Sfx.play("serve")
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
  -- Resta dentro il campo
  p.y = math.max(0, math.min(H - p.h, p.y))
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

-- In verticale le racchette vanno a destra e sinistra: A/D e le
-- frecce laterali (in 2P: A/D per P1 in basso, frecce per P2).
local function playerKeys(who)
  if Screen.portrait then
    if who == "p1" then return keyDir("a", "d") end
    if who == "p2" then return keyDir("left", "right") end
    return math.max(-1, math.min(1, keyDir("a", "d") + keyDir("left", "right")))
  end
  if who == "p1" then return keyDir("w", "s") end
  if who == "p2" then return keyDir("up", "down") end
  return math.max(-1, math.min(1, keyDir("w", "s") + keyDir("up", "down")))
end

-- ---------------------------------------------------------
-- Da coordinate della tela a quelle della fisica, e ritorno.
-- In verticale: P1 (x = 0) sta in basso, l'avversario in alto;
-- y (la larghezza) va da sinistra a destra come lo schermo.
-- ---------------------------------------------------------
local function toCourt(cx, cy)
  cx, cy = cx - OX, cy - OY
  if Screen.portrait then return W - cy, cx end
  return cx, cy
end

-- Punto della fisica -> punto da disegnare (origine già in OX, OY)
local function toShown(x, y)
  if Screen.portrait then return y, W - x end
  return x, y
end

-- Rettangolo della fisica disegnato al posto giusto
local function rect(how, x, y, w, h, r)
  if Screen.portrait then
    love.graphics.rectangle(how, y, W - x - w, h, w, r)
  else
    love.graphics.rectangle(how, x, y, w, h, r)
  end
end

-- ---------------------------------------------------------
-- Touch / mouse: la racchetta va verso il dito (o il puntatore
-- premuto), non più veloce di S.TOUCH_SPEED: chi usa le dita non
-- deve battere il computer solo perché "teletrasporta" la racchetta.
--   side = "left" o "right": in 2P ogni giocatore usa la sua metà
--   dello schermo (in verticale: sotto P1, sopra P2); contro il
--   computer va bene qualsiasi punto.
-- Restituisce la y (del campo) a cui puntare, o nil se nessun dito.
-- ---------------------------------------------------------
local function touchTarget(side)
  local fingers = Screen.touches()
  if #fingers == 0 and Screen.down() then
    local mx, my = Screen.mouse()
    fingers = { { x = mx, y = my } }
  end
  for _, f in ipairs(fingers) do
    -- niente racchetta se tocchi la barra in alto (la pillola PAUSE)
    if f.y > OY - 12 then
      local fx, fy = toCourt(f.x, f.y)
      if mode ~= "2p" or (side == "left") == (fx < W / 2) then return fy end
    end
  end
  return nil
end

local function movePaddleTo(p, targetY, dt)
  local center = p.y + p.h / 2
  local step = S.TOUCH_SPEED * dt
  local d = math.max(-step, math.min(step, targetY - center))
  p.y = math.max(0, math.min(H - p.h, p.y + d))
end

-- ---------------------------------------------------------
-- "AI" del computer: segue la palla quando viene verso di lei,
-- altrimenti torna piano verso il centro.
-- side = 1 per la racchetta destra, -1 per la sinistra.
-- ---------------------------------------------------------
local function cpuDir(p, side)
  local targetY
  if ball.vx * side > 0 then
    targetY = ball.y + ball.h / 2 + p.aim   -- la palla arriva: inseguila
  else
    targetY = H / 2                         -- la palla si allontana: torna al centro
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

  -- In demo i due computer sbagliano un po' la mira, altrimenti
  -- non segnerebbe mai nessuno. Ogni colpo scegliamo un nuovo errore.
  if mode == "demo" then
    left.aim = (love.math.random() * 2 - 1) * left.h * 0.9
    right.aim = (love.math.random() * 2 - 1) * right.h * 0.9
  end

  p.flash = S.FLASH_TIME
  rally = rally + 1
  addRipple(ball.x + ball.w / 2, ball.y + ball.h / 2, Ui.C.accent)

  -- Più veloce va la palla, più acuta la nota: si "sente" la tensione
  local t = (ball.speed - S.BALL_START_SPEED) / (S.BALL_MAX_SPEED - S.BALL_START_SPEED)
  Sfx.play("paddle", 1 + t * 0.8)
end

-- ---------------------------------------------------------
-- Assegna un punto e controlla se qualcuno ha vinto.
-- scorer = 1 o 2
-- ---------------------------------------------------------
local function pointTo(scorer)
  if scorer == 1 then score1 = score1 + 1 else score2 = score2 + 1 end
  print(string.format("Punto al giocatore %d (%d - %d)", scorer, score1, score2))
  scoreFlash[scorer] = 0.6

  if score1 >= S.WIN_SCORE or score2 >= S.WIN_SCORE then
    StateManager.switch(Registry.gameover, {
      winner = scorer, mode = mode, score1 = score1, score2 = score2,
    })
    return
  end

  Sfx.play("score")
  -- Il servizio va verso chi ha appena subito il punto
  serveDir = (scorer == 1) and 1 or -1
  resetBall()
end

-- ---------------------------------------------------------
-- Aggiorna gli effetti (scia, onde, lampi).
-- ---------------------------------------------------------
local function updateEffects(dt)
  left.flash = math.max(0, left.flash - dt)
  right.flash = math.max(0, right.flash - dt)
  scoreFlash[1] = math.max(0, scoreFlash[1] - dt)
  scoreFlash[2] = math.max(0, scoreFlash[2] - dt)

  -- Le onde invecchiano; quelle finite si tolgono (dal fondo, così
  -- table.remove non salta elementi)
  for i = #ripples, 1, -1 do
    ripples[i].t = ripples[i].t + dt
    if ripples[i].t > S.RIPPLE_TIME then table.remove(ripples, i) end
  end

  -- Scia: aggiungo la posizione attuale, tengo solo le ultime N
  if ball.vx ~= 0 then
    table.insert(trail, 1, { x = ball.x, y = ball.y })
    if #trail > S.TRAIL_LENGTH then trail[#trail] = nil end
  end
end

-- ---------------------------------------------------------
-- Misure del campo per la forma attuale della tela. Se il telefono
-- gira a metà partita il campo cambia: racchette e palla restano
-- "allo stesso punto" in proporzione, e la partita continua.
-- ---------------------------------------------------------
local function syncCourt()
  local nW, nH
  if Screen.portrait then
    local fx, fy, fw, fh = Screen.field()
    OX, OY = fx + PAD, fy + PAD
    nW, nH = fh - 2 * PAD, fw - 2 * PAD
  else
    OX, OY = L.FIELD_X, L.FIELD_Y
    nW, nH = L.FIELD_W, L.FIELD_H
  end
  if nW == W and nH == H then return end
  local kx, ky = nW / W, nH / H
  W, H = nW, nH
  if not left then return end
  local len = paddleLen()
  for _, p in ipairs({ left, right }) do
    p.y = math.max(0, math.min(H - len, (p.y + p.h / 2) * ky - len / 2))
    p.h = len
  end
  right.x = W - S.PADDLE_MARGIN - S.PADDLE_W
  ball.x = (ball.x + ball.w / 2) * kx - ball.w / 2
  ball.y = math.max(0, math.min(H - ball.h, (ball.y + ball.h / 2) * ky - ball.h / 2))
  trail, ripples = {}, {}
end

-- =========================================================
-- Callback dello stato
-- =========================================================

function M.enter(previousState, params)
  mode = params.mode or "cpu"
  print("Entered state: play (" .. mode .. ")")

  left = nil
  syncCourt()
  left = newPaddle(S.PADDLE_MARGIN)
  right = newPaddle(W - S.PADDLE_MARGIN - S.PADDLE_W)
  score1, score2 = 0, 0
  serveDir = (love.math.random() < 0.5) and -1 or 1
  paused = false
  ripples = {}
  scoreFlash = { 0, 0 }
  resetBall()
end

function M.update(dt)
  syncCourt()
  if paused then return end

  updateEffects(dt)

  -- 1) Racchette ---------------------------------------
  if mode == "demo" then
    movePaddle(left, cpuDir(left, -1), S.CPU_SPEED, dt)
  elseif touchTarget("left") then
    movePaddleTo(left, touchTarget("left"), dt)
  elseif mode == "cpu" then
    -- Contro il computer puoi usare sia W/S sia le frecce
    movePaddle(left, playerKeys("any"), S.PADDLE_SPEED, dt)
  else
    movePaddle(left, playerKeys("p1"), S.PADDLE_SPEED, dt)
  end

  if mode == "2p" then
    local ty = touchTarget("right")
    if ty then
      movePaddleTo(right, ty, dt)
    else
      movePaddle(right, playerKeys("p2"), S.PADDLE_SPEED, dt)
    end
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
    addRipple(ball.x + ball.w / 2, 0, Ui.C.mid)
    Sfx.play("wall")
  elseif ball.y + ball.h > H then
    ball.y = H - ball.h
    ball.vy = -math.abs(ball.vy)
    addRipple(ball.x + ball.w / 2, H, Ui.C.mid)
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
  elseif ball.x > W then
    pointTo(1)
  end
end

-- ---------------------------------------------------------
-- Punteggio a matrice di punti.
-- Orizzontale: "03" a sinistra e "02" a destra della linea.
-- Verticale: a destra, sopra la linea l'avversario, sotto P1; in 2P
-- il numero di P2 sta a sinistra e capovolto, così lo legge lui.
-- (SW, SH: larghezza e altezza del campo come si vede)
-- ---------------------------------------------------------
local function drawScores(SW, SH)
  local pitch = 7
  local function scoreColor(i)
    -- Lampeggia arancione appena segnato
    if scoreFlash[i] > 0 and (scoreFlash[i] * 10) % 2 > 1 then return Ui.C.accent end
    return Ui.C.ink
  end
  local s1, s2 = string.format("%02d", score1), string.format("%02d", score2)
  if not Screen.portrait then
    Dot.draw(s1, W / 2 - 40 - Dot.width(s1, pitch), 24, pitch, scoreColor(1), Ui.C.ghost)
    Dot.draw(s2, W / 2 + 40, 24, pitch, scoreColor(2), Ui.C.ghost)
    return
  end
  local dw, dh = Dot.width(s1, pitch), Dot.height(pitch)
  Dot.draw(s1, SW - 16 - dw, SH / 2 + 16, pitch, scoreColor(1), Ui.C.ghost)
  if mode == "2p" then
    love.graphics.push()
    love.graphics.translate(16 + dw / 2, SH / 2 - 16 - dh / 2)
    love.graphics.rotate(math.pi)
    Dot.draw(s2, -dw / 2, -dh / 2, pitch, scoreColor(2), Ui.C.ghost)
    love.graphics.pop()
  else
    Dot.draw(s2, SW - 16 - dw, SH / 2 - 16 - dh, pitch, scoreColor(2), Ui.C.ghost)
  end
end

-- Scritta piccola capovolta (per P2, che sta dall'altra parte)
local function textUpsideDown(str, cx, cy, color)
  love.graphics.push()
  love.graphics.translate(cx, cy)
  love.graphics.rotate(math.pi)
  Ui.text(str, -150, -6, color, Fonts.tiny, "center", 300)
  love.graphics.pop()
end

-- ---------------------------------------------------------
-- In verticale: il bordo del campo, le due metà in 2P e chi sta
-- da che parte (CPU / YOU, P1 / P2).
-- ---------------------------------------------------------
local function drawSides(SW, SH)
  if mode == "2p" then
    love.graphics.setColor(Ui.alpha(Ui.C.ink, 0.035))
    love.graphics.rectangle("fill", 0, 0, SW, SH / 2)
    love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.05))
    love.graphics.rectangle("fill", 0, SH / 2, SW, SH / 2)
    -- prima del servizio: dove trascinare (solo col dito)
    local hint = Platform.touch and serveTimer > 0 and " · DRAG IN THIS HALF" or ""
    textUpsideDown("P2" .. hint, SW / 2, SH * 0.25, Ui.C.mid)
    Ui.text("P1" .. hint, 0, SH * 0.75 - 6, Ui.C.mid, Fonts.tiny, "center", SW)
  else
    Ui.text("CPU", 10, 8, Ui.C.mid, Fonts.tiny)
    Ui.text(mode == "demo" and "CPU" or "YOU", 10, SH - 20, Ui.C.mid, Fonts.tiny)
  end
  love.graphics.setColor(Ui.C.ink)
  love.graphics.setLineWidth(2)
  love.graphics.rectangle("line", -1, -1, SW + 2, SH + 2, 4)
  love.graphics.setLineWidth(1)
end

-- ---------------------------------------------------------
-- Disegno del campo (origine già spostata in OX, OY).
-- Le forme passano da rect() / toShown(): in verticale si girano.
-- ---------------------------------------------------------
local function drawField()
  local SW, SH = W, H
  if Screen.portrait then SW, SH = H, W end
  if Screen.portrait then drawSides(SW, SH) end

  -- Linea centrale a punti
  love.graphics.setColor(Ui.C.line)
  for y = 8, H - 8, 16 do
    rect("fill", W / 2 - 2, y, 4, 4)
  end

  drawScores(SW, SH)

  -- Onde: un quadrato che si allarga e sparisce
  for _, r in ipairs(ripples) do
    local k = r.t / S.RIPPLE_TIME
    local size = 8 + k * 40
    local rx, ry = toShown(r.x, r.y)
    love.graphics.setColor(Ui.alpha(r.color, (1 - k) * 0.8))
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", rx - size / 2, ry - size / 2, size, size, 2)
  end
  love.graphics.setLineWidth(1)

  -- Scia: quadratini grigi che si rimpiccioliscono
  for i, p in ipairs(trail) do
    local k = 1 - i / (#trail + 1)
    local size = ball.w * k * 0.8
    love.graphics.setColor(Ui.alpha(Ui.C.mid, k * 0.5))
    rect("fill", p.x + (ball.w - size) / 2, p.y + (ball.h - size) / 2, size, size, 1)
  end

  -- Racchette: nere, arancioni per un attimo dopo il colpo
  for _, p in ipairs({ left, right }) do
    love.graphics.setColor(p.flash > 0 and Ui.C.accent or Ui.C.ink)
    rect("fill", p.x, p.y, p.w, p.h, 2)
  end

  -- Palla arancione
  love.graphics.setColor(Ui.C.accent)
  rect("fill", ball.x, ball.y, ball.w, ball.h, 2)

  -- Servizio: barra che si riempie sotto la palla
  if serveTimer > 0 and not paused then
    local k = 1 - serveTimer / S.SERVE_DELAY
    local bw = 60
    local bx, by = SW / 2 - bw / 2, SH / 2 + 22
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("fill", bx, by, bw, 3)
    love.graphics.setColor(Ui.C.ink)
    love.graphics.rectangle("fill", bx, by, bw * k, 3)
    Ui.text("SERVE", bx, by + 8, Ui.C.mid, Fonts.tiny, "center", bw)
  end

end

function M.draw()
  syncCourt()
  local modeChips = {
    { "CPU", mode == "cpu" }, { "2P", mode == "2p" }, { "DEMO", mode == "demo" },
  }
  -- La quarta pillola mette in pausa (si tocca col dito)
  if mode ~= "demo" then modeChips[4] = { "PAUSE", paused } end
  Ui.header("PONG", modeChips,
    string.format("FIRST TO %02d  ·  RALLY %02d", S.WIN_SCORE, rally), not paused)

  Ui.panel()
  if not Screen.portrait then Ui.court() end  -- bordi del campo, se il display è più grande
  love.graphics.push()
  love.graphics.translate(OX, OY)
  drawField()
  love.graphics.pop()
  -- Pausa comune (core/pause.lua)
  if paused then Pause.draw(string.format("PONG · %02d - %02d", score1, score2)) end

  -- Manopole: seguono le racchette e la velocità della palla
  local speedK = (ball.speed - S.BALL_START_SPEED) / (S.BALL_MAX_SPEED - S.BALL_START_SPEED)
  local knobs = {
    { 1 - left.y / (H - left.h),  "ink",   "P1",  string.format("%03d", math.floor(H - left.y - left.h)) },
    { 1 - right.y / (H - right.h), "mid",  mode == "2p" and "P2" or "CPU",
      string.format("%03d", math.floor(H - right.y - right.h)) },
    { speedK, "white", "SPD", string.format("%03d", math.floor(ball.speed)) },
    Ui.volumeKnob(),
  }

  local tall = Screen.portrait
  local keys
  if mode == "2p" then
    keys = { { tall and "A/D" or "W/S", "P1" }, { tall and "←/→" or "↑/↓", "P2" },
      { "P", "PAUSE" }, { "ESC", "MENU" } }
  elseif mode == "cpu" then
    keys = { { tall and "A/D ←/→" or "W/S ↑/↓", "MOVE" }, { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
  else
    keys = { { "-/+", "VOL" }, { "ESC", "MENU" } }
  end
  local taps = {}
  if mode == "2p" then
    if tall then
      taps = { { "DRAG", "YOUR HALF" }, { "PHONE", "FLAT ON TABLE" } }
    else
      taps = { { "DRAG LEFT", "P1" }, { "DRAG RIGHT", "P2" } }
    end
  elseif mode == "cpu" then
    taps = { { tall and "DRAG ← →" or "DRAG", "MOVE" } }
  end
  Ui.footer(knobs, keys, taps)
end

-- ---------------------------------------------------------
-- Pausa comune (core/pause.lua): RESUME / RESTART / MENU.
-- Si sceglie solo toccando un pulsante: un tocco altrove (per
-- esempio lo swipe dal bordo che fa "indietro") non riprende.
-- RESTART rientra nella partita con le stesse scelte del menu.
-- ---------------------------------------------------------
local function pauseAction(a)
  if a == "resume" then
    M.keypressed("p")
  elseif a == "restart" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    -- Telefono: "indietro" durante la partita prima mette in pausa
    if Platform.touch and mode ~= "demo" and not paused then M.keypressed("p") return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  elseif key == "p" and mode ~= "demo" then
    paused = not paused
    if paused then Pause.open() end
    Sfx.play("select", paused and 0.75 or 1)
  elseif paused then
    pauseAction(Pause.keypressed(key))
  end
end

-- Tocco: la pillola PAUSE in alto, oppure (in pausa) ovunque per riprendere.
-- Il resto del tocco lo legge update() con touchTarget().
function M.mousepressed(x, y, button)
  -- pillola MENU (solo in pausa): come il secondo "indietro"
  if button == 1 and Ui.chipTextAt(x, y) == "MENU" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if button ~= 1 or mode == "demo" then return end
  if Ui.chipAt(x, y) == 4 then M.keypressed("p") return end
  -- in pausa contano solo i pulsanti RESUME / RESTART / MENU
  if paused then pauseAction(Pause.mousepressed(x, y)) end
end

return M
