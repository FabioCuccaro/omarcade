-- =========================================================
-- games/delve/draw.lua – i disegni di DELVE
-- Forme lisce in "unità": ogni figura sta in un quadrato 16 x 16 con
-- (0, 0) al centro, e si ingrandisce alla misura della casella.
-- Ogni nemico ha una SAGOMA sua: in LIGHT e DARK sono tutti grigi e si
-- riconoscono da quella; in PAPER e TABLE hanno anche una tinta.
-- L'eroe è l'unico color "accent", in tutti i temi.
-- =========================================================
local Ui    = require("core.ui")
local Theme = require("core.theme")

local M = {}
local g = love.graphics

-- ---------------------------------------------------------
-- I colori del dungeon: nomi di Ui.C diversi per tema, perché "muro
-- pieno, pavimento illuminato" si dice in modo diverso su bianco e nero
-- ---------------------------------------------------------
local ROLES = {
  light = { wall = "mid",    edge = "dark",   floor = "white",    dot = "line",  foe = "ink" },
  dark  = { wall = "square", edge = "absent", floor = "cardBack", dot = "line",  foe = "ink" },
  paper = { wall = "square", edge = "dark",   floor = "white",    dot = "line",  foe = "ink" },
  table = { wall = "sunken", edge = "body",   floor = "white",    dot = "line",  foe = "ink" },
}
local HUES = {
  paper = { rat = "orange", bat = "purple", slime = "green", goblin = "teal", archer = "blue", ogre = "purple", ghost = "blue" },
  table = { rat = "orange", bat = "purple", slime = "green", goblin = "teal", archer = "blue", ogre = "red", ghost = "blue" },
}
local function role(name) return Ui.C[(ROLES[Theme.name] or ROLES.light)[name]] end
function M.foeColor(kind)
  if Theme.classic then return Theme.hue(HUES[Theme.name][kind]) end
  return role("foe")
end

local function set(c, a) g.setColor(c[1], c[2], c[3], (c[4] or 1) * (a or 1)) end

-- ---------------------------------------------------------
-- Le caselle (x, y = angolo in alto a sinistra, c = lato)
-- a = 1 in vista, meno se è solo un ricordo
-- ---------------------------------------------------------
function M.floor(x, y, c, a)
  set(role("floor"), a)
  g.rectangle("fill", x, y, c, c)
  set(role("dot"), a * 0.7)
  g.circle("fill", x + c / 2, y + c / 2, math.max(0.8, c / 26), 8)
end

-- front = sotto c'è pavimento: si vede il fianco del muro, più scuro
function M.wall(x, y, c, a, front)
  set(role("wall"), a)
  g.rectangle("fill", x, y, c, c)
  if front then
    set(role("edge"), a)
    g.rectangle("fill", x, y + c * 0.68, c, c * 0.32)
  end
end

function M.door(x, y, c, a, open, across)
  M.floor(x, y, c, a)
  set(Ui.C.dark, a)
  local t = c * 0.24
  if across then              -- il corridoio va in orizzontale: porta verticale
    if open then g.rectangle("fill", x + c / 2 - t / 2, y, t, c * 0.2); g.rectangle("fill", x + c / 2 - t / 2, y + c * 0.8, t, c * 0.2)
    else g.rectangle("fill", x + c / 2 - t / 2, y, t, c, 2) end
  else
    if open then g.rectangle("fill", x, y + c / 2 - t / 2, c * 0.2, t); g.rectangle("fill", x + c * 0.8, y + c / 2 - t / 2, c * 0.2, t)
    else g.rectangle("fill", x, y + c / 2 - t / 2, c, t, 2) end
  end
end

function M.stairs(x, y, c, a)
  M.floor(x, y, c, a)
  for i = 0, 3 do
    set(Ui.C.ink, a * (0.25 + 0.25 * i))
    g.rectangle("fill", x + c * (0.12 + 0.19 * i), y + c * (0.14 + 0.1 * i), c * 0.19, c * (0.72 - 0.1 * i))
  end
end

-- La casella che sta per essere colpita
function M.danger(x, y, c)
  local k = 0.5 + 0.5 * math.sin(Ui.time * 9)
  set(Ui.C.mark, 0.16 + 0.14 * k)
  g.rectangle("fill", x, y, c, c)
  set(Ui.C.mark, 0.9)
  g.setLineWidth(1.5)
  g.rectangle("line", x + 1.5, y + 1.5, c - 3, c - 3, 2)
  g.setLineWidth(1)
end

-- ---------------------------------------------------------
-- Figure
-- ---------------------------------------------------------
local alpha = 1
local function eyes(x, y, gap, r)
  for _, s in ipairs({ -1, 1 }) do
    set(Ui.C.stoneLight, alpha)
    g.circle("fill", x + s * gap, y, r, 12)
    set(Ui.C.stoneDark, alpha)
    g.circle("fill", x + s * gap, y + r * 0.2, r * 0.5, 10)
  end
end

local FOES = {}
function FOES.rat(c, t)
  set(c, alpha)
  g.setLineWidth(1.2)
  g.line(4, 4, 6.5, 3, 7.4, 0.5 + math.sin(t * 6))         -- coda
  g.ellipse("fill", 0.5, 2.6, 5.4, 3.6, 24)
  g.circle("fill", -4, 1.4, 3, 18)
  g.circle("fill", -5.6, -1.8, 1.7, 12)
  g.circle("fill", -2.2, -1.9, 1.7, 12)
  g.circle("fill", -7, 2.2, 0.9, 8)
  eyes(-4.4, 0.8, 1.3, 0.95)
end
function FOES.bat(c, t)
  local w = math.sin(t * 14) * 2.4
  set(c, alpha)
  for _, s in ipairs({ -1, 1 }) do
    g.polygon("fill", s * 1, -1.5, s * 7.4, -3.6 - w, s * 6, 1 - w * 0.4)
    g.polygon("fill", s * 1, -1.5, s * 6, 1 - w * 0.4, s * 3.4, 2.2, s * 1, 3)
    g.polygon("fill", s * 0.4, -3, s * 2.8, -5.8, s * 2.8, -2)
  end
  g.circle("fill", 0, 0, 3.4, 20)
  eyes(0, -0.6, 1.4, 1.05)
end
function FOES.slime(c, t)
  local k = 1 + math.sin(t * 4) * 0.06
  set(c, alpha)
  g.arc("fill", "pie", 0, 5, 6.4 * k, math.pi, 2 * math.pi, 24)
  g.rectangle("fill", -6.4 * k, 4.4, 12.8 * k, 2.2, 1.1)
  g.circle("fill", 0, 0.6 / k, 4.4, 20)
  eyes(0, 1.4, 2, 1.25)
end
function FOES.goblin(c)
  set(c, alpha)
  g.polygon("fill", -3.4, -3.4, -8, -5.4, -3.8, 0)          -- orecchie
  g.polygon("fill", 3.4, -3.4, 8, -5.4, 3.8, 0)
  g.circle("fill", 0, -2.2, 4.3, 22)
  g.rectangle("fill", -3.6, 1.6, 7.2, 5.4, 1.8)
  g.setLineWidth(1.6)
  g.line(3, 4, 6.4, 0.6)                                      -- pugnale
  eyes(0, -2.4, 1.8, 1.2)
end
function FOES.archer(c)
  set(c, alpha)
  g.polygon("fill", 0, -8, 4.4, -1, 4.8, 7, -4.8, 7, -4.4, -1) -- cappuccio
  g.setLineWidth(1.3)
  g.arc("line", "open", 3.4, 1.4, 5, -1.25, 1.25, 16)
  g.line(5, -3.3, 5, 6.1)
  set(Ui.C.stoneDark, alpha)
  g.ellipse("fill", 0, -1.6, 2.9, 2.5, 18)
  eyes(0, -1.6, 1.25, 0.95)
end
function FOES.ogre(c)
  set(c, alpha)
  g.polygon("fill", -5, -4.6, -6.6, -8, -2.4, -6.4)           -- corna
  g.polygon("fill", 5, -4.6, 6.6, -8, 2.4, -6.4)
  g.rectangle("fill", -5.2, -7, 10.4, 8, 3)
  g.rectangle("fill", -7.6, -1, 15.2, 8.6, 3)
  eyes(0, -3.6, 2.2, 1.3)
  set(Ui.C.stoneLight, alpha)
  g.polygon("fill", -2.6, 0.6, -1.4, 0.6, -2, -1.4)           -- zanne
  g.polygon("fill", 2.6, 0.6, 1.4, 0.6, 2, -1.4)
end
function FOES.ghost(c, t)
  set(c, alpha * 0.85)
  g.circle("fill", 0, -1.8, 5.2, 24)
  g.rectangle("fill", -5.2, -1.8, 10.4, 6.4)
  for i = -1, 1 do g.circle("fill", i * 3.47, 4.6 + math.sin(t * 5 + i * 2) * 0.6, 1.75, 12) end
  eyes(0, -1.6, 2, 1.4)
end

-- opt: asleep, frozen, hp, max, aim, a (trasparenza)
function M.foe(kind, cx, cy, size, opt)
  opt = opt or {}
  alpha = opt.a or 1
  g.push()
  g.translate(cx, cy)
  g.scale(size / 16)
  FOES[kind](M.foeColor(kind), (opt.asleep or opt.frozen) and 0 or Ui.time + (opt.phase or 0))
  g.setLineWidth(1)
  if opt.frozen then                -- un blocco di ghiaccio attorno
    set(Ui.C.panel, 0.55)
    g.rectangle("fill", -8, -8, 16, 16, 2)
    set(Ui.C.ink, 0.8)
    g.rectangle("line", -7.5, -7.5, 15, 15, 2)
  end
  if opt.asleep then                -- "z z"
    local k = (Ui.time * 0.6 + (opt.phase or 0)) % 1
    set(Ui.C.ink, 1 - k)
    g.setLineWidth(0.9)
    local x, y = 3.4 + k * 1.5, -5 - k * 3
    g.line(x, y, x + 2.6, y, x, y + 2.6, x + 2.6, y + 2.6)
    g.setLineWidth(1)
  end
  if opt.hp and opt.hp < opt.max then
    set(Ui.C.panel)
    g.rectangle("fill", -6.6, 6.2, 13.2, 2.4, 1)
    set(Ui.C.mark)
    g.rectangle("fill", -6, 6.8, 12 * opt.hp / opt.max, 1.2, 0.6)
  end
  g.pop()
  alpha = 1
end

local FACE = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
-- L'eroe: mantello color accent, elmo con la fessura, spada nella mano
function M.hero(cx, cy, size, dir, a)
  local d = FACE[dir or 3]
  local side = d[1] ~= 0 and d[1] or 1
  a = a or 1
  g.push()
  g.translate(cx, cy)
  g.scale(size / 16)
  set(Ui.C.dark, a)
  g.setLineWidth(1.7)
  g.line(side * 5, 3.6, side * 7, -4.6)                       -- lama
  g.line(side * 3.8, 1.8, side * 7, 2.6)                      -- elsa
  g.setLineWidth(1)
  set(Ui.C.accent, a)
  g.polygon("fill", -3.4, -1, 3.4, -1, 5.6, 7.2, -5.6, 7.2)
  g.circle("fill", 0, -2.8, 4.7, 24)
  set(Ui.C.stoneDark, a)
  g.rectangle("fill", d[1] * 1.4 - 3.2, -4 + d[2] * 0.7, 6.4, 2.6, 1.2)
  set(Ui.C.stoneLight, a)
  g.circle("fill", d[1] * 2 - 1.3, -2.7 + d[2] * 0.7, 0.8, 10)
  g.circle("fill", d[1] * 2 + 1.3, -2.7 + d[2] * 0.7, 0.8, 10)
  g.pop()
end

-- ---------------------------------------------------------
-- Oggetti
-- ---------------------------------------------------------
local ITEMS = {}
function ITEMS.potion(ink, hot)
  set(ink); g.rectangle("fill", -1.6, -6.6, 3.2, 4, 0.6); g.rectangle("fill", -2.6, -7, 5.2, 1.6, 0.8)
  g.circle("fill", 0, 1.6, 4.9, 24)
  set(hot); g.arc("fill", "closed", 0, 1.6, 3.6, 0, math.pi, 18)
end
function ITEMS.fire(ink, hot)
  set(hot); g.circle("fill", 0, 2.4, 4.4, 24)
  g.polygon("fill", -4.2, 1.2, -1, -7, 1.6, -2.4); g.polygon("fill", 4.2, 1.2, 3.4, -4.4, -0.6, -2)
  set(Ui.C.white); g.circle("fill", 0, 3.8, 2, 14)
end
function ITEMS.freeze(ink)
  set(ink); g.setLineWidth(1.4)
  for k = 0, 2 do
    local x, y = math.cos(k * math.pi / 3 + math.pi / 2) * 6.4, math.sin(k * math.pi / 3 + math.pi / 2) * 6.4
    g.line(-x, -y, x, y)
  end
  g.circle("line", 0, 0, 2.8, 6)
end
function ITEMS.blink(ink, hot)
  set(ink); g.setLineWidth(1.6); g.arc("line", "open", 0, 0, 5.4, 0.5, 5.2, 24)
  set(hot); g.circle("fill", 0, 0, 2.1, 14); g.polygon("fill", 7.4, -1.6, 2.4, -2.6, 5.6, -6.2)
end
function ITEMS.knife(ink)
  set(ink); g.polygon("fill", 6.6, -6.6, 1.8, 0.8, -0.8, -1.8)
  g.setLineWidth(2.2); g.line(-0.6, 0.6, -5.4, 5.4)
end
function ITEMS.sword(ink, hot)
  set(ink); g.polygon("fill", 6.8, -6.8, 5.8, -3, -1, 3.6, -3.6, 1, 3, -5.8)
  set(hot); g.setLineWidth(2); g.line(-5, 0.4, -0.4, 5); g.line(-3, 3, -6.2, 6.2)
end
function ITEMS.shield(ink, hot)
  set(ink); g.polygon("fill", -5.6, -6, 5.6, -6, 5.6, 0.6, 3.4, 4.4, 0, 7, -3.4, 4.4, -5.6, 0.6)
  set(hot); g.rectangle("fill", -1, -4.4, 2, 9); g.rectangle("fill", -4, -2.4, 8, 2)
end
function ITEMS.gold(ink, hot)
  for _, p in ipairs({ { -2.6, 3 }, { 2.8, 3.2 }, { 0, -1.6 } }) do
    set(ink); g.circle("fill", p[1], p[2], 3.2, 18)
    set(hot); g.circle("fill", p[1], p[2], 2.2, 16)
  end
end
function ITEMS.amulet(ink, hot)
  set(ink); g.setLineWidth(1.3); g.arc("line", "open", 0, -3.4, 4.6, math.pi * 0.85, math.pi * 2.15, 20)
  g.circle("fill", 0, 2.4, 4.8, 24)
  set(hot); g.polygon("fill", 0, -1.2, 3, 2.4, 0, 6, -3, 2.4)
end

function M.item(kind, cx, cy, size, ink)
  g.push()
  g.translate(cx, cy)
  g.scale(size / 16)
  ITEMS[kind](ink or Ui.C.ink, ink or Ui.C.accent)
  g.setLineWidth(1)
  g.pop()
end

return M
