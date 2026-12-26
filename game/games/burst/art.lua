-- =========================================================
-- games/burst/art.lua – i disegni di Burst (niente immagini)
--
-- Le bolle si distinguono in DUE modi insieme: il tono e il segno sopra
-- (anello, triangolo, quadrato, croce, rombo, due barre). Così si gioca
-- bene anche in LIGHT e DARK, dove ci sono solo grigi e arancioni, e lo
-- può fare chi confonde i colori. Nei temi classici ogni forma ha la
-- sua tinta.
--
-- Il volume di una bolla sono due sfumature sopra un disco pieno: un
-- velo scuro verso il bordo e un riflesso in alto a sinistra. Ogni
-- sfumatura è una "mesh", calcolata una volta e poi solo spostata.
-- =========================================================

local Theme = require("core.theme")
local Ui    = require("core.ui")
local S     = require("games.burst.settings")

local M = {}

local C = Ui.C
local G = love.graphics
local cos, sin, pi = math.cos, math.sin, math.pi

local function set(c, a) G.setColor(c[1], c[2], c[3], a or 1) end
local WHITE, BLACK = { 1, 1, 1 }, { 0, 0, 0 }

-- Forma -> colore: 1 anello, 2 triangolo, 3 quadrato, 4 croce, 5 rombo, 6 barre
local TONES = { "accent", "ink", "white", "mid", "trail", "dark" }
local HUES  = { "red", "blue", "yellow", "green", "purple" }
function M.color(k)
  if Theme.classic and HUES[k] then return Theme.hue(HUES[k]) end   -- la sesta resta neutra
  return C[TONES[k]]
end

-- Il segno sopra: scuro sulle bolle chiare, chiaro su quelle scure
local function markOn(c)
  return (0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3]) > 0.52 and C.stoneDark or C.stoneLight
end

-- ---------------------------------------------------------
-- Le sfumature
-- ---------------------------------------------------------
local shade, glow
local function meshes()
  if shade then return end
  -- velo: trasparente dentro, scuro sul bordo in basso a destra
  local v = {}
  for i = 0, 32 do
    local a = 2 * pi * i / 32
    local x, y = cos(a), sin(a)
    local dark = 0.16 + 0.24 * math.max(0, (x + y * 1.4) / 1.72)
    v[#v + 1] = { x * 0.55 - 0.12, y * 0.55 - 0.16, 0, 0, 1, 1, 1, 0 }
    v[#v + 1] = { x, y, 0, 0, 1, 1, 1, dark }
  end
  shade = G.newMesh(v, "strip", "static")
  -- bagliore: pieno al centro, trasparente fuori
  v = { { 0, 0, 0, 0, 1, 1, 1, 1 } }
  for i = 0, 28 do
    local a = 2 * pi * i / 28
    v[#v + 1] = { cos(a), sin(a), 0, 0, 1, 1, 1, 0 }
  end
  glow = G.newMesh(v, "fan", "static")
end

function M.glow(x, y, r, color, alpha)
  meshes()
  set(color, alpha)
  G.draw(glow, x, y, 0, r, r)
end

-- ---------------------------------------------------------
-- I sei segni, centrati in (0, 0), per una bolla di raggio 1
-- ---------------------------------------------------------
local MARKS = {
  function() G.setLineWidth(0.17); G.circle("line", 0, 0, 0.36, 24) end,
  function() G.polygon("fill", 0, -0.46, 0.45, 0.32, -0.45, 0.32) end,
  function() G.rectangle("fill", -0.33, -0.33, 0.66, 0.66, 0.08) end,
  function()
    G.rectangle("fill", -0.45, -0.13, 0.9, 0.26, 0.05)
    G.rectangle("fill", -0.13, -0.45, 0.26, 0.9, 0.05)
  end,
  function() G.polygon("fill", 0, -0.52, 0.4, 0, 0, 0.52, -0.4, 0) end,
  function()
    G.rectangle("fill", -0.42, -0.31, 0.84, 0.22, 0.05)
    G.rectangle("fill", -0.42, 0.09, 0.84, 0.22, 0.05)
  end,
}

local function bomb(x, y, r, t)
  M.glow(x, y, r * (1.5 + 0.12 * sin(t * 8)), C.accent, 0.5)
  set(C.stoneDark)
  G.circle("fill", x, y, r * 0.88, 32)
  set(C.stoneEdge, C.stoneEdge[4])
  G.setLineWidth(1)
  G.circle("line", x, y, r * 0.88, 32)
  G.setLineWidth(r * 0.14)
  set(C.accent)
  G.circle("line", x, y, r * 0.5, 24)
  for k = 0, 2 do
    local a = t * 1.5 + k * 2 * pi / 3
    G.line(x + cos(a) * r * 0.5, y + sin(a) * r * 0.5, x + cos(a) * r * 0.86, y + sin(a) * r * 0.86)
  end
  G.circle("fill", x, y, r * (0.2 + 0.06 * sin(t * 8)), 16)
  set(WHITE, 0.5)
  G.ellipse("fill", x - r * 0.4, y - r * 0.5, r * 0.2, r * 0.11, 12)
end

-- k = forma 1..6 o "bomb"; r = raggio; alpha facoltativa
function M.bubble(k, x, y, r, alpha)
  meshes()
  if k == "bomb" then bomb(x, y, r, Ui.time) return end
  local a = alpha or 1
  local c = M.color(k)
  r = r * 0.965                             -- un filo d'aria tra vicine
  set(c, a)
  G.circle("fill", x, y, r, 32)
  set(BLACK, a)
  G.draw(shade, x, y, 0, r, r)
  -- un contorno sottile: la bolla bianca si stacca dal fondo bianco
  set(Theme.dark and WHITE or BLACK, (Theme.dark and 0.22 or 0.38) * a)
  G.setLineWidth(1)
  G.circle("line", x, y, r - 0.3, 32)
  G.push()
  G.translate(x, y + r * 0.04)
  G.scale(r)
  set(markOn(c), 0.92 * a)
  MARKS[k]()
  G.pop()
  set(WHITE, 0.62 * a)
  G.push()
  G.translate(x - r * 0.42, y - r * 0.56)
  G.rotate(-0.6)
  G.ellipse("fill", 0, 0, r * 0.27, r * 0.13, 14)
  G.pop()
  set(WHITE, 0.16 * a)
  G.arc("line", "open", x, y, r * 0.78, 0.35, 1.25, 12)
end

-- ---------------------------------------------------------
-- La pressa: il soffitto che scende. h = quanto è scesa
-- ---------------------------------------------------------
function M.press(w, h)
  if h <= 0.5 then return end
  set(Theme.dark and C.square or C.dark)
  G.rectangle("fill", 0, 0, w, h)
  set(Theme.dark and BLACK or WHITE, 0.14)
  for k = 0, math.floor(w / 26) do
    G.polygon("fill", k * 26, 0, k * 26 + 9, 0, k * 26 + 9 - 7, h, k * 26 - 7, h)
  end
  set(C.ink)
  G.rectangle("fill", 0, h - 4, w, 4)
  -- i pistoni
  for _, x in ipairs({ w * 0.2, w * 0.8 }) do
    set(C.mid)
    G.rectangle("fill", x - 6, 0, 12, h - 4)
    set(WHITE, 0.3)
    G.rectangle("fill", x - 4, 0, 2.5, h - 4)
  end
end

-- ---------------------------------------------------------
-- Il lanciatore: una manopola con le tacche e la canna che gira
-- ---------------------------------------------------------
function M.gun(x, y, angle, kick)
  set(C.line)
  G.setLineWidth(1)
  for k = -8, 8 do
    local a = k * math.rad(10)
    local r1, r2 = 27, k % 4 == 0 and 34 or 30.5
    G.line(x + sin(a) * r1, y - cos(a) * r1, x + sin(a) * r2, y - cos(a) * r2)
  end
  G.push()
  G.translate(x, y)
  G.rotate(angle)
  -- la canna: due guance ai lati della bolla
  local back = kick * 5
  for side = -1, 1, 2 do
    set(C.dark)
    G.polygon("fill", side * 14.5, 10 + back, side * 21, 7 + back, side * 21, -14 + back, side * 14.5, -18 + back)
    set(C.accent)
    G.polygon("fill", side * 14.5, -14 + back, side * 21, -10 + back, side * 21, -14 + back, side * 14.5, -18 + back)
  end
  G.pop()
  set(C.dark)
  G.arc("fill", x, y + 4, 22, 0.25, pi - 0.25, 28)
end

return M
