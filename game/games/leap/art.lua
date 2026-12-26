-- =========================================================
-- games/leap/art.lua – i disegni di Leap, visti dall'alto (niente
-- immagini: tutto è calcolato qui).
--
-- Ogni cosa è fatta a strati: ombra spostata in basso, corpo, una
-- fascia chiara dove batte la luce, dettagli. Le misure sono in pixel
-- del campo (una casella = 26).
--
-- I colori vengono dal tema: grigi in LIGHT e DARK, con la rana unica
-- cosa arancione; nei temi classici acqua blu, prato verde, auto colorate.
-- Si chiedono a ogni fotogramma (il tema può cambiare in pausa).
-- =========================================================

local Theme = require("core.theme")
local Ui    = require("core.ui")
local S     = require("games.leap.settings")

local M = {}

local C = Ui.C
local G = love.graphics
local CELL = S.CELL
local sin, cos, pi, max, min = math.sin, math.cos, math.pi, math.max, math.min

local function mix(a, b, k)
  return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, 1 }
end
local function set(c, a) G.setColor(c[1], c[2], c[3], a or 1) end

local WHITE, BLACK = { 1, 1, 1 }, { 0, 0, 0 }

-- ---------------------------------------------------------
-- I colori del tema (ricalcolati solo quando il tema cambia)
-- ---------------------------------------------------------
local pal, palName
local function P()
  if palName == Theme.name then return pal end
  palName = Theme.name
  if Theme.classic then
    local dark = Theme.dark
    local grass = dark and mix(C.panel, Theme.hue("green"), 0.22) or mix(Theme.hue("green"), WHITE, 0.52)
    local water = dark and mix(Theme.hue("blue"), { 0.03, 0.16, 0.24 }, 0.72) or mix(Theme.hue("blue"), WHITE, 0.42)
    pal = {
      grass = grass, tuft = mix(grass, dark and WHITE or Theme.hue("green"), dark and 0.22 or 0.6),
      water = water, wave = mix(water, WHITE, dark and 0.28 or 0.5), deep = mix(water, BLACK, 0.18),
      road = dark and { 0.16, 0.19, 0.18, 1 } or { 0.36, 0.34, 0.33, 1 }, dash = { 0.93, 0.90, 0.80, 1 },
      log = { 0.60, 0.40, 0.24, 1 }, logDark = { 0.40, 0.25, 0.14, 1 }, logLight = { 0.75, 0.55, 0.36, 1 },
      ring = { 0.90, 0.76, 0.55, 1 },
      shell = { 0.35, 0.33, 0.18, 1 }, shellLight = { 0.62, 0.58, 0.30, 1 }, skin = { 0.55, 0.66, 0.34, 1 },
      gator = { 0.27, 0.42, 0.25, 1 }, gatorDark = { 0.17, 0.29, 0.17, 1 },
      frog = dark and Theme.hue("green") or { 0.33, 0.68, 0.30, 1 }, frogDark = { 0.10, 0.30, 0.14, 1 },
      belly = { 0.86, 0.94, 0.62, 1 }, pad = { 0.24, 0.52, 0.30, 1 }, padLight = { 0.40, 0.68, 0.40, 1 },
      flower = { 0.96, 0.72, 0.80, 1 }, fly = { 0.98, 0.80, 0.25, 1 },
      cars = {
        car = Theme.hue("red"), racer = Theme.hue("yellow"), van = Theme.hue("blue"),
        tractor = Theme.hue("orange"), truck = { 0.90, 0.87, 0.80, 1 }, bus = Theme.hue("teal"),
      },
      glass = { 0.13, 0.16, 0.20, 1 }, tyre = { 0.08, 0.08, 0.08, 1 },
    }
  else
    local dark = Theme.dark
    local grey = function(v) return { v, v, v * 0.985, 1 } end
    pal = {
      grass = dark and grey(0.15) or grey(0.975), tuft = dark and grey(0.29) or grey(0.80),
      water = dark and grey(0.085) or grey(0.845), wave = dark and grey(0.22) or grey(0.97),
      deep = dark and grey(0.03) or grey(0.72),
      road = dark and grey(0.21) or grey(0.36), dash = dark and grey(0.42) or grey(0.62),
      log = dark and grey(0.45) or grey(0.42), logDark = dark and grey(0.26) or grey(0.22),
      logLight = dark and grey(0.60) or grey(0.58), ring = dark and grey(0.80) or grey(0.86),
      shell = dark and grey(0.72) or grey(0.16), shellLight = dark and grey(0.90) or grey(0.42),
      skin = dark and grey(0.50) or grey(0.50),
      gator = dark and grey(0.34) or grey(0.24), gatorDark = dark and grey(0.17) or grey(0.10),
      frog = C.accent, frogDark = { 0.42, 0.13, 0.02, 1 }, belly = { 1, 0.80, 0.66, 1 },
      pad = dark and grey(0.30) or grey(0.66), padLight = dark and grey(0.42) or grey(0.76),
      flower = dark and grey(0.85) or grey(0.99), fly = C.accent,
      cars = {
        car = grey(0.93), racer = dark and grey(0.80) or grey(0.99), van = grey(0.70),
        tractor = dark and grey(0.62) or grey(0.56), truck = grey(0.88), bus = grey(0.78),
      },
      glass = grey(0.10), tyre = grey(0.05),
    }
  end
  return pal
end
M.palette = P

-- ---------------------------------------------------------
-- Un bagliore morbido: un disco che sfuma verso il bordo
-- ---------------------------------------------------------
local glowMesh
function M.glow(x, y, r, color, alpha)
  if not glowMesh then
    local v = { { 0, 0, 0, 0, 1, 1, 1, 1 } }
    for k = 0, 28 do
      local a = 2 * pi * k / 28
      v[#v + 1] = { cos(a), sin(a), 0, 0, 1, 1, 1, 0 }
    end
    glowMesh = G.newMesh(v, "fan", "static")
  end
  set(color, alpha)
  G.draw(glowMesh, x, y, 0, r, r)
end

-- Numeri "a caso" ma sempre uguali per lo stesso posto
local function noise(a, b) return (sin(a * 12.9898 + b * 78.233) * 43758.5453) % 1 end

-- ---------------------------------------------------------
-- Il terreno: tane, fiume, isola, strada, partenza
-- ---------------------------------------------------------
local function grassRow(row, w, p)
  local y = (row - 1) * CELL
  set(p.grass)
  G.rectangle("fill", 0, y, w, CELL)
  set(p.tuft)
  G.setLineWidth(1)
  for i = 0, 17 do
    local x = (i + 0.2 + 0.6 * noise(i, row)) * w / 18
    local ty = y + 7 + 14 * noise(row, i + 3)
    if noise(i, row * 3) < 0.7 then
      G.line(x - 2, ty - 3, x, ty)
      G.line(x, ty, x + 0.5, ty - 4.5)
      G.line(x, ty, x + 3, ty - 2.5)
    else
      G.circle("fill", x, ty, 1.3, 8)
    end
  end
end

function M.ground(g, t)
  local p = P()
  local w = S.COLS * CELL
  -- strada
  set(p.road)
  G.rectangle("fill", 0, 7 * CELL, w, 5 * CELL)
  set(p.dash)
  for row = 8, 11 do
    for k = 0, 9 do G.rectangle("fill", k * 39 + 10, row * CELL - 0.75, 19, 1.5) end
  end
  -- l'isola e la partenza: prato, col cordolo verso la strada
  grassRow(S.ISLAND, w, p)
  grassRow(S.START_ROW, w, p)
  for _, y in ipairs({ S.ISLAND * CELL, (S.START_ROW - 1) * CELL - 3 }) do
    set(mix(p.road, WHITE, 0.55))
    G.rectangle("fill", 0, y, w, 3)
    set(p.road)
    for k = 1, 14 do G.rectangle("fill", k * CELL - 0.5, y, 1, 3) end
  end
  -- acqua: ogni riga ha le sue increspature, che seguono la corrente
  set(p.water)
  G.rectangle("fill", 0, 0, w, 6 * CELL)
  G.setLineWidth(1.2)
  for row = 2, 6 do
    local v = g.lanes[row].v
    for k = 0, 8 do
      local n = noise(k, row)
      local len = 7 + 9 * n
      local x = (k * 48 + n * 30 + v * CELL * 0.55 * t) % (w + 60) - 30
      local y = (row - 1) * CELL + 5 + 16 * noise(row, k)
      set(p.wave, 0.55 + 0.35 * sin(t * 2 + k * 2 + row))
      G.line(x, y, x + len * 0.3, y - 1.3, x + len * 0.7, y - 1.3, x + len, y)
    end
  end
  -- la sponda dell'isola, con un filo di schiuma
  set(p.deep)
  G.rectangle("fill", 0, 6 * CELL - 2, w, 2)
end

-- La sponda in alto con le cinque tane (il prato copre l'acqua tranne lì)
function M.bank(g, t)
  local p = P()
  local w = S.COLS * CELL
  local half = 21
  local x0 = 0
  for i = 1, #S.HOMES + 1 do
    local x1 = S.HOMES[i] and S.HOMES[i] * CELL - half or w
    set(p.deep)
    G.rectangle("fill", x0, 4, x1 - x0, CELL)
    set(p.grass)
    G.rectangle("fill", x0, 0, x1 - x0, CELL - 1)
    set(p.tuft)
    G.setLineWidth(1)
    for k = 0, 2 do
      local x = x0 + (x1 - x0) * (k + 0.5) / 3
      local y = 9 + 9 * noise(k, i)
      G.line(x - 2, y - 3, x, y)
      G.line(x, y, x + 0.5, y - 5)
      G.line(x, y, x + 3, y - 3)
    end
    x0 = x1 + 2 * half
  end
  for i, h in ipairs(S.HOMES) do
    local x, y = h * CELL, CELL * 0.52
    set(p.grass)
    G.rectangle("fill", x - half, 0, 2 * half, 3)
    M.lilypad(x, y, 11, i)
    if g.homes[i] then M.frog(x, y, "down", 0, 0.86, 1) end
    if g.fly and g.fly.home == i then
      local a = g.fly.t < 1.5 and math.floor(t * 8) % 2 == 0 and 0.35 or 1
      M.firefly(x + 3 * sin(t * 3), y - 1 + 2 * cos(t * 4), t, a)
    end
  end
end

function M.lilypad(x, y, r, seed)
  local p = P()
  local a = seed * 1.3
  set(p.deep, 0.6)
  G.arc("fill", x + 0.5, y + 1.5, r, a + 0.3, a + 2 * pi - 0.3, 28)
  set(p.pad)
  G.arc("fill", x, y, r, a + 0.3, a + 2 * pi - 0.3, 28)
  set(p.padLight)
  G.setLineWidth(1)
  for k = 1, 6 do
    local b = a + 0.3 + (2 * pi - 0.6) * k / 7
    G.line(x, y, x + cos(b) * r * 0.82, y + sin(b) * r * 0.82)
  end
  -- un fiorellino sul bordo
  local fx, fy = x + cos(a + 0.75) * r * 0.9, y + sin(a + 0.75) * r * 0.9
  set(p.flower)
  for k = 0, 4 do G.circle("fill", fx + cos(k * 1.257) * 2, fy + sin(k * 1.257) * 2, 1.5, 8) end
  set(p.fly)
  G.circle("fill", fx, fy, 1.1, 8)
end

function M.firefly(x, y, t, a)
  local p = P()
  M.glow(x, y, 15 + 2 * sin(t * 9), p.fly, 0.6 * a)
  set(C.stoneLight, 0.8 * a)
  local flap = 1.5 + 1.2 * math.abs(sin(t * 40))
  G.ellipse("fill", x - 3, y - 2.4, 3, flap, 10)
  G.ellipse("fill", x + 3, y - 2.4, 3, flap, 10)
  set(C.stoneDark, a)
  G.ellipse("fill", x, y - 1.2, 1.7, 2.8, 12)
  set(p.fly, a)
  G.ellipse("fill", x, y + 2.4, 2, 2.6, 12)
end

-- ---------------------------------------------------------
-- La rana, centrata in (x, y). k = 0..1 a che punto è del salto:
-- in aria è più grande, con le zampe tese e l'ombra che si stacca.
-- ---------------------------------------------------------
local ANGLE = { up = 0, right = pi / 2, down = pi, left = -pi / 2 }

function M.frog(x, y, dir, k, size, alpha, baby)
  local p = P()
  local a = alpha or 1
  local air = k > 0 and sin(k * pi) or 0
  local s = (size or 1) * (1 + 0.22 * air)
  G.push()
  G.translate(x, y)
  G.push()
  G.translate(1 + 2 * air, 2 + 7 * air)
  set(BLACK, 0.22 * a)
  G.ellipse("fill", 0, 0, 8.5 * s, 8 * s, 24)
  G.pop()
  G.rotate(ANGLE[dir] or 0)
  G.scale(s)
  local skin, dark = p.frog, p.frogDark
  local ext = air * 5                       -- quanto sono tese le zampe
  for side = -1, 1, 2 do
    -- zampe dietro: coscia, stinco, piede
    G.setLineWidth(4.6)
    set(dark, a)
    G.line(side * 4.5, 4, side * (9 - ext * 0.6), 4.5 + ext, side * (7.5 - ext * 0.3), 9.5 + ext * 1.2)
    G.setLineWidth(3)
    set(skin, a)
    G.line(side * 4.5, 4, side * (9 - ext * 0.6), 4.5 + ext, side * (7.5 - ext * 0.3), 9.5 + ext * 1.2)
    -- zampe davanti
    G.setLineWidth(3.8)
    set(dark, a)
    G.line(side * 4, -3, side * 8.6, -5 - ext * 0.5, side * 8.4, -8 - ext)
    G.setLineWidth(2.2)
    set(skin, a)
    G.line(side * 4, -3, side * 8.6, -5 - ext * 0.5, side * 8.4, -8 - ext)
    G.circle("fill", side * 8.4, -8 - ext, 1.7, 10)
    G.circle("fill", side * (7.5 - ext * 0.3), 9.5 + ext * 1.2, 2, 10)
  end
  -- corpo
  set(dark, a)
  G.ellipse("fill", 0, 0.5, 7.4, 9.4, 28)
  set(skin, a)
  G.ellipse("fill", 0, 0.2, 6.5, 8.5, 28)
  set(p.belly, 0.75 * a)
  G.ellipse("fill", -1.4, 1.2, 1.1, 4.6, 14)
  G.ellipse("fill", 1.8, 1.8, 0.8, 3.6, 14)
  -- occhi sporgenti
  for side = -1, 1, 2 do
    set(dark, a)
    G.circle("fill", side * 4.2, -5.8, 3.3, 16)
    set(C.stoneLight, a)
    G.circle("fill", side * 4.2, -5.9, 2.5, 16)
    set(C.stoneDark, a)
    G.circle("fill", side * 4.3, -6.7, 1.35, 12)
  end
  G.pop()
  if baby then M.babyFrog(x, y + 1.5 - 3 * air, dir, a) end
end

-- Il piccolo: metà rana, più chiaro
function M.babyFrog(x, y, dir, a)
  local p = P()
  G.push()
  G.translate(x, y)
  G.rotate(ANGLE[dir] or 0)
  set(p.frogDark, a)
  G.ellipse("fill", 0, 0, 4.8, 5.4, 18)
  set(p.belly, a)
  G.ellipse("fill", 0, 0, 3.9, 4.5, 18)
  for side = -1, 1, 2 do
    set(C.stoneLight, a)
    G.circle("fill", side * 2.4, -3.2, 1.9, 12)
    set(C.stoneDark, a)
    G.circle("fill", side * 2.4, -3.6, 1, 10)
  end
  G.pop()
end

-- ---------------------------------------------------------
-- Il fiume: tronchi, tartarughe, coccodrilli.
-- x = bordo sinistro, y = centro della riga, w = lunghezza
-- ---------------------------------------------------------
local function log(x, y, w, seed, t)
  local p = P()
  y = y + sin(t * 1.6 + seed) * 0.6
  local h = 18
  set(p.deep, 0.75)
  G.rectangle("fill", x + 1, y - h / 2 + 4, w, h, 8)
  set(p.logDark)
  G.rectangle("fill", x + 1, y - h / 2, w - 2, h, 8)
  set(p.log)
  G.rectangle("fill", x + 2, y - h / 2 + 1, w - 4, h - 4, 7)
  set(p.logLight)
  G.rectangle("fill", x + 8, y - h / 2 + 2.5, w - 20, 2.4, 1.2)
  -- venature e nodi
  set(p.logDark, 0.75)
  G.setLineWidth(1)
  for k = 0, math.floor(w / 22) - 1 do
    local n = noise(seed, k)
    local vx = x + 10 + k * 22 + 8 * n
    local vy = y - 1 + 5 * noise(k, seed)
    if vx + 14 < x + w - 12 then G.line(vx, vy, vx + 8 + 6 * n, vy) end
    if n > 0.6 and vx < x + w - 24 then G.ellipse("line", vx + 4, y + 2, 2.8, 1.8, 12) end
  end
  -- la faccia tagliata, con gli anelli
  set(p.logDark)
  G.ellipse("fill", x + w - 7, y - 0.5, 6, h / 2 - 0.5, 20)
  set(p.ring)
  G.ellipse("fill", x + w - 7, y - 0.8, 4.8, h / 2 - 2, 20)
  set(p.logDark, 0.8)
  G.ellipse("line", x + w - 7, y - 0.8, 3, 4.4, 16)
  G.ellipse("line", x + w - 7, y - 0.8, 1.2, 1.9, 10)
end

local function turtle(x, y, face, seed, t, depth)
  local p = P()
  local s = 1 - 0.28 * depth
  local a = 1 - 0.8 * depth
  if depth > 0 then
    -- cerchi nell'acqua: "sto scendendo"
    set(p.wave, 0.9)
    G.setLineWidth(1.2)
    G.circle("line", x, y, 9 + 4 * ((t * 1.5 + seed) % 1), 24)
  end
  G.push()
  G.translate(x, y + sin(t * 2 + seed) * 0.6)
  G.scale(s * face, s)
  if depth < 0.5 then
    set(p.deep, 0.6)
    G.ellipse("fill", 0, 3, 10.5, 9.5, 22)
  end
  local paddle = sin(t * 5 + seed) * 2
  set(p.skin, a)
  G.ellipse("fill", 6, -8 - paddle * 0.3, 3.6, 2.4, 12)
  G.ellipse("fill", 6, 8 + paddle * 0.3, 3.6, 2.4, 12)
  G.ellipse("fill", -7, -7 + paddle * 0.4, 3, 2.1, 12)
  G.ellipse("fill", -7, 7 - paddle * 0.4, 3, 2.1, 12)
  G.ellipse("fill", 11, 0, 3.6, 3, 14)
  set(C.stoneDark, a)
  G.circle("fill", 12.4, -1.4, 0.8, 8)
  G.circle("fill", 12.4, 1.4, 0.8, 8)
  set(p.shell, a)
  G.circle("fill", 0, 0, 9.4, 26)
  set(p.shellLight, a)
  G.setLineWidth(1.3)
  G.circle("line", 0, 0, 4, 6)
  for k = 0, 5 do
    local b = k * pi / 3
    G.line(cos(b) * 4, sin(b) * 4, cos(b) * 8.4, sin(b) * 8.4)
  end
  set(WHITE, 0.16 * a)
  G.ellipse("fill", -1.5, -4, 5, 2.6, 16)
  G.pop()
end

local function gator(x, y, w, face, t)
  local p = P()
  G.push()
  G.translate(x + w / 2, y + sin(t * 1.4 + x * 0.01) * 0.5)
  G.scale(face, 1)                          -- la testa è davanti
  local h = w / 2
  local wag = sin(t * 3) * 2.5
  local open = 0.5 + 0.5 * sin(t * 4)
  set(p.deep, 0.75)
  G.ellipse("fill", -4, 4, h * 0.72, 8, 28)
  set(p.gatorDark)
  G.polygon("fill", -h + 1, wag, -h + 34, -6.5, -h + 34, 6.5)
  for _, q in ipairs({ { -22, -9 }, { -22, 9 }, { 10, -9 }, { 10, 9 } }) do G.ellipse("fill", q[1], q[2], 5, 2.6, 12) end
  set(p.gatorDark)
  G.rectangle("fill", -h + 24, -8.5, w - 52, 17, 8)
  set(p.gator)
  G.rectangle("fill", -h + 26, -7, w - 56, 12.5, 6)
  -- creste sulla schiena: è lì che si sale
  set(p.gatorDark)
  for k = 0, 5 do
    local cx = -h + 32 + k * 8
    G.polygon("fill", cx, -3.4, cx + 5, 0, cx, 3.4)
  end
  -- le fauci: due mascelle che si aprono, coi denti
  local jx = h - 28
  for side = -1, 1, 2 do
    local tip = side * (2 + 5.5 * open)
    set(p.gatorDark)
    G.polygon("fill", jx - 2, side * 8, jx - 2, 0, h - 1, tip - side * 1, h - 1, tip + side * 3)
    set(p.gator)
    G.polygon("fill", jx, side * 6.6, jx, side * 1.5, h - 3, tip, h - 3, tip + side * 1.8)
    set(C.stoneLight)
    for k = 1, 3 do
      local q = k / 3.6
      local tx, ty = jx + (h - 3 - jx) * q, tip * q * 0.92
      G.polygon("fill", tx - 1.8, ty, tx + 1.8, ty, tx, ty - side * 2.8)
    end
  end
  set(C.stoneLight)
  G.circle("fill", jx - 1, -5.4, 2.5, 12)
  G.circle("fill", jx - 1, 5.4, 2.5, 12)
  set(C.stoneDark)
  G.ellipse("fill", jx - 0.4, -5.4, 0.9, 1.9, 10)
  G.ellipse("fill", jx - 0.4, 5.4, 0.9, 1.9, 10)
  G.pop()
end

-- ---------------------------------------------------------
-- La strada: ogni veicolo guarda a destra; face = -1 lo gira
-- ---------------------------------------------------------
local function wheels(xs, h, p)
  set(p.tyre)
  for _, x in ipairs(xs) do
    G.rectangle("fill", x - 3.5, -h / 2 - 1.2, 7, 3.4, 1.2)
    G.rectangle("fill", x - 3.5, h / 2 - 2.2, 7, 3.4, 1.2)
  end
end

local function lights(front, back, h, p)
  set({ 1, 0.95, 0.75 })
  G.rectangle("fill", front - 2, -h / 2 + 1.5, 2.4, 3.4, 1)
  G.rectangle("fill", front - 2, h / 2 - 4.9, 2.4, 3.4, 1)
  set(C.cardRed)
  G.rectangle("fill", back, -h / 2 + 1.5, 1.8, 3.4, 0.8)
  G.rectangle("fill", back, h / 2 - 4.9, 1.8, 3.4, 0.8)
end

local function shell(x, w, h, r, color)
  set(mix(color, BLACK, 0.35))
  G.rectangle("fill", x, -h / 2, w, h, r)
  set(color)
  G.rectangle("fill", x + 0.8, -h / 2 + 0.8, w - 1.6, h - 2.6, r)
end

local CARS = {
  car = function(h, c, p)
    wheels({ -h + 8, h - 8 }, 17, p)
    shell(-h, 2 * h, 16, 5, c)
    set(p.glass)
    G.rectangle("fill", -h + 7, -6, 2 * h - 16, 12, 3)
    shell(-h + 11, 2 * h - 24, 11, 2.5, mix(c, WHITE, 0.25))
    lights(h, -h, 16, p)
  end,
  racer = function(h, c, p)
    wheels({ -h + 7, h - 9 }, 18, p)
    set(mix(c, BLACK, 0.35))
    G.polygon("fill", -h + 1, -7.5, h - 9, -6.5, h, -2.5, h, 2.5, h - 9, 6.5, -h + 1, 7.5)
    set(c)
    G.polygon("fill", -h + 2, -6.3, h - 9, -5.4, h - 1.2, -2, h - 1.2, 2, h - 9, 4.6, -h + 2, 5.6)
    -- strisce, abitacolo, alettone
    set(p.glass)
    G.rectangle("fill", -h + 2, -2.4, 2 * h - 5, 1.5)
    G.rectangle("fill", -h + 2, 0.5, 2 * h - 5, 1.5)
    G.ellipse("fill", -1, -0.3, 7, 4.6, 20)
    set(WHITE, 0.35)
    G.ellipse("fill", 1.5, -2, 3, 1.2, 12)
    set(p.glass)
    G.rectangle("fill", -h, -8.5, 3.4, 17, 1)
    lights(h - 3, -h + 3, 13, p)
  end,
  van = function(h, c, p)
    wheels({ -h + 9, h - 10 }, 18, p)
    shell(-h, 2 * h, 17, 3, c)
    set(p.glass)
    G.polygon("fill", h - 13, -6.5, h - 7, -5.4, h - 7, 5.4, h - 13, 6.5)
    set(mix(c, WHITE, 0.4))
    G.rectangle("fill", -h + 4, -5.6, 2 * h - 20, 10.2, 1.5)
    set(mix(c, BLACK, 0.25))
    G.setLineWidth(1)
    for k = 0, 2 do G.line(-h + 9 + k * 7, -5.6, -h + 9 + k * 7, 4.6) end
    lights(h, -h, 17, p)
  end,
  tractor = function(h, c, p)
    -- ruote grandi dietro, piccole davanti
    set(p.tyre)
    G.rectangle("fill", -h, -10.5, 15, 6, 2)
    G.rectangle("fill", -h, 4.5, 15, 6, 2)
    G.rectangle("fill", h - 10, -8, 8, 4, 1.5)
    G.rectangle("fill", h - 10, 4, 8, 4, 1.5)
    set(mix(p.tyre, WHITE, 0.35))
    for k = 0, 3 do
      G.rectangle("fill", -h + 1.5 + k * 3.6, -10.5, 1.2, 6)
      G.rectangle("fill", -h + 1.5 + k * 3.6, 4.5, 1.2, 6)
    end
    shell(-h + 3, 2 * h - 4, 9, 2, c)
    set(p.glass)
    G.rectangle("fill", -h + 5, -5.5, 11, 11, 2)
    set(mix(c, WHITE, 0.45))
    G.rectangle("fill", -h + 7, -3.8, 7, 7.6, 1.5)
    set(p.tyre)
    G.circle("fill", h - 9, -1.5, 1.8, 10)
  end,
  truck = function(h, c, p)
    wheels({ -h + 9, -h + 19, h - 28, h - 9 }, 18, p)
    set(p.tyre)
    G.rectangle("fill", h - 24, -3, 8, 6)
    shell(-h, 2 * h - 22, 18, 2, c)
    set(mix(c, BLACK, 0.18))
    for k = 1, 5 do G.rectangle("fill", -h + k * (2 * h - 24) / 6, -7.6, 1.4, 14.4) end
    set(C.accent)                           -- la fascia sul rimorchio
    G.rectangle("fill", -h + 1, -1.6, 2 * h - 24, 2.4)
    shell(h - 18, 18, 16, 3.5, mix(c, BLACK, 0.45))
    set(p.glass)
    G.rectangle("fill", h - 7.5, -6, 3.5, 12, 1.5)
    lights(h, -h, 17, p)
  end,
  bus = function(h, c, p)
    wheels({ -h + 13, h - 14 }, 18, p)
    shell(-h, 2 * h, 18, 3.5, c)
    set(p.glass)
    G.rectangle("fill", h - 6.5, -6.5, 3.5, 13, 1.2)
    set(mix(c, WHITE, 0.45))
    G.rectangle("fill", -h + 4, -5, 2 * h - 15, 9, 2)
    set(mix(c, BLACK, 0.4))
    G.rectangle("fill", -h + 10, -3, 13, 5, 1)
    G.rectangle("fill", h - 30, -3, 13, 5, 1)
    lights(h, -h, 18, p)
  end,
}

local function vehicle(kind, x, y, w, face)
  local p = P()
  G.push()
  G.translate(x + w / 2, y)
  set(BLACK, 0.28)
  G.rectangle("fill", -w / 2 + 1, -6, w, 17, 4)
  G.scale(face, 1)
  CARS[kind](w / 2, p.cars[kind], p)
  G.pop()
end

-- Un oggetto della corsia, in pixel (x = bordo sinistro)
function M.item(it, x, row, v, t, depth, index)
  local y = (row - 0.5) * CELL
  local w = it.len * CELL
  local face = v > 0 and 1 or -1
  local seed = row * 7 + index * 3
  if it.kind == "log" then
    log(x, y, w, seed, t)
  elseif it.kind == "turtle" then
    for k = 1, it.len do turtle(x + (k - 0.5) * CELL, y, face, seed + k * 0.6, t, depth) end
  elseif it.kind == "gator" then
    gator(x, y, w, face, t)
  else
    vehicle(it.kind, x, y, w, face)
  end
end

return M
