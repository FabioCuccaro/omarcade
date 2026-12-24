-- =========================================================
-- games/drift/space.lua – lo sfondo di Drift: polvere, tre livelli di
-- stelle e un pianeta diverso a ogni ondata.
-- È solo atmosfera: colori appena staccati dal fondo, così rocce e
-- cristalli si leggono sempre. Le stelle scorrono al contrario della
-- navetta, le lontane meno delle vicine (parallasse): è quello che fa
-- sentire la velocità anche quando attorno non c'è nulla.
--
-- Il pianeta segue il tema: in LIGHT e DARK è fatto di puntini grandi e
-- piccoli, come una foto stampata (e come il display); nei classici è liscio.
-- =========================================================

local Theme = require("core.theme")
local Ui    = require("core.ui")
local S     = require("games.drift.settings")
local Art   = require("games.drift.art")

local M = {}

local G = love.graphics
local FW, FH = S.FIELD_W, S.FIELD_H   -- cambiano con M.setField
local TAU = 2 * math.pi
local cos, sin, sqrt, max, min = math.cos, math.sin, math.sqrt, math.max, math.min

-- ---------------------------------------------------------
-- Stelle: { x, y (0..1 del campo), raggio, livello (quanto scorre), fase }
-- ---------------------------------------------------------
local LAYERS = { { n = 60, r = 0.6, k = 0.03 }, { n = 28, r = 0.95, k = 0.08 }, { n = 9, r = 3.4, k = 0.15 } }
local stars = {}
do
  local gen = love.math.newRandomGenerator(42)
  for level, l in ipairs(LAYERS) do
    for _ = 1, l.n do
      stars[#stars + 1] = { gen:random(), gen:random(), l.r * (0.8 + 0.4 * gen:random()), level, gen:random() * TAU }
    end
  end
end

-- ---------------------------------------------------------
-- I pianeti: raggio, posto (0..1 del campo), luce, anello, crateri/fasce
-- ---------------------------------------------------------
local PLANETS = {
  { r = 74,  x = 0.80, y = 0.30, ring = true, bands = true },
  { r = 52,  x = 0.18, y = 0.72, craters = true },
  { r = 170, x = 0.86, y = 1.18, bands = true },
  { r = 60,  x = 0.24, y = 0.28, ring = true, craters = true },
  { r = 150, x = 0.06, y = -0.08, craters = true },
}
local SPOTS = { { -0.30, -0.20, 0.22 }, { 0.28, 0.15, 0.17 }, { -0.10, 0.42, 0.14 }, { 0.32, -0.42, 0.12 }, { -0.55, 0.22, 0.10 } }

-- Quanta luce c'è in un punto del disco (u, v tra -1 e 1), da 0 a 1
local function lightAt(p, u, v)
  local d = u * u + v * v
  if d > 1 then return 0 end
  local z = sqrt(1 - d)
  local lit = max(0, -0.62 * u - 0.55 * v + 0.56 * z)
  if p.bands then lit = lit * (0.80 + 0.20 * sin((v * 0.94 + u * 0.34) * 17 + 1.4 * sin(u * 3))) end
  if p.craters then
    for _, s in ipairs(SPOTS) do
      -- (bordo morbido: niente scalini)
      local k = max(0, min(1, (1.15 - sqrt((u - s[1]) ^ 2 + (v - s[2]) ^ 2) / s[3]) / 0.3))
      lit = lit * (1 - 0.45 * k)
    end
  end
  return lit
end

-- Quanto "inchiostro" serve lì: sul fondo scuro si disegna la luce,
-- su quello chiaro l'ombra (come in una stampa)
local function inkAt(p, u, v)
  if u * u + v * v > 1 then return 0 end
  local lit = lightAt(p, u, v)
  if Theme.dark then return lit end
  return 0.12 + 0.88 * (1 - min(1, lit * 1.05))
end

-- Una forma piena in più triangoli (vertici con la loro opacità)
local function quad(v, x1, y1, a1, x2, y2, a2, x3, y3, a3, x4, y4, a4)
  local function p(x, y, a) v[#v + 1] = { x, y, 0, 0, 1, 1, 1, a } end
  p(x1, y1, a1); p(x2, y2, a2); p(x3, y3, a3)
  p(x1, y1, a1); p(x3, y3, a3); p(x4, y4, a4)
end

-- L'anello, inclinato: davanti al pianeta nella metà bassa, dietro nell'altra
local TILT, FLAT = -0.38, 0.27
local function onRing(r, a)
  local x, y = cos(a) * r, sin(a) * r * FLAT
  return x * cos(TILT) - y * sin(TILT), x * sin(TILT) + y * cos(TILT)
end
local function ringShown(a, x, y, r) return sin(a) > 0 or x * x + y * y > r * r end

local function buildDots(p)
  local v = {}
  local step = 4.2
  local function dot(x, y, r)
    if r < 0.25 then return end
    for k = 0, 5 do
      local a, b = TAU * k / 6, TAU * (k + 1) / 6
      v[#v + 1] = { x, y }
      v[#v + 1] = { x + cos(a) * r, y + sin(a) * r }
      v[#v + 1] = { x + cos(b) * r, y + sin(b) * r }
    end
  end
  local n = math.ceil(p.r / step)
  for i = -n, n do
    for j = -math.ceil(n / 0.87), math.ceil(n / 0.87) do
      local x, y = (i + (j % 2) * 0.5) * step, j * step * 0.87
      dot(x, y, 2.0 * sqrt(inkAt(p, x / p.r, y / p.r)))
    end
  end
  if p.ring then
    for _, k in ipairs({ 1.34, 1.44, 1.54, 1.72, 1.82 }) do
      local count = math.floor(TAU * p.r * k / 4.6)
      for i = 1, count do
        local a = TAU * i / count
        local x, y = onRing(p.r * k, a)
        if ringShown(a, x, y, p.r) then dot(x, y, 0.95) end
      end
    end
  end
  return G.newMesh(v, "triangles", "static")
end

local function buildSmooth(p)
  local v = {}
  local rings, seg = 24, 96
  for i = 0, rings - 1 do
    for j = 0, seg - 1 do
      local r1, r2 = i / rings, (i + 1) / rings
      local a1, a2 = TAU * j / seg, TAU * (j + 1) / seg
      local function c(r, a)
        local x, y = cos(a) * r, sin(a) * r
        return x * p.r, y * p.r, 0.10 + 0.90 * inkAt(p, x * 0.999, y * 0.999)
      end
      local x1, y1, l1 = c(r1, a1)
      local x2, y2, l2 = c(r2, a1)
      local x3, y3, l3 = c(r2, a2)
      local x4, y4, l4 = c(r1, a2)
      quad(v, x1, y1, l1, x2, y2, l2, x3, y3, l3, x4, y4, l4)
    end
  end
  if p.ring then
    for _, k in ipairs({ { 1.30, 1.56, 0.75 }, { 1.62, 1.84, 0.5 } }) do
      for j = 0, 119 do
        local a1, a2 = TAU * j / 120, TAU * (j + 1) / 120
        local x1, y1 = onRing(p.r * k[1], a1)
        local x2, y2 = onRing(p.r * k[2], a1)
        local x3, y3 = onRing(p.r * k[2], a2)
        local x4, y4 = onRing(p.r * k[1], a2)
        if ringShown(a1, x1, y1, p.r) then
          quad(v, x1, y1, k[3], x2, y2, k[3], x3, y3, k[3], x4, y4, k[3])
        end
      end
    end
  end
  return G.newMesh(v, "triangles", "static")
end

local meshes = {}
local function planetMesh(i)
  local key = Theme.name .. i
  if not meshes[key] then meshes[key] = (Theme.classic and buildSmooth or buildDots)(PLANETS[i]) end
  return meshes[key]
end

function M.setField(w, h) FW, FH = w, h end

-- ---------------------------------------------------------
-- camX, camY: quanta strada ha fatto la navetta (senza bordi).
-- fade 0..1: il pianeta appare piano quando cambia l'ondata
-- ---------------------------------------------------------
function M.draw(wave, camX, camY, fade)
  local C = Ui.C
  -- polvere: poche macchie grandissime e leggere
  local dust = Theme.classic and C.mid or C.accent
  local strength = Theme.dark and 0.09 or 0.07
  Art.glow(FW * 0.22, FH * 0.30, 210, C.mid, strength)
  Art.glow(FW * 0.72, FH * 0.78, 230, dust, strength * 0.8)

  local i = (wave - 1) % #PLANETS + 1
  local p = PLANETS[i]
  -- il pianeta si muove pochissimo, e mai fuori posto
  local px = p.x * FW - 14 * sin(camX * 0.0012)
  local py = p.y * FH - 14 * sin(camY * 0.0012)
  local alpha = (Theme.name == "light" and 0.62 or Theme.name == "dark" and 0.75 or 0.50) * (fade or 1)
  G.setColor(C.line[1], C.line[2], C.line[3], alpha)
  G.draw(planetMesh(i), px, py)

  for _, s in ipairs(stars) do
    local l = LAYERS[s[4]]
    local x, y = (s[1] * FW - camX * l.k) % FW, (s[2] * FH - camY * l.k) % FH
    if s[4] == 3 then
      Art.sparkle(x, y, s[3] * (0.8 + 0.25 * sin(Ui.time * 1.5 + s[5])), C.mid, 0.55)
    else
      G.setColor(C.mid[1], C.mid[2], C.mid[3], s[4] == 1 and 0.40 or 0.60)
      G.circle("fill", x, y, s[3], 6)
    end
  end
end

return M
