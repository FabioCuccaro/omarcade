-- =========================================================
-- games/haunt/sprites.lua – i disegni di Haunt
-- Tutto è disegnato con forme lisce (non a punti): così resta nitido
-- a ogni misura, dal telefono al 4K.
--
-- Ogni fantasma ha una SAGOMA sua, così si riconosce anche in LIGHT e
-- DARK, dove ci sono solo grigi:
--   HUNTER corna · SLY cappuccio a punta · TWIN due ciuffi ·
--   GUARD tondo, con un occhio solo
-- La sagoma è un poligono: il profilo della testa (HEADS) e l'orlo in
-- basso, che ondeggia. Il poligono si calcola una volta per ogni
-- fotogramma dell'onda e poi si riusa.
-- Tu sei un piccolo robot con una torcia, sempre color "accent".
-- =========================================================

local Ui    = require("core.ui")
local Theme = require("core.theme")

local M = {}

-- ---------------------------------------------------------
-- Colori: grigi in LIGHT e DARK; nei temi classici una tinta a testa
-- (mai quella del robot: rosso in PAPER, oro in TABLE)
-- ---------------------------------------------------------
local GREYS = { hunter = "ink", sly = "mid", twin = "dark", guard = "ink" }
local HUES = {
  paper = { hunter = "purple", sly = "teal", twin = "orange", guard = "blue" },
  table = { hunter = "red", sly = "teal", twin = "purple", guard = "blue" },
}
function M.color(id)
  local hues = HUES[Theme.name]
  if Theme.classic and hues then return Theme.hue(hues[id]) end
  return Ui.C[GREYS[id]]
end

-- ---------------------------------------------------------
-- Le sagome. Misure in "unità": un fantasma sta in 14 x 14, con
-- (0, 0) al centro. HEADS va da sinistra a destra, passando in alto.
-- ---------------------------------------------------------
-- Un pezzo di arco (gradi: 180 = sinistra, 270 = in alto, 360 = destra)
local function arc(points, cx, cy, rx, ry, from, to)
  local steps = 10
  for i = 0, steps do
    local a = math.rad(from + (to - from) * i / steps)
    points[#points + 1] = cx + math.cos(a) * rx
    points[#points + 1] = cy + math.sin(a) * ry
  end
end

local HEADS = {
  hunter = function(p)
    for _, v in ipairs({ -6.2, 0, -6.4, -7, -5.6, -7, -3, -4.6 }) do p[#p + 1] = v end
    arc(p, 0, -3.4, 3, 1.6, 215, 325)
    for _, v in ipairs({ 3, -4.6, 5.6, -7, 6.4, -7, 6.2, 0 }) do p[#p + 1] = v end
  end,
  sly = function(p)
    -- due fianchi curvi che salgono verso una punta un po' piegata
    for _, v in ipairs({ -6, 2, -5.7, -0.6, -4.7, -3, -3, -5, -1, -6.4, 1.2, -7.4, 1.9, -7.2,
                         1.7, -6.2, 3.2, -4.8, 4.8, -2.8, 5.7, -0.5, 6, 2 }) do p[#p + 1] = v end
  end,
  twin = function(p)
    p[#p + 1], p[#p + 2] = -5.8, 0
    arc(p, -3.1, -4.2, 2.7, 2.7, 180, 335)
    p[#p + 1], p[#p + 2] = 0, -3.9
    arc(p, 3.1, -4.2, 2.7, 2.7, 205, 360)
    p[#p + 1], p[#p + 2] = 5.8, 0
  end,
  guard = function(p) arc(p, 0, 0, 6.8, 6.8, 180, 360) end,
}

local FRAMES = 12
local shapes = {}      -- shapes[id][frame] = { line = {x, y, ...}, tris = {...} }

local function shape(id, frame)
  shapes[id] = shapes[id] or {}
  if shapes[id][frame] then return shapes[id][frame] end
  local p = {}
  HEADS[id](p)
  -- l'orlo, da destra a sinistra: tre onde che scorrono
  local half = p[#p - 1]
  local steps = 18
  for i = 0, steps do
    local k = i / steps
    p[#p + 1] = half - 2 * half * k
    p[#p + 1] = 5.6 + 1.2 * math.sin((k * 3 + frame / FRAMES) * 2 * math.pi)
  end
  local s = { line = p, tris = love.math.triangulate(p) }
  shapes[id][frame] = s
  return s
end

-- Riempie la sagoma; la linea attorno, dello stesso colore, ammorbidisce
-- il bordo (LÖVE sfuma le linee, non i poligoni)
local function body(id, frame, fill, edge, width)
  local s = shape(id, frame)
  love.graphics.setColor(fill)
  for _, t in ipairs(s.tris) do love.graphics.polygon("fill", t) end
  love.graphics.setColor(edge or fill)
  love.graphics.setLineWidth(width or 0.5)
  love.graphics.setLineJoin("bevel")
  love.graphics.polygon("line", s.line)
  love.graphics.setLineJoin("miter")
end

local LOOK = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }

local function eyes(id, face)
  local d = LOOK[face] or LOOK.left
  local r = id == "guard" and 2.9 or 1.95
  for _, ox in ipairs(id == "guard" and { 0 } or { -2.6, 2.6 }) do
    local ex, ey = ox + d[1] * 0.5, -0.6 + d[2] * 0.5
    -- un filo scuro attorno: gli occhi si vedono su ogni colore
    love.graphics.setColor(Ui.C.stoneDark)
    love.graphics.circle("fill", ex, ey, r + 0.45, 20)
    love.graphics.setColor(Ui.C.stoneLight)
    love.graphics.circle("fill", ex, ey, r, 20)
    love.graphics.setColor(Ui.C.stoneDark)
    love.graphics.circle("fill", ex + d[1] * r * 0.42, ey + d[2] * r * 0.42, r * 0.52, 16)
  end
end

-- ---------------------------------------------------------
-- Un fantasma centrato in (cx, cy), largo circa "size".
-- look: nil = normale, "scared", "warn" (sta per passare), "eyes"
-- back = colore dello sfondo, per la versione spaventata (vuota)
-- ---------------------------------------------------------
function M.ghost(id, cx, cy, size, face, look, back)
  local frame = math.floor(Ui.time * 14) % FRAMES
  love.graphics.push()
  love.graphics.translate(cx, cy)
  love.graphics.scale(size / 14)
  if look == "eyes" then
    eyes(id, face)
  elseif look then
    -- Spaventato: solo il contorno, occhi piccoli e bocca a zigzag
    local line = look == "warn" and Ui.C.accent or Ui.C.ink
    body(id, frame, back or Ui.C.panel, line, 1.2)
    love.graphics.circle("fill", -2.3, -1, 0.95, 12)
    love.graphics.circle("fill", 2.3, -1, 0.95, 12)
    love.graphics.setLineWidth(0.9)
    love.graphics.line(-3.4, 3, -1.7, 1.9, 0, 3, 1.7, 1.9, 3.4, 3)
  else
    body(id, frame, M.color(id))
    eyes(id, face)
  end
  love.graphics.setLineWidth(1)
  love.graphics.pop()
end

-- ---------------------------------------------------------
-- Il robot con la torcia, centrato in (cx, cy), largo "size".
-- ---------------------------------------------------------
function M.robot(cx, cy, size, face, alpha)
  local d = LOOK[face] or LOOK.left
  local a = alpha or 1
  love.graphics.push()
  love.graphics.translate(cx, cy)
  love.graphics.scale(size / 14)
  -- piedini e antenna, scuri come la visiera
  love.graphics.setColor(Ui.alpha(Ui.C.dark, a))
  love.graphics.rectangle("fill", -4.6, 4.6, 3.4, 2.4, 1)
  love.graphics.rectangle("fill", 1.2, 4.6, 3.4, 2.4, 1)
  love.graphics.rectangle("fill", -0.5, -7.4, 1, 2.6)
  -- corpo
  love.graphics.setColor(Ui.alpha(Ui.C.accent, a))
  love.graphics.circle("fill", 0, -7.4, 1.15, 12)
  love.graphics.rectangle("fill", -6, -5.6, 12, 11.2, 3.6, 3.6)
  -- visiera, spostata verso dove va, con due occhi luminosi
  local vx, vy = d[1] * 1.5, -0.6 + d[2] * 1.5
  love.graphics.setColor(Ui.alpha(Ui.C.stoneDark, a))
  love.graphics.rectangle("fill", vx - 4.1, vy - 2.3, 8.2, 4.6, 2.1, 2.1)
  love.graphics.setColor(Ui.alpha(Ui.C.stoneLight, a))
  love.graphics.circle("fill", vx - 1.8 + d[1] * 0.4, vy, 1.05, 12)
  love.graphics.circle("fill", vx + 1.8 + d[1] * 0.4, vy, 1.05, 12)
  love.graphics.pop()
end

-- ---------------------------------------------------------
-- La luce: sfuma dal centro verso il bordo. Una "mesh" è un ventaglio
-- di triangoli con un colore per vertice: pieno al centro, trasparente
-- fuori. Se ne fanno due (raggio 1) e si ingrandiscono.
-- ---------------------------------------------------------
local function fan(from, to, steps)
  local v = { { 0, 0, 0, 0, 1, 1, 1, 1 } }
  for i = 0, steps do
    local a = from + (to - from) * i / steps
    v[#v + 1] = { math.cos(a), math.sin(a), 0, 0, 1, 1, 1, 0 }
  end
  return love.graphics.newMesh(v, "fan", "static")
end
local halo, cone
local ANGLE = { right = 0, down = math.pi / 2, left = math.pi, up = -math.pi / 2 }

function M.halo(cx, cy, r, alpha)
  halo = halo or fan(0, 2 * math.pi, 40)
  love.graphics.setColor(Ui.alpha(Ui.C.trail, alpha))
  love.graphics.draw(halo, cx, cy, 0, r)
end

-- Il fascio della torcia: un cono davanti al robot
function M.beam(cx, cy, len, face, alpha)
  cone = cone or fan(-0.42, 0.42, 10)
  love.graphics.setColor(Ui.alpha(Ui.C.trail, alpha))
  love.graphics.draw(cone, cx, cy, ANGLE[face] or 0, len)
end

-- ---------------------------------------------------------
-- Gli oggetti da raccogliere
-- ---------------------------------------------------------
-- Scintilla: una stellina a quattro punte; k = 0..1 quanto brilla.
-- Due rombi sottili incrociati: LÖVE riempie bene solo i poligoni convessi
function M.spark(cx, cy, k)
  local r, q = 2.3 + 0.7 * k, 1.15
  love.graphics.polygon("fill", cx - r, cy, cx, cy - q, cx + r, cy, cx, cy + q)
  love.graphics.polygon("fill", cx, cy - r, cx + q, cy, cx, cy + r, cx - q, cy)
end

-- Batteria: corpo, polo in alto e un fulmine
function M.battery(cx, cy, k)
  love.graphics.push()
  love.graphics.translate(cx, cy)
  love.graphics.scale(k)
  love.graphics.setColor(Ui.C.dark)
  love.graphics.rectangle("fill", -1.8, -6.4, 3.6, 2.4, 0.8)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", -4, -4.8, 8, 11, 2, 2)
  love.graphics.setColor(Ui.C.stoneLight)
  love.graphics.polygon("fill", 0.9, -3.2, -2.2, 1.3, -0.2, 1.3)
  love.graphics.polygon("fill", -0.9, 4.6, 2.2, 0.1, 0.2, 0.1)
  love.graphics.pop()
end

-- Gemma sfaccettata
function M.gem(cx, cy, r)
  local function quad(color, ...)
    love.graphics.setColor(color)
    local p = { ... }
    for i = 1, #p, 2 do p[i], p[i + 1] = cx + p[i] * r, cy + p[i + 1] * r end
    love.graphics.polygon("fill", p)
  end
  quad(Ui.C.ink, -1, -0.25, -0.55, -0.85, 0.55, -0.85, 1, -0.25, 0, 1)
  quad(Ui.C.accent, -0.78, -0.17, -0.38, -0.17, -0.12, 0.6)
  quad(Ui.C.trail, -0.28, -0.17, 0.28, -0.17, 0, 0.72)
  quad(Ui.C.accent, 0.78, -0.17, 0.38, -0.17, 0.12, 0.6)
  quad(Ui.C.trail, -0.5, -0.7, 0.5, -0.7, 0.62, -0.35, -0.62, -0.35)
end

return M
