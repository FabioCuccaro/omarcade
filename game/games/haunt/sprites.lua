-- =========================================================
-- games/haunt/sprites.lua – i disegni di Haunt
-- I fantasmi sono sprite a punti 11x11 ("#" = punto acceso), con due
-- fotogrammi per l'orlo che ondeggia. Ognuno ha una SAGOMA sua, così
-- si riconosce anche in LIGHT e DARK, dove ci sono solo grigi:
--   HUNTER corna · SLY cappuccio a punta · TWIN testa quadrata con
--   un ciuffo diviso in due · GUARD tondo, con un occhio solo
-- Tu sei un piccolo robot con una torcia, sempre color "accent".
-- =========================================================

local Ui    = require("core.ui")
local Theme = require("core.theme")

local M = {}

local HEADS = {
  hunter = {
    "##.......##",
    "###.....###",
    "###########",
    "###########",
    "###########",
    "###########",
    "###########",
    "###########",
    "###########",
  },
  sly = {
    ".....#.....",
    "....###....",
    "...#####...",
    "..#######..",
    ".#########.",
    ".#########.",
    ".#########.",
    ".#########.",
    "###########",
  },
  twin = {
    ".##.....##.",
    ".####.####.",
    ".#########.",
    ".#########.",
    ".#########.",
    ".#########.",
    ".#########.",
    ".#########.",
    ".#########.",
  },
  guard = {
    "...#####...",
    "..#######..",
    ".#########.",
    "###########",
    "###########",
    "###########",
    "###########",
    "###########",
    "###########",
  },
}
local HEMS = {
  { "###########", "##..###..##" },
  { "###########", ".###...###." },
}
M.SIZE = 11

-- Il colore di ogni fantasma. Nei temi classici una tinta a testa
-- (mai quella del robot: rosso in PAPER, oro in TABLE).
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

local function rows(id, frame)
  local out = {}
  for i, r in ipairs(HEADS[id]) do out[i] = r end
  out[10], out[11] = HEMS[frame][1], HEMS[frame][2]
  return out
end
local SPRITES = {}
for id in pairs(HEADS) do SPRITES[id] = { rows(id, 1), rows(id, 2) } end

-- Una riga di punti accesi = un rettangolo solo: niente fessure
local function blit(sprite, x, y, px)
  for r, line in ipairs(sprite) do
    local from = nil
    for c = 1, #line + 1 do
      local on = line:byte(c) == 35   -- "#"
      if on and not from then from = c end
      if not on and from then
        love.graphics.rectangle("fill", x + (from - 1) * px, y + (r - 1) * px, (c - from) * px, px)
        from = nil
      end
    end
  end
end

local LOOK = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }

-- Gli occhi: bianchi con la pupilla che guarda dove va il fantasma
local function eyes(id, cx, cy, px, face)
  local d = LOOK[face] or LOOK.left
  local spots = id == "guard" and { 0 } or { -2.2, 2.2 }
  local r = id == "guard" and 2.3 or 1.5
  for _, ox in ipairs(spots) do
    local ex, ey = cx + ox * px, cy - 0.4 * px
    love.graphics.setColor(Ui.C.stoneLight)
    love.graphics.circle("fill", ex, ey, r * px)
    love.graphics.setColor(Ui.C.stoneDark)
    love.graphics.circle("fill", ex + d[1] * 0.7 * px, ey + d[2] * 0.7 * px, r * 0.55 * px)
  end
end

-- ---------------------------------------------------------
-- Un fantasma centrato in (cx, cy).
-- look: nil = normale, "scared", "warn" (sta per passare), "eyes"
-- back = colore dello sfondo, per la versione spaventata (vuota)
-- ---------------------------------------------------------
function M.ghost(id, cx, cy, px, face, look, back)
  local x, y = cx - M.SIZE * px / 2, cy - M.SIZE * px / 2
  local sprite = SPRITES[id][math.floor(Ui.time / 0.18) % 2 + 1]
  if look == "eyes" then
    -- un bordo scuro, se no gli occhi bianchi spariscono sul chiaro
    love.graphics.setColor(Ui.C.mid)
    for _, ox in ipairs(id == "guard" and { 0 } or { -2.2, 2.2 }) do
      love.graphics.circle("fill", cx + ox * px, cy - 0.4 * px, (id == "guard" and 3 or 2.2) * px)
    end
    eyes(id, cx, cy, px, face)
  elseif look then
    -- Spaventato: solo il contorno, due occhietti e la bocca a zigzag
    local line = look == "warn" and Ui.C.accent or Ui.C.ink
    love.graphics.setColor(line)
    blit(sprite, x, y, px)
    love.graphics.setColor(back or Ui.C.panel)
    local k = 0.74
    blit(sprite, cx - M.SIZE * px * k / 2, cy - M.SIZE * px * k / 2, px * k)
    love.graphics.setColor(line)
    love.graphics.rectangle("fill", cx - 2.5 * px, cy - 1.6 * px, 1.3 * px, 1.3 * px)
    love.graphics.rectangle("fill", cx + 1.2 * px, cy - 1.6 * px, 1.3 * px, 1.3 * px)
    for i = -2, 2 do
      love.graphics.rectangle("fill", cx + (i - 0.5) * px, cy + (i % 2 == 0 and 1.4 or 2.2) * px, px, px)
    end
  else
    love.graphics.setColor(M.color(id))
    blit(sprite, x, y, px)
    eyes(id, cx, cy, px, face)
  end
end

-- ---------------------------------------------------------
-- Il robot con la torcia, centrato in (cx, cy), largo "size".
-- ---------------------------------------------------------
function M.robot(cx, cy, size, face, alpha)
  local d = LOOK[face] or LOOK.left
  local h = size / 2
  love.graphics.setColor(Ui.alpha(Ui.C.accent, alpha or 1))
  love.graphics.rectangle("fill", cx - h, cy - h, size, size, size * 0.28)
  -- la visiera scura con due luci, spostata verso dove va
  local vx, vy = cx + d[1] * size * 0.14, cy + d[2] * size * 0.16
  local vw, vh = size * 0.62, size * 0.34
  love.graphics.setColor(Ui.alpha(Ui.C.stoneDark, alpha or 1))
  love.graphics.rectangle("fill", vx - vw / 2, vy - vh / 2, vw, vh, vh * 0.35)
  love.graphics.setColor(Ui.alpha(Ui.C.stoneLight, alpha or 1))
  local e = size * 0.13
  love.graphics.rectangle("fill", vx - size * 0.17 - e / 2, vy - e / 2, e, e)
  love.graphics.rectangle("fill", vx + size * 0.17 - e / 2, vy - e / 2, e, e)
end

-- Il fascio della torcia: un cono davanti al robot
function M.beam(cx, cy, len, face, alpha)
  local d = LOOK[face] or LOOK.left
  love.graphics.setColor(Ui.alpha(Ui.C.trail, alpha))
  local wide = len * 0.42
  local fx, fy = cx + d[1] * len, cy + d[2] * len
  love.graphics.polygon("fill", cx, cy, fx - d[2] * wide, fy - d[1] * wide, fx + d[2] * wide, fy + d[1] * wide)
end

function M.battery(cx, cy, k)
  local w, h = 7 * k, 9 * k
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", cx - w / 2, cy - h / 2 + k, w, h, 1.5 * k)
  love.graphics.rectangle("fill", cx - 1.5 * k, cy - h / 2 - k, 3 * k, 3 * k)
end

function M.gem(cx, cy, r)
  love.graphics.setColor(Ui.C.ink)
  love.graphics.polygon("fill", cx - r, cy - r * 0.25, cx - r * 0.5, cy - r * 0.8, cx + r * 0.5, cy - r * 0.8,
    cx + r, cy - r * 0.25, cx, cy + r)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.polygon("fill", cx - r * 0.45, cy - r * 0.2, cx + r * 0.45, cy - r * 0.2, cx, cy + r * 0.6)
end

return M
