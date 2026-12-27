-- =========================================================
-- games/gambit/art/stage.lua – la metà di sopra: la corsa
--
-- L'esploratore corre sempre; il pericolo lo insegue da dietro (giaguaro
-- o masso) e si avvicina mentre pensi. Davanti al portone invece si ferma,
-- e da dietro arriva il buio della giungla, pieno di occhi.
-- Qui si legge la corsa (run.lua) e si decide solo come mostrarla.
-- Unità: l'esploratore è alto 100; k = pixel della tela per unità.
-- =========================================================

local Kit     = require("games.gambit.art.kit")
local Palette = require("games.gambit.art.palette")
local Scenery = require("games.gambit.art.scenery")
local Actors  = require("games.gambit.art.actors")
local Pieces  = require("games.gambit.art.pieces")
local S       = require("games.gambit.settings")
local g = love.graphics

local M = {}
M.__index = M

local RUN_SPEED, DASH_SPEED = 330, 640      -- unità al secondo
local STRIDE = 131                          -- strada fatta in un passo completo
local BEAST_STRIDE = 160                    -- lo stesso, per il giaguaro
local GAP = 62                              -- distanza tra esploratore e inseguitore al contatto
local HOUR_TIME = 1.6                       -- quanto dura il cambio di luce
local GATE_AHEAD = 166                      -- il portone è tanto davanti a lui
local GATE_FAR = 560

local LEAF = { Kit.hex "FFD36B", Kit.hex "F2A03D", Kit.hex "FFEFB0", Kit.hex "D9742B" }

local function rnd(a, b) return a + (b - a) * love.math.random() end
local function toward(a, b, k) return a + (b - a) * math.min(1, k) end

M.reset = Actors.reset       -- la giungla è in grigi: va bene per tutti i temi

function M.prepare()
  local left = Scenery.prepare()
  if left > 0 then return left end
  return Actors.prepare()
end

function M.new(area)
  Actors.resetScarf()
  return setmetatable({
    hour = Palette.hour(area or 1), hourTo = Palette.hour(area or 1), hourT = 1,
    scroll = 200, speed = 0, phase = 0, beast = 0, roll = 0, time = 0, shake = 0,
    bits = {}, words = {}, w = 480, h = 330, step = 0, flash = 0,
  }, M)
end

function M:setArea(area)
  self.from = Palette.blend(self.from or self.hour, self.hourTo, Kit.smooth(self.hourT))
  self.hourTo, self.hourT = Palette.hour(area), 0
end

function M:colors()
  if self.hourT >= 1 then return self.hourTo end
  return Palette.blend(self.from, self.hourTo, Kit.smooth(self.hourT))
end

-- ---------------------------------------------------------
-- Particelle: { x, y, vx, vy, t, life, kind, size, color, a, va }
-- ---------------------------------------------------------
function M:bit(b)
  if #self.bits > 170 then table.remove(self.bits, 1) end
  b.t, b.a, b.va = 0, b.a or rnd(0, 6.28), b.va or rnd(-7, 7)
  self.bits[#self.bits + 1] = b
end

function M:burst(x, y, n)
  for _ = 1, n do
    local a, v = rnd(0, 6.28), rnd(40, 330)
    self:bit({ x = x + rnd(-38, 38), y = y + rnd(-22, 22), vx = math.cos(a) * v + 60, vy = math.sin(a) * v - 60, life = rnd(0.6, 1.4),
      kind = "leaf", size = rnd(8, 17), color = LEAF[love.math.random(#LEAF)], g = 160 })
  end
end

function M:dust(x, n, power)
  for _ = 1, n do
    self:bit({ x = x + rnd(-6, 6), y = rnd(-5, 1), vx = -self.speed * 0.45 + rnd(-40, 40) * power, vy = rnd(-60, -10) * power, life = rnd(0.3, 0.65),
      kind = "dust", size = rnd(5, 11) * power })
  end
end

function M:say(text, sub) self.words = { { text = text, sub = sub, t = 0 } } end

-- Quanto è in alto durante il salto, e a che punto (0..1)
local function jump(r)
  if r.phase ~= "solve" or r.puzzle.kind ~= "flee" then return 0, 0 end
  local k = (r.t - (r.dashT - 0.24)) / 0.62
  if k <= 0 or k >= 1 then return 0, 0 end
  return math.sin(k * math.pi) * 128, k
end

function M:event(e, r)
  local kind = e[1]
  local hx = self:heroX(r)
  if kind == "puzzle" then
    self.gateOff = r.puzzle.kind == "mate" and GATE_FAR or nil
    self.gone, self.thrown = false, nil
  elseif kind == "area" then
    self:setArea(e[2])
    self:say(self.hourTo.name, "Area " .. e[2])
  elseif kind == "move" then
    self.thrown = e[4]
  elseif kind == "solved" then
    self.gain = { text = "+" .. e[2], swift = e[3], t = 0 }
  elseif kind == "pass" then
    if r.puzzle.kind == "take" then
      self.gone = true
      self:burst(hx - GAP - 6, -48, 70)
      self.flash = 1
    elseif r.puzzle.kind == "flee" then
      self.shake = 0.12
    end
  elseif kind == "crash" then
    self.shake = 0.5
    self:dust(hx, 14, 1.6)
  elseif kind == "rise" then
    self:dust(hx, 6, 1)
  end
end

function M:heroX(r)
  local mate = r.puzzle.kind == "mate"
  local target = self.w * (mate and 0.33 or 0.66)
  self.hx = self.hx or target
  return self.hx
end

function M:update(r, dt)
  self.time = self.time + dt
  self.fresh = true          -- la sciarpa si muove una volta per passo, non per fotogramma
  self.hourT = math.min(1, self.hourT + dt / HOUR_TIME)
  self.shake = math.max(0, self.shake - dt)
  self.flash = math.max(0, self.flash - dt * 3)
  local mate = r.puzzle.kind == "mate"

  -- a che velocità corre il mondo
  local want, quick = RUN_SPEED, 5
  if r.phase == "wait" or r.phase == "over" then want = 0
  elseif r.phase == "crash" then want = r.up and RUN_SPEED or 0 quick = r.up and 3 or 14
  elseif r.phase == "solve" then
    want = DASH_SPEED
    if mate and r.t < 0.3 then want = 0 end
    quick = 12
  elseif r.phase == "wrong" then want = RUN_SPEED * 0.8 end
  if mate and (r.phase == "think" or r.phase == "wrong" or r.phase == "wait") then
    want = math.min(RUN_SPEED * 1.3, self.gateOff * 3)
    if self.gateOff < 2 then want = 0 end
    quick = 20
  end
  self.speed = toward(self.speed, want, dt * quick)
  if self.speed < 1 then self.speed = 0 end
  local move = self.speed * dt
  self.scroll = self.scroll + move
  if self.gateOff then self.gateOff = self.gateOff - move end
  self.run = toward(self.run or 0, self.speed > 25 and 1 or 0, dt * 9)
  local before = self.phase
  self.phase = self.phase + move / STRIDE
  if math.floor(before * 2) ~= math.floor(self.phase * 2) and self.run > 0.5 then
    self.step = self.step + 1
    if jump(r) == 0 then self:dust(self.hx - 4, self.speed > 450 and 3 or 1, 0.7) end
  end
  -- le zampe vanno alla velocità della strada, così non scivolano
  local pace = math.max(self.speed, r.phase == "crash" and 430 or 0)
  self.beast = self.beast + (r.phase == "wait" and 0 or pace / BEAST_STRIDE) * dt
  self.roll = self.roll + (r.phase == "wait" and 0 or math.max(self.speed, r.phase == "crash" and 420 or 0) / Actors.ROCK_R * dt)

  local target = self.w * (mate and 0.33 or 0.66)
  if r.phase == "solve" and mate then target = self.w * 0.5 end
  self.hx = toward(self:heroX(r), target, dt * 2.6)

  if r.phase ~= "solve" then self.gateHx = self.hx end       -- da qui in poi il portone è fermo per terra

  if self.gain then
    self.gain.t = self.gain.t + dt
    if self.gain.t > 1.1 then self.gain = nil end
  end
  local w = self.words[1]
  if w then
    w.t = w.t + dt
    if w.t > 2.6 then self.words = {} end
  end

  for i = #self.bits, 1, -1 do
    local b = self.bits[i]
    b.t = b.t + dt
    b.vy = b.vy + (b.g or 0) * dt
    b.x, b.y, b.a = b.x + b.vx * dt, b.y + b.vy * dt, b.a + b.va * dt
    if b.t > b.life then table.remove(self.bits, i) end
  end
  -- foglie portate dal vento
  if love.math.random() < dt * 2.2 then
    self:bit({ x = self.w + 10, y = -rnd(40, 300), vx = -self.speed * 0.7 - rnd(30, 90), vy = rnd(10, 45), life = 4, kind = "drift", size = rnd(5, 10) })
  end
end

-- =========================================================
-- Disegno, nel rettangolo x, y, w, h della tela
-- =========================================================
local EYES = { { -30, -60, 1 }, { -74, -118, 0.8 }, { -112, -34, 1.1 }, { -52, -176, 0.7 }, { -150, -88, 0.9 }, { -128, -210, 0.7 }, { -20, -24, 0.7 } }

function M:darkness(hx, dist, swallow)
  -- il fronte del buio: dal bordo sinistro fino a lui
  local edge = (hx - 40) * (1 - dist) + 6
  edge = edge + swallow * (self.w + 260 - edge)
  local top = -(self.h + 60)
  Kit.color(0.015, 0.02, 0.05, 0.97)
  g.rectangle("fill", -400, top, 400 + math.max(-300, edge - 90), 700)
  for i = 0, 15 do
    local y = top + i * (self.h + 170) / 15
    local wob = math.sin(self.time * 1.7 + i * 2.1) * 13 + math.sin(self.time * 3.1 + i) * 6
    Kit.glow(edge - 95 + wob, y, 105, 62, { 0.015, 0.02, 0.05 }, 1)
    Kit.glow(edge - 118 + wob, y, 105, 66, { 0.015, 0.02, 0.05 }, 1)
  end
  for i, e in ipairs(EYES) do
    local x = math.min(edge, self.w + 30) - 62 + e[1] * (1 + swallow * 1.2)
    local blink = math.sin(self.time * 0.9 + i * 2.4) > -0.86
    if x > -20 and blink then
      local s = e[3]
      for side = -1, 1, 2 do
        Kit.color(1, 0.8, 0.28)
        g.ellipse("fill", x + side * 8 * s, e[2], 4.4 * s, 2.7 * s)
        Kit.color(0.08, 0.04, 0.02)
        g.ellipse("fill", x + side * 8 * s + 1, e[2], 1 * s, 2.4 * s)
      end
      Kit.glow(x, e[2], 24 * s, 14 * s, { 1, 0.6, 0.15 }, 0.35, true)
    end
  end
end

function M:draw(r, x, y, w, h)
  local k = Kit.clamp(math.min(w / 470, h / 330), 0.5, 2.2)
  self.w, self.h = w / k, h / k
  local hour = self:colors()
  local time = self.time
  local ground = h - 46 * k
  local hx = self:heroX(r)
  local kind = r.puzzle.kind
  local ox, oy = 0, 0
  if self.shake > 0 then
    local a = math.min(1, self.shake * 3) * 7
    ox, oy = math.sin(time * 71) * a, math.cos(time * 57) * a * 0.7
  end

  Kit.clip(x, y, w, h)
  g.push()
  g.translate(x, y)
  Scenery.back(hour, w, h, ground, k, self.scroll, time)

  g.push()
  g.translate(ox, ground + oy)
  g.scale(k)
  Actors.light(hour.ambient)

  -- il portone
  if self.gateOff then
    local gx = hx + GATE_AHEAD + self.gateOff
    if r.phase == "solve" and self.gateHx then gx = self.gateHx + GATE_AHEAD + self.gateOff end
    local open = 0
    if r.phase == "solve" then open = Kit.smooth(r.t / 0.42) end
    if r.phase == "crash" and r.up then open = Kit.smooth((r.t - S.CRASH_TIME) / 0.3) end
    if gx > -220 and gx < self.w + 220 then
      g.push()
      g.translate(gx, 3)
      Actors.gate(open, open, time)
      g.pop()
      g.push()
      g.translate(gx - 112, 9)
      Actors.brazier(time, 1)
      g.pop()
    end
  end

  -- gli inseguitori
  local jumpY, jumpK = jump(r)
  local after = r.phase == "crash" and r.t or 0
  local px = hx - GAP - r.dist * (self.w * 0.66 - GAP - 34)
  if r.phase == "solve" and r.dist < 0 then px = hx - GAP - r.dist * 520 end
  if after > 0 then px = hx - GAP + after * 430 end
  if r.phase == "over" then px = self.w + 500 end
  if kind == "take" and not self.gone and px < self.w + 120 then
    local near = Kit.smooth(1 - r.dist * 3.2)
    local leap = (r.phase == "solve" and Kit.smooth((r.t / r.dashT - 0.45) * 2)) or (after > 0 and math.max(0, 1 - after * 2.2)) or 0
    local wait = r.phase == "wait"
    Actors.shadow(px, 4, 62, 0.6)
    g.push()
    g.translate(px, 1 - leap * 34)
    g.rotate(-leap * 0.2)
    g.scale(-1, 1)
    Actors.jaguar({ run = wait and 0 or 1, phase = self.beast, crouch = wait and 0.9 or 0, leap = leap, roar = math.max(near, leap) }, time)
    g.pop()
  elseif kind == "flee" and px < self.w + 120 then
    Actors.shadow(px - 4, 5, 60, 0.75)
    g.push()
    g.translate(px - 8, 3 - math.abs(math.sin(self.roll * 2.5)) * 2.2)
    Actors.boulder(self.roll)
    g.pop()
    if self.speed > 60 and love.math.random() < 0.3 then self:dust(px - 20, 1, 1.4) end
  end

  -- l'esploratore; con la serie lunga lascia una scia
  local fall = 0
  if r.phase == "crash" or r.phase == "over" then
    fall = (r.phase == "over") and 1 or (r.up and 1 - Kit.smooth((r.t - S.CRASH_TIME) / 0.35) or Kit.smooth(r.t / 0.22))
  end
  Actors.shadow(hx, 4, 34 * (1 - jumpY / 300) * (1 + fall * 0.5), 0.6 * (1 - jumpY / 220))
  if r.streak >= 3 and self.run > 0.5 then
    local a = math.min(1, (r.streak - 2) / 3)
    Kit.glow(hx - 12, -52 - jumpY, 74, 62, { 1, 0.72, 0.25 }, 0.36 * a, true)
    for i = 1, 5 do
      local t = (time * 2.4 + i * 0.2) % 1
      Kit.set(LEAF[i % 4 + 1], (1 - t) * 0.8 * a)
      Kit.leaf(hx - 18 - t * 95, -26 - i * 13 - jumpY + math.sin(t * 9 + i) * 6, 11 * (1 - t * 0.5), 4.5, math.pi + 0.3 * math.sin(t * 8))
    end
  end
  g.push()
  g.translate(hx, 2 - jumpY)
  Actors.hero({ run = self.run or 0, phase = self.phase, air = jumpK > 0 and math.sin(jumpK * math.pi) or 0,
    spin = jumpK > 0 and Kit.smooth(jumpK) * 2 * math.pi or 0, fall = fall, wind = 40 + self.speed * 0.62 }, self.fresh and 1 / 60 or 0, time)
  self.fresh = false
  g.pop()

  -- il pezzo lanciato contro il giaguaro
  if r.phase == "solve" and kind == "take" and self.thrown and not self.gone then
    local u = Kit.clamp((r.t / r.dashT - 0.25) / 0.75, 0, 1)
    if u > 0 then
      local tx = hx + (px + 40 - hx) * u
      local ty = -70 - math.sin(u * math.pi) * 34 + u * 14
      Kit.glow(tx, ty, 44, 44, { 1, 0.8, 0.35 }, 0.9, true)
      g.push()
      g.translate(tx, ty)
      g.rotate(-u * 9)
      Pieces.draw(self.thrown, 0, 20, 46)
      g.pop()
    end
  end

  if kind == "mate" and self.gateOff then
    local swallow = 0
    if r.phase == "crash" then swallow = r.up and 1 - Kit.smooth((r.t - S.CRASH_TIME) / 0.45) or Kit.smooth(r.t / 0.55) end
    if r.phase == "over" then swallow = 1 end
    local back = r.phase == "solve" and r.t * 1.6 or 0       -- la luce lo ricaccia
    if self.gateOff < GATE_FAR - 60 and r.dist + back < 1.35 then self:darkness(hx, r.dist + back, swallow) end
  end

  for _, b in ipairs(self.bits) do
    local a = math.min(1, (1 - b.t / b.life) * 2)
    if b.kind == "dust" then
      Kit.glow(b.x, b.y, b.size * (1 + b.t * 2.5), b.size * (0.8 + b.t * 2), hour.ground[2], 0.55 * a)
    else
      Kit.set(b.color or hour.mid[2], a)
      Kit.leaf(b.x, b.y, b.size, b.size * 0.42 * math.abs(math.cos(b.a * 0.7)) + 1, b.a)
    end
  end
  if hour.flies > 0.02 then
    for i = 1, 16 do
      local fx = (i * 83.7 - self.scroll * (0.25 + 0.05 * (i % 4)) + math.sin(time * 0.7 + i) * 24) % (self.w + 40) - 20
      local fy = -24 - (i * 47) % 170 + math.sin(time * 1.1 + i * 1.9) * 15
      local a = hour.flies * math.max(0, math.sin(time * 1.6 + i * 2.3))
      Kit.glow(fx, fy, 13, 13, { 1, 0.92, 0.45 }, 0.6 * a, true)
      Kit.color(1, 1, 0.75, a)
      g.circle("fill", fx, fy, 1.5)
    end
  end
  g.pop()

  -- linee di velocità
  if self.speed > 430 then
    local a = (self.speed - 430) / 210
    for i = 1, 11 do
      local ly = (i * 61.7) % ground
      local lx = (i * 193 - self.scroll * 3.1 * k) % (w + 260) - 200
      Kit.color(1, 1, 0.92, 0.26 * a)
      g.setLineWidth((0.8 + i % 3 * 0.7) * k)
      g.line(lx, ly, lx + (70 + i % 4 * 38) * k, ly)
    end
  end
  Scenery.front(hour, w, h, ground, k, self.scroll, time)
  if self.flash > 0 then
    Kit.color(1, 0.9, 0.6, self.flash * 0.28)
    g.rectangle("fill", 0, 0, w, h)
  end
  g.pop()
  Kit.clip()
  self.k, self.ground = k, y + ground
end

return M
