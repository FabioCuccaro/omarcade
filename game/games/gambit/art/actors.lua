-- =========================================================
-- games/gambit/art/actors.lua – chi si muove: l'esploratore, il
-- giaguaro, il masso e il portone
--
-- Niente fotogrammi disegnati a mano: braccia e gambe sono "ossa" e ogni
-- posa è calcolata. Per le gambe si decide dove va il PIEDE (a terra
-- scorre indietro, in aria torna avanti) e knee() trova il ginocchio:
-- è la cinematica inversa a due ossa.
-- L'origine è tra i piedi, y verso l'alto è negativa, l'esploratore è
-- alto 100.
-- =========================================================

local Kit = require("games.gambit.art.kit")
local Style = require("games.gambit.art.style")
local g = love.graphics

local M = {}

local TAU = 2 * math.pi
local hex, mix, clamp = Kit.hex, Kit.mix, Kit.clamp

-- L'ora del giorno tinge anche gli attori
local ambient = { 1, 1, 1 }
function M.light(c) ambient = c end
local function paint(c, a, keep)
  local k = 0.42 * (1 - (keep or 0))
  Kit.color(c[1] * (1 - k + k * ambient[1]) * (1 - k * 0.25), c[2] * (1 - k + k * ambient[2]) * (1 - k * 0.25),
    c[3] * (1 - k + k * ambient[3]) * (1 - k * 0.25), a or 1)
end

local INK = hex "12202B"

-- Due ossa lunghe a e b da (x1,y1) a (x2,y2): dove sta la piega?
-- side = +1 / -1: da che parte si piega
local function knee(x1, y1, x2, y2, a, b, side)
  local dx, dy = x2 - x1, y2 - y1
  local d = math.max(0.01, math.sqrt(dx * dx + dy * dy))
  local reach = (a + b) * 0.998
  if d > reach then
    x2, y2 = x1 + dx / d * reach, y1 + dy / d * reach
    dx, dy, d = x2 - x1, y2 - y1, reach
  end
  local along = (a * a - b * b + d * d) / (2 * d)
  local h = math.sqrt(math.max(0, a * a - along * along)) * side
  return x1 + dx / d * along + dy / d * h, y1 + dy / d * along - dx / d * h, x2, y2
end

-- Il giro del piede in una falcata: u da 0 a 1. Metà a terra, metà in aria
local function stride(u, len, lift, ground)
  u = u % 1
  if u < ground then return len * (0.5 - u / ground), 0, 0 end
  local s = (u - ground) / (1 - ground)
  return len * (-0.5 + Kit.smooth(s)), -lift * math.sin(math.pi * s) ^ 0.9, math.sin(math.pi * s)
end

-- =========================================================
-- L'esploratore
-- =========================================================
local SHIRT, SHIRT_D = hex "F2E3C2", hex "C9AE84"
local TROUSER, TROUSER_D = hex "3E6470", hex "294653"
local BOOT, BOOT_D = hex "8A4B2C", hex "5E3020"
local SKIN, SKIN_D = hex "D89A6C", hex "AD7049"
local HAT, HAT_D = hex "C98F4B", hex "8F5E30"
local SCARF, SCARF_D = hex "F0502E", hex "B4311F"
local BAG = hex "7A4A2A"

-- La sciarpa: una cordicella di punti che segue il collo (Verlet)
local scarf
function M.resetScarf() scarf = nil end
local function moveScarf(x, y, wind, dt, time, fall)
  -- a terra l'esploratore è girato: il vento va girato con lui
  local wx, wy, down = -wind * math.cos(1.5 * fall), -wind * math.sin(1.5 * fall), 1 - fall
  if not scarf then
    scarf = {}
    for i = 1, 8 do scarf[i] = { x = x - i * 5, y = y, px = x - i * 5, py = y } end
  end
  if dt <= 0 then return end
  scarf[1].x, scarf[1].y = x, y
  for i = 2, #scarf do
    local p = scarf[i]
    local vx, vy = (p.x - p.px) * 0.9, (p.y - p.py) * 0.9
    p.px, p.py = p.x, p.y
    p.x = p.x + vx + wx * dt * (0.9 + i * 0.05)
    p.y = p.y + vy + wy * dt * (0.9 + i * 0.05) + 648 * dt * dt * down + math.sin(time * 11 - i * 0.9) * wind * 0.0022
  end
  for _ = 1, 4 do
    for i = 2, #scarf do
      local a, b = scarf[i - 1], scarf[i]
      local dx, dy = b.x - a.x, b.y - a.y
      local d = math.max(0.01, math.sqrt(dx * dx + dy * dy))
      local k = (d - 5.4) / d
      if i == 2 then b.x, b.y = b.x - dx * k, b.y - dy * k
      else
        a.x, a.y = a.x + dx * k * 0.5, a.y + dy * k * 0.5
        b.x, b.y = b.x - dx * k * 0.5, b.y - dy * k * 0.5
      end
    end
  end
end

-- ---------------------------------------------------------
-- p = { run = 0..1 (fermo..corsa), phase = passi fatti, air = 0..1 (in
--       volo), spin = angolo, fall = 0..1 (a terra), streak, hurt }
-- wind muove la sciarpa.
-- ---------------------------------------------------------
function M.hero(p, dt, time)
  local run, u = p.run or 1, p.phase or 0
  local air, fall = p.air or 0, p.fall or 0
  local breathe = math.sin(time * 2.6) * (1 - run)

  local bob = run * math.abs(math.sin(u * TAU)) * 4.5
  local hipX, hipY = 0, -43 - bob + 2.5 * run + breathe * 0.4
  local lean = 0.05 + 0.24 * run - 0.1 * air
  local neckX, neckY = hipX + math.sin(lean) * 31, hipY - math.cos(lean) * 31 - breathe * 0.7
  local headX, headY = neckX + 3 + lean * 6, neckY - 11.5

  local function foot(ph, rest)
    local x, y, up = stride(ph, 50, 25, 0.38)
    x, y = rest + (x + 3 - rest) * run, y * run
    -- in volo: ginocchia raccolte
    return x + ((rest > 0 and 18 or -6) - x) * air, y + ((rest > 0 and -24 or -12) - y) * air, up * run
  end

  local function leg(ph, rest, c, cd, boot, grow)
    local fx, fy, up = foot(ph, rest)
    local kx, ky, ax, ay = knee(hipX, hipY, fx, fy - 5, 21, 21, 1)
    paint(grow > 0 and INK or c)
    Kit.capsule(hipX, hipY, 6.6 + grow, kx, ky, 5 + grow)
    paint(grow > 0 and INK or cd)
    Kit.capsule(kx, ky, 5 + grow, ax, ay, 4 + grow)
    paint(grow > 0 and INK or boot)
    local tilt = up * 0.85 + air * 0.4
    Kit.capsule(kx + (ax - kx) * 0.55, ky + (ay - ky) * 0.55, 4.7 + grow, ax, ay, 4.5 + grow)
    Kit.capsule(ax, ay + 1, 4 + grow, ax + math.cos(tilt) * 9, ay + 1.6 + math.sin(tilt) * 9, 3.2 + grow)
  end

  local function arm(ph, c, skin, grow)
    local s = math.sin(ph * TAU)
    local a = (0.15 + s * 0.95) * run + 0.06 + 0.05 * breathe
    a = a + (2.1 - a) * air * 0.9
    local ex, ey = neckX - 1 + math.sin(a) * 15, neckY + 5 + math.cos(a) * 15
    local b = a + 0.25 + 1.25 * run * (0.75 + 0.35 * s) * (1 - air)
    local hx, hy = ex + math.sin(b) * 14, ey + math.cos(b) * 14
    paint(grow > 0 and INK or c)
    Kit.capsule(neckX - 1, neckY + 5, 5 + grow, ex, ey, 4 + grow)
    paint(grow > 0 and INK or skin)
    Kit.capsule(ex, ey, 3.7 + grow, hx, hy, 3 + grow)
    g.circle("fill", hx, hy, 3.9 + grow)
  end

  g.push()
  -- a terra dopo un urto, oppure in capriola
  if fall > 0 then
    g.translate(-14 * fall, -3 * fall)
    g.rotate(-1.5 * fall)
  end
  if (p.spin or 0) ~= 0 then
    g.translate(0, -48)
    g.rotate(p.spin)
    g.translate(0, 48)
  end

  moveScarf(neckX - 3, neckY + 2, (p.wind or 150) * 0.5, dt, time, fall)

  local function scarfTail(grow, c)
    paint(c)
    local px, py
    for i, q in ipairs(scarf) do
      -- l'onda che corre lungo la stoffa
      local x, y = q.x, q.y + math.sin(time * 13 - i * 1.05) * (i - 1) * 0.55 * math.min(1, (p.wind or 150) / 180)
      if px then Kit.capsule(px, py, 3 + i * 0.22 + grow, x, y, 3.2 + i * 0.22 + grow) end
      px, py = x, y
    end
  end

  -- due passate: prima tutto più grosso e scuro (il contorno), poi i colori
  for pass = 1, 2 do
    local gr = pass == 1 and 1.7 or 0
    local function c(col) return pass == 1 and INK or col end
    scarfTail(gr, c(SCARF_D))
    arm(u + 0.5, c(SHIRT_D), c(SKIN_D), gr)
    leg(u + 0.5, -5, TROUSER_D, TROUSER_D, BOOT_D, gr)
    -- zaino
    paint(c(BAG))
    local bx, by = (hipX + neckX) / 2 - 9, (hipY + neckY) / 2 - 2
    Kit.capsule(bx, by - 6, 7.5 + gr, bx - 1, by + 7, 8 + gr)
    if pass == 2 then
      paint(HAT)
      Kit.capsule(bx - 5, by - 13, 3, bx + 5, by - 14, 3)       -- la coperta arrotolata
      paint(SHIRT_D)
      g.setLineWidth(1.3)
      g.line(bx - 6, by + 2, bx + 5, by + 1)
    end
    leg(u, 5, TROUSER, TROUSER_D, BOOT, gr)
    -- busto
    paint(c(SHIRT))
    Kit.capsule(hipX, hipY - 2, 8 + gr, neckX, neckY + 6, 9 + gr)
    if pass == 2 then
      paint(SHIRT_D)
      Kit.capsule(hipX - 4, hipY - 2, 3.6, neckX - 5, neckY + 7, 3.4)
      paint(BOOT_D)
      Kit.capsule(hipX - 7, hipY + 1, 2.2, hipX + 7, hipY + 1, 2.2)
      paint(hex "E9B44C")
      g.rectangle("fill", hipX + 3.5, hipY - 1.6, 4.4, 4.6, 1)
      paint(BAG)
      g.setLineWidth(2.4)
      g.line(neckX - 6, neckY + 1, hipX + 7, hipY - 8)
    end
    -- testa
    paint(c(SKIN))
    Kit.capsule(neckX, neckY + 1, 4 + gr, headX, headY + 3, 4 + gr)
    g.ellipse("fill", headX, headY, 9.4 + gr, 10.2 + gr)
    g.circle("fill", headX + 9, headY + 2, 2.4 + gr)             -- naso
    if pass == 2 then
      paint(SKIN_D)
      g.ellipse("fill", headX - 3, headY + 2.4, 2.4, 3)          -- orecchio
      paint(BOOT_D)
      g.arc("fill", "closed", headX - 1.5, headY - 1, 9, math.pi * 0.95, math.pi * 1.5)
      paint(INK)
      if fall > 0.5 then
        g.setLineWidth(1.4)
        g.line(headX + 3, headY - 2.5, headX + 6.5, headY + 1)
        g.line(headX + 6.5, headY - 2.5, headX + 3, headY + 1)
      else
        g.ellipse("fill", headX + 5, headY - 0.6, 1.3, 2)
        g.setLineWidth(1.3)
        g.line(headX + 3, headY - 4.6, headX + 7, headY - 4.2)
      end
      g.setLineWidth(1.2)
      if run > 0.5 then g.line(headX + 3.5, headY + 5.6, headX + 7, headY + 5) end
    end
    -- fazzoletto al collo
    paint(c(SCARF))
    Kit.capsule(neckX - 5, neckY + 2, 4.4 + gr, neckX + 5, neckY + 3.4, 4 + gr)
    -- cappello
    g.push()
    g.translate(headX, headY - 5)
    g.rotate(-0.1 - 0.06 * run)
    paint(c(HAT_D))
    g.ellipse("fill", 0, 0, 18.5 + gr, 3.8 + gr)
    paint(c(HAT))
    g.ellipse("fill", 0.5, -1, 18 + gr, 3 + gr)
    g.polygon("fill", -9.5 - gr, 0, -8 - gr, -9 - gr, -3, -12.5 - gr, 1, -11 - gr, 5, -12.5 - gr, 9 + gr, -8 - gr, 9.8 + gr, 0)
    if pass == 2 then
      paint(HAT_D)
      g.polygon("fill", -9.5, 0, -8, -9, -3, -12.5, -4, -1)
      paint(SCARF)
      g.polygon("fill", -9.5, -1, -9, -4, 9.4, -4, 9.8, -1)
    end
    g.pop()
    arm(u, c(SHIRT), c(SKIN), gr)
  end
  g.pop()
end

-- =========================================================
-- Il giaguaro (guarda a sinistra, verso l'esploratore)
--   run 0..1: dal passo felpato al galoppo; leap 0..1: balzo;
--   fade 0..1: sparisce (si scioglie in foglie d'oro)
-- =========================================================
local FUR, FUR_D, BELLY = hex "E8A23C", hex "B9702A", hex "F6DDAA"
local SPOT = hex "3A2016"

function M.jaguar(p, time)
  local run, u, leap = p.run or 0, p.phase or 0, p.leap or 0
  local crouch = p.crouch or 0
  local flex = math.sin(u * TAU) * 6 * run
  local base = -39 + crouch * 9 - math.abs(math.sin(u * TAU)) * 3 * run
  local breathe = math.sin(time * 3) * 0.8
  local sx, sy = -26 - flex * 0.6, base + crouch * 4 + breathe * 0.4        -- spalle
  local hx, hy = 27 + flex * 0.6, base - 1 - crouch * 2                      -- anche
  local midY = base + 1 - flex * 0.6 + breathe * 0.5
  local headX, headY = sx - 25, sy - 11 + crouch * 9 + math.sin(u * TAU + 0.8) * 2 * run

  local function leg(front, ph, dark, gr)
    local rx, ry = front and sx or hx, (front and sy or hy) + 5
    local fx, fy = stride(ph, (front and 34 or 36) + 30 * run, 9 + 13 * run, 0.55 - 0.15 * run)
    fx = (front and sx - 3 or hx + 3) - fx * 0.98     -- guarda a sinistra: a terra la zampa va verso destra
    if leap > 0 then
      fx = fx + ((front and sx - 34 or hx + 30) - fx) * leap
      fy = fy + ((front and -22 or -12) - fy) * leap
    end
    local kx, ky, ax, ay = knee(rx, ry, fx, fy - 4, 19, 18, front and -1 or 1)
    paint(gr > 0 and INK or (dark and FUR_D or FUR))
    Kit.capsule(rx, ry, (front and 9.5 or 11.5) + gr, kx, ky, 6 + gr)
    Kit.capsule(kx, ky, 5.6 + gr, ax, ay, 4.2 + gr)
    Kit.capsule(ax, ay + 0.6, 4.2 + gr, ax - 6, ay + 1.4, 3.6 + gr)
    if gr == 0 and not dark then
      paint(SPOT)
      for i = 1, 2 do g.ellipse("fill", rx + (kx - rx) * 0.4 * i, ry + (ky - ry) * 0.42 * i, 2, 1.5) end
      for i = 1, 2 do
        g.setLineWidth(1.7)
        local qx, qy = kx + (ax - kx) * (0.2 + 0.3 * i), ky + (ay - ky) * (0.2 + 0.3 * i)
        g.line(qx - 3, qy, qx + 3, qy + 0.6)
      end
    end
  end

  local tail = {}
  for i = 0, 6 do
    local k = i / 6
    tail[#tail + 1] = { hx + 8 + k * 44, hy - 4 - 26 * k * (0.7 + 0.3 * run) + math.sin(time * 4 - k * 4) * 8 * k + 10 * math.sin(k * math.pi), 4.4 - k * 1.3 }
  end
  local body = { { sx - 7, sy + 1, 11 }, { sx, sy + 1.5, 15.5 }, { (sx + hx) / 2, midY + 1, 12.5 }, { hx - 2, hy + 1, 13.5 }, { hx + 7, hy + 1, 9 } }

  for pass = 1, 2 do
    local gr = pass == 1 and 1.7 or 0
    local function c(col) return pass == 1 and INK or col end
    leg(true, u + 0.12 + 0.38 * (1 - run), true, gr)
    leg(false, u + 0.58 - 0.38 * (1 - run) * 0.2, true, gr)
    paint(c(FUR))
    Kit.spline(tail, 3, gr)
    if pass == 2 then
      paint(SPOT)
      for i = 1, 4 do
        local x, y, r = Kit.along(tail, 0.2 + i * 0.16)
        g.circle("fill", x, y, r * 0.8)
      end
      Kit.capsule(tail[6][1], tail[6][2], 3.4, tail[7][1], tail[7][2], 3.1)
    end
    paint(c(FUR))
    Kit.spline(body, 5, gr)
    if pass == 2 then
      paint(BELLY)
      Kit.spline({ { sx + 2, sy + 11, 3 }, { (sx + hx) / 2, midY + 10.5, 2.6 }, { hx - 6, hy + 10, 2 } }, 5)
      paint(mix(FUR, { 1, 1, 0.8 }, 0.3))
      Kit.spline({ { sx - 4, sy - 9, 2 }, { (sx + hx) / 2, midY - 8.5, 1.8 }, { hx, hy - 9, 2 } }, 5)
      -- le rosette: anelli spezzati, più scuri dentro
      for row = -1, 1 do
        for i = 0, 5 do
          local x, y, r = Kit.along(body, clamp(0.13 + i * 0.13 + (row % 2) * 0.05, 0, 0.98))
          y = y + row * r * 0.52
          local s = 3.3 - math.abs(row) * 0.7
          paint(FUR_D)
          g.ellipse("fill", x, y, s * 1.15, s * 0.9)
          paint(SPOT)
          g.setLineWidth(1.5)
          g.arc("line", "open", x, y, s, 0.4 + i, 2.9 + i, 8)
          g.arc("line", "open", x, y, s, 3.5 + i, 5.9 + i, 8)
        end
      end
    end
    leg(true, u, false, gr)
    leg(false, u + 0.5 + 0.2 * (1 - run), false, gr)
    -- collo e testa
    paint(c(FUR))
    Kit.capsule(sx - 5, sy - 1, 11 + gr, headX + 4, headY, 9.5 + gr)
    for _, e in ipairs({ { 6, -9 }, { -1.5, -10.5 } }) do
      paint(c(FUR_D))
      g.circle("fill", headX + e[1], headY + e[2], 4.2 + gr)
      if pass == 2 then
        paint(SPOT)
        g.circle("fill", headX + e[1], headY + e[2] + 0.6, 2.2)
      end
    end
    paint(c(FUR))
    g.ellipse("fill", headX, headY, 12 + gr, 10.8 + gr)
    local jaw = p.roar or 0
    paint(c(BELLY))
    if jaw > 0.05 then
      Kit.capsule(headX - 4, headY + 6 + jaw * 3, 4 + gr, headX - 11, headY + 7 + jaw * 7, 3 + gr)
    end
    Kit.capsule(headX - 6, headY + 3, 6 + gr, headX - 12, headY + 3.4, 4.8 + gr)
    if pass == 2 then
      if jaw > 0.05 then
        paint(hex "8E1F2A")
        g.polygon("fill", headX - 4, headY + 6, headX - 15, headY + 6.5, headX - 12, headY + 7 + jaw * 5, headX - 5, headY + 7 + jaw * 3)
        paint(hex "FFFDF0")
        g.polygon("fill", headX - 14.4, headY + 6, headX - 11.6, headY + 6, headX - 13.4, headY + 11)
        g.polygon("fill", headX - 9.6, headY + 6, headX - 7.4, headY + 6, headX - 8.6, headY + 9.6)
      else
        paint(SPOT)
        g.setLineWidth(1.3)
        g.line(headX - 16, headY + 5.6, headX - 10, headY + 6.6, headX - 6, headY + 5)
      end
      paint(SPOT)
      g.ellipse("fill", headX - 15.6, headY + 0.8, 2.4, 1.9)      -- naso
      for i = 0, 2 do g.circle("fill", headX + 3 + i * 3.2, headY - 3 + i * 3.4, 1.3) end
      g.circle("fill", headX + 1, headY - 6.5, 1.2)
      g.circle("fill", headX + 4, headY + 5, 1.2)
      -- l'occhio che brilla
      g.polygon("fill", headX - 9.6, headY - 4.4, headX - 2.4, headY - 5.4, headX - 3.4, headY - 0.6, headX - 8, headY - 0.6)
      Kit.color(0.98, 1, 0.45)
      g.ellipse("fill", headX - 5.9, headY - 2.7, 2.5, 1.8)
      Kit.color(0.05, 0.08, 0.05)
      g.ellipse("fill", headX - 6.3, headY - 2.7, 0.8, 1.7)
    end
  end
  Kit.glow(headX - 6, headY - 2.7, 13, 10, { 1, 0.95, 0.4 }, 0.35, true)
  return headX, headY
end

-- =========================================================
-- Il masso: la superficie gira, la luce resta ferma
-- =========================================================
M.ROCK_R = 47
local rock, rockLight, gate, slab

-- la tinta dell'ombra sul masso, secondo il tema
local COLD = { own = { 0.02, 0.05, 0.1 }, light = { 0.05, 0.05, 0.05 }, dark = { 0.03, 0.03, 0.03 },
  paper = { 0.09, 0.06, 0.03 }, table = { 0.02, 0.07, 0.05 } }

local function bakeRock()
  local gen = love.math.newRandomGenerator(5)
  local r = M.ROCK_R
  local size = 2 * r + 12
  local edge = {}
  for i = 0, 27 do
    local a = i / 28 * TAU
    local k = r * (0.945 + 0.055 * math.sin(a * 5 + 1) * math.cos(a * 3))
    edge[#edge + 1], edge[#edge + 2] = math.cos(a) * k, math.sin(a) * k
  end
  rock = Kit.bake(size, size, 2.5, function()
    g.translate(size / 2, size / 2)
    Kit.color(INK)
    g.push() g.scale(1.045) Kit.shape(edge) g.pop()
    Kit.color(hex "9C8F7E")
    Kit.shape(edge)
    g.stencil(function() Kit.shape(edge) end, "replace", 1)
    g.setStencilTest("equal", 1)
    for _ = 1, 30 do
      local a, d, s = gen:random() * TAU, math.sqrt(gen:random()) * r, 5 + gen:random() * 13
      Kit.color(Kit.mix(hex "8A7C6C", hex "B4A690", gen:random()))
      local q = {}
      for i = 0, 6 do
        local b, k = i / 7 * TAU, s * (0.7 + 0.4 * gen:random())
        q[#q + 1], q[#q + 2] = math.cos(a) * d + math.cos(b) * k, math.sin(a) * d + math.sin(b) * k
      end
      if love.math.isConvex(q) then g.polygon("fill", q) end
    end
    -- un volto scolpito: era la testa di una statua
    local function groove(w, ...)
      g.setLineJoin("none")
      Kit.color(0.24, 0.2, 0.18) g.setLineWidth(w) g.line(...)
      g.push() g.translate(1.1, 1.4) Kit.color(0.82, 0.77, 0.66, 0.7) g.setLineWidth(w * 0.4) g.line(...) g.pop()
    end
    groove(3.4, -31, -17, -20, -23, -7, -17)
    groove(3.4, 7, -17, 20, -23, 31, -17)
    groove(3, -4, -12, -8, 8, 8, 8, 4, -12)
    groove(3.4, -20, 23, -16, 17, 16, 17, 20, 23, 16, 28, -16, 28, -20, 23)
    for x = -9, 9, 9 do groove(2.4, x, 18, x, 27) end
    for _, x in ipairs({ -19, 19 }) do
      Kit.color(0.24, 0.2, 0.18) g.ellipse("fill", x, -7, 8, 6)
      Kit.color(0.72, 0.66, 0.56) g.ellipse("fill", x, -6.4, 5.4, 4)
      Kit.color(0.24, 0.2, 0.18) g.circle("fill", x, -6.4, 2)
    end
    -- muschio
    for _ = 1, 260 do
      local a, d = 3.5 + gen:random() * 1.6, r * (0.72 + 0.3 * gen:random())
      Kit.color(Kit.mix(hex "3F6B3A", hex "8FB152", gen:random()))
      g.circle("fill", math.cos(a) * d, math.sin(a) * d, 1.2 + 2.2 * gen:random())
    end
    g.setStencilTest()
  end)
  -- luce e ombra, sempre dalla stessa parte
  local n = 192
  local warm = Style.grey and { 1, 0.985 } or { 0.94, 0.78 }
  local cold = COLD[Style.name] or COLD.own
  local data = love.image.newImageData(n, n)
  data:mapPixel(function(px, py)
    local x, y = (px + 0.5) / n * 2 - 1, (py + 0.5) / n * 2 - 1
    local d = x * x + y * y
    if d > 1 then return 0, 0, 0, 0 end
    local z = math.sqrt(1 - d)
    local l = 0.52 * x - 0.6 * y + 0.6 * z
    local edgeA = clamp((1 - math.sqrt(d)) * 26, 0, 1)
    if l > 0.62 then
      local a = (l - 0.62) * 0.9 * edgeA
      return a, a * warm[1], a * warm[2], a
    end
    return cold[1] * edgeA, cold[2] * edgeA, cold[3] * edgeA, clamp((0.62 - l) * 0.78, 0, 0.82) * edgeA
  end)
  rockLight = g.newImage(data)
end

function M.boulder(angle)
  if not rock then bakeRock() end
  local r = M.ROCK_R
  Kit.color(1 - 0.25 * (1 - ambient[1]), 1 - 0.25 * (1 - ambient[2]), 1 - 0.25 * (1 - ambient[3]))
  Kit.stamp(rock, 0, -r, angle, 1, 1, rock.w / 2, rock.h / 2)
  g.setBlendMode("alpha", "premultiplied")
  g.setColor(1, 1, 1)
  g.draw(rockLight, 0, -r, 0, 2 * r / 192 * 0.985, nil, 96, 96)
  g.setBlendMode("alpha")
end

-- =========================================================
-- Il portone del tempio: due pilastri, un architrave con la maschera del
-- giaguaro, una lastra che sale. L'origine è in basso, al centro.
-- =========================================================
M.GATE_W, M.GATE_H = 190, 250
local DOOR_W, DOOR_H = 88, 142

local function stoneBlock(gen, x, y, w, h, l)
  local c = Kit.mix(hex "8D8371", hex "C6B896", l)
  Kit.color(c[1] * 0.42, c[2] * 0.42, c[3] * 0.46)
  g.rectangle("fill", x, y, w, h, 2)
  Kit.color(c[1] * 0.8, c[2] * 0.8, c[3] * 0.82)
  g.rectangle("fill", x + 1, y + 1, w - 2, h - 2, 2)
  Kit.color(c)
  g.rectangle("fill", x + 2.5, y + 1, w - 3.5, h - 4.5, 2)
  Kit.color(1, 0.98, 0.86, 0.3)
  g.rectangle("fill", x + 3, y + 1, w - 5, 1.2)
  for _ = 1, w * h / 90 do
    Kit.color(0.25, 0.22, 0.2, 0.08 + 0.14 * gen:random())
    g.ellipse("fill", x + 3 + gen:random() * (w - 6), y + 3 + gen:random() * (h - 7), 0.6 + gen:random() * 1.6, 0.6 + gen:random())
  end
end

local function carve(w, ...)
  g.setLineJoin("miter")
  Kit.color(0.2, 0.17, 0.17, 0.9) g.setLineWidth(w) g.line(...)
  g.push() g.translate(0.9, 1.1) Kit.color(1, 0.95, 0.8, 0.35) g.setLineWidth(w * 0.4) g.line(...) g.pop()
end

local function bakeGate()
  local gen = love.math.newRandomGenerator(9)
  local w, h = M.GATE_W, M.GATE_H
  gate = Kit.bake(w + 20, h + 6, 2.2, function()
    g.translate(w / 2 + 10, h + 4)
    -- il buio dentro
    Kit.color(0.04, 0.05, 0.08)
    g.rectangle("fill", -DOOR_W / 2 - 4, -DOOR_H - 6, DOOR_W + 8, DOOR_H + 8)
    for side = -1, 1, 2 do
      local y = 0
      for i = 1, 5 do
        local bh = i == 1 and 26 or 30
        local bw = i == 1 and 46 or (i == 5 and 44 or 38)
        local cx = side * (DOOR_W / 2 + 21)
        stoneBlock(gen, cx - bw / 2, y - bh, bw, bh, 0.35 + 0.4 * gen:random() + side * 0.12)
        if i == 3 then
          carve(2.2, cx - 11, y - 8, cx - 11, y - 22, cx + 11, y - 22, cx + 11, y - 11, cx - 3, y - 11, cx - 3, y - 16, cx + 5, y - 16)
        elseif i == 2 or i == 4 then
          for k = -1, 1 do carve(1.8, cx + k * 9 - 3.5, y - 10, cx + k * 9, y - 19, cx + k * 9 + 3.5, y - 10) end
        end
        y = y - bh
      end
    end
    -- architrave a gradoni
    stoneBlock(gen, -w / 2, -DOOR_H - 34, w, 30, 0.7)
    stoneBlock(gen, -w / 2 + 14, -DOOR_H - 58, w - 28, 25, 0.55)
    stoneBlock(gen, -w / 2 + 34, -DOOR_H - 78, w - 68, 21, 0.75)
    for x = -76, 76, 19 do
      if math.abs(x) > 30 then carve(2, x - 6, -DOOR_H - 12, x - 6, -DOOR_H - 24, x + 5, -DOOR_H - 24, x + 5, -DOOR_H - 16, x - 1, -DOOR_H - 16) end
    end
    -- la maschera
    g.push()
    g.translate(0, -DOOR_H - 36)
    local dark, mid, lite = hex "3B332F", hex "A99A7D", hex "DCCDA8"
    local function blob(c, x, y, rx, ry) Kit.color(c) g.ellipse("fill", x, y, rx, ry) end
    for s = -1, 1, 2 do blob(dark, s * 25, -22, 11.5, 12) blob(mid, s * 25, -22, 9, 9.5) blob(dark, s * 25, -20, 5, 6) end
    blob(dark, 0, 0, 36, 30)
    blob(mid, 0, 0, 33.5, 27.5)
    blob(lite, 3, -6, 28, 18)
    blob(mid, 0, 0, 28, 20)
    for s = -1, 1, 2 do
      Kit.color(dark)
      g.polygon("fill", s * 6, -5, s * 24, -13, s * 23, -2, s * 11, 1)
      g.setLineWidth(3)
      g.line(s * 4, -11, s * 14, -18, s * 27, -17)
    end
    Kit.color(dark)
    g.polygon("fill", -8, 5, 8, 5, 3, 11, -3, 11)
    g.polygon("fill", -18, 14, 18, 14, 14, 24, -14, 24)
    Kit.color(hex "F2E8CB")
    for s = -1, 1, 2 do
      g.polygon("fill", s * 15, 14, s * 9, 14, s * 11.5, 22)
      g.polygon("fill", s * 6, 24, s * 2, 24, s * 4, 18)
    end
    g.pop()
    -- muschio e rampicanti
    for _ = 1, 330 do
      local side = gen:random() < 0.62 and -1 or 1
      local x, y = side * (w / 2 - 2 - gen:random() ^ 2 * 62), -DOOR_H - 34 - gen:random() * 3
      if gen:random() < 0.4 then x, y = side * (w / 2 - 18 - gen:random() ^ 2 * 40), -DOOR_H - 58 end
      Kit.color(Kit.mix(hex "2F5B35", hex "8DB450", gen:random()))
      Kit.leaf(x, y, 4 + 7 * gen:random(), 3.4, 0.7 + 1.7 * gen:random())
    end
    for _, v in ipairs({ { -86, 70 }, { -70, 42 }, { 78, 54 }, { 88, 92 }, { -58, 96 } }) do
      for i = 0, v[2], 5 do
        Kit.color(Kit.mix(hex "2F5B35", hex "8DB450", gen:random()))
        Kit.leaf(v[1] + math.sin(i * 0.11 + v[1]) * 3, -DOOR_H - 32 + i, 8.5, 4.2, (i % 2 == 0) and 0.5 or 2.6)
      end
    end
  end)
  slab = Kit.bake(DOOR_W, DOOR_H, 2.2, function()
    stoneBlock(gen, 0, 0, DOOR_W, DOOR_H, 0.25)
    Kit.color(0.2, 0.17, 0.17, 0.85)
    g.setLineWidth(2.4)
    g.rectangle("line", 8, 8, DOOR_W - 16, DOOR_H - 16, 3)
    -- un re inciso sulla porta: qui serve lo scacco matto
    g.push()
    g.translate(DOOR_W / 2, DOOR_H / 2 + 38)
    Kit.color(0.2, 0.17, 0.17, 0.9)
    g.rectangle("fill", -24, -9, 48, 9, 2)
    g.rectangle("fill", -20, -17, 40, 6, 2)
    g.polygon("fill", -13, -19, 13, -19, 9, -46, -9, -46)
    g.polygon("fill", -11, -48, 11, -48, 19, -68, 0, -74, -19, -68)
    g.rectangle("fill", -2.6, -92, 5.2, 18)
    g.rectangle("fill", -8, -87, 16, 5.2)
    Kit.color(1, 0.95, 0.8, 0.22)
    g.polygon("fill", 3, -21, 11, -21, 7.6, -45, 3, -45)
    g.pop()
  end)
end

-- open 0..1: la lastra sale; lit 0..1: gli occhi e i bracieri si accendono
function M.gate(open, lit, time)
  if not gate then bakeGate() end
  local k = { 1 - 0.4 * (1 - ambient[1]), 1 - 0.4 * (1 - ambient[2]), 1 - 0.4 * (1 - ambient[3]) }
  Kit.color(k)
  Kit.stamp(gate, 0, 4, 0, 1, 1, gate.w / 2, gate.h)
  if open < 1 then
    -- la lastra sale: si vede solo la parte ancora sotto l'architrave
    local iw, ih = slab.img:getDimensions()
    slab.quad = slab.quad or g.newQuad(0, 0, iw, ih, iw, ih)
    slab.quad:setViewport(0, ih * open, iw, ih * (1 - open), iw, ih)
    Kit.color(k)
    g.setBlendMode("alpha", "premultiplied")
    g.draw(slab.img, slab.quad, -DOOR_W / 2, -DOOR_H, 0, DOOR_W / iw, DOOR_H / ih)
    g.setBlendMode("alpha")
  end
  if open > 0 then
    Kit.glow(0, -DOOR_H * 0.45, DOOR_W * 0.6, DOOR_H * 0.6, { 1, 0.75, 0.35 }, 0.5 * open, true)
  end
  for s = -1, 1, 2 do
    local f = 0.8 + 0.2 * math.sin(time * 13 + s) * math.sin(time * 7.3)
    Kit.glow(s * 14, -DOOR_H - 42, 12, 9, { 1, 0.6, 0.2 }, (0.25 + 0.75 * lit) * f, true)
    if lit > 0 then
      Kit.color(1, 0.85, 0.4, lit)
      g.ellipse("fill", s * 15, -DOOR_H - 42, 4, 2.6)
    end
  end
end

-- Il braciere accanto al portone
function M.brazier(time, lit)
  paint(INK)
  g.polygon("fill", -15, -34, 15, -34, 9, -21, -9, -21)
  Kit.capsule(-7, -22, 2.6, -12, -1, 2.4)
  Kit.capsule(7, -22, 2.6, 12, -1, 2.4)
  paint(hex "7A5A3C")
  g.polygon("fill", -13, -33, 13, -33, 7.6, -23, -7.6, -23)
  Kit.glow(0, -48, 78, 66, { 1, 0.55, 0.18 }, 0.42 * lit, true)
  for i, c in ipairs({ hex "E8501F", hex "FF9A2B", hex "FFE07A" }) do
    local s = (1.25 - i * 0.28) * lit
    Kit.color(c)
    for j = -1, 1 do
      local h = (24 + 7 * math.sin(time * 11 + j * 2 + i)) * s * (j == 0 and 1.25 or 0.8)
      Kit.leaf(j * 6 * s, -31, h, 13 * s, -math.pi / 2 + 0.16 * math.sin(time * 8 + j * 3) + j * 0.14)
    end
  end
end

-- L'ombra per terra
function M.shadow(x, y, w, a)
  Kit.glow(x, y, w, w * 0.16, { 0.02, 0.05, 0.08 }, a or 0.55)
end

-- Cambio di tema: via i disegni con i vecchi colori
function M.reset()
  for _, b in ipairs({ rock or false, gate or false, slab or false }) do if b then b.img:release() end end
  if rockLight then rockLight:release() end
  rock, rockLight, gate, slab = nil, nil, nil, nil
end

-- Tutto quello che va disegnato una volta sola
function M.prepare()
  if not rock then bakeRock() return 1 end
  if not gate then bakeGate() return 0 end
  return 0
end

return M
