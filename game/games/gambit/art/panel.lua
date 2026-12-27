-- =========================================================
-- games/gambit/art/panel.lua – la metà di sotto: la pietra scolpita,
-- la miccia del tempo, i pulsanti
-- =========================================================

local Kit = require("games.gambit.art.kit")
local Style = require("games.gambit.art.style")
local Pieces = require("games.gambit.art.pieces")
local g = love.graphics

local M = {}

M.CREAM, M.GOLD, M.RED = Kit.hex "FBF0D9", Kit.hex "F2B84B", Kit.hex "FF7A52"
local CREAM, GOLD = M.CREAM, M.GOLD
local DARK = Kit.hex "0A151A"

local stone, fret, plank
local FRET_W, FRET_H = 36, 18

function M.prepare()
  if stone then return 0 end
  local gen = love.math.newRandomGenerator(21)
  stone = Kit.bake(256, 256, 1, function()
    g.setColor(0.42, 0.42, 0.42)
    g.rectangle("fill", 0, 0, 256, 256)
    for _ = 1, 900 do
      local x, y, r, l = gen:random() * 256, gen:random() * 256, 1 + gen:random() ^ 3 * 16, gen:random()
      g.setColor(l, l, l, 0.05)
      for dx = -256, 256, 256 do for dy = -256, 256, 256 do g.ellipse("fill", x + dx, y + dy, r * 1.5, r) end end
    end
  end, true)
  stone.img:setWrap("repeat", "repeat")
  stone.quad = g.newQuad(0, 0, 1, 1, stone.img:getDimensions())
  -- la greca, un modulo che si ripete
  fret = Kit.bake(FRET_W, FRET_H, 3, function()
    g.setColor(0.12, 0.12, 0.12)
    g.rectangle("fill", 0, 0, FRET_W, FRET_H)
    g.setLineJoin("miter")
    g.setLineWidth(2.4)
    for pass = 1, 2 do
      local o = pass == 1 and 1.1 or 0
      local l = pass == 1 and 0 or 1
      g.setColor(l, l, l)
      g.line(-4, 15 + o, 4, 15 + o, 4, 3 + o, 28, 3 + o, 28, 12 + o, 13, 12 + o, 13, 7.6 + o, 21, 7.6 + o)
      g.line(28, 3 + o, 33, 3 + o, 33, 15 + o, 42, 15 + o)
    end
  end, true)
  fret.quad = g.newQuad(0, 0, 1, 1, fret.img:getDimensions())
  return 0
end

-- Il fondo del pannello, con la greca sul bordo verso la scena
function M.back(h, x, y, w, ht, upright)
  local c = h.panel
  local k = stone.res
  stone.quad:setViewport(0, 0, w * k, ht * k, stone.img:getDimensions())
  local pale = Style.pale
  if pale then Kit.tint(Kit.mix(c, { 0, 0, 0 }, 0.13), Kit.mix(c, { 1, 1, 1 }, 0.4))
  else Kit.tint(Kit.mix(c, { 0, 0, 0 }, 0.55), Kit.mix(c, h.ambient, 0.34)) end
  g.setColor(1, 1, 1)
  g.draw(stone.img, stone.quad, x, y, 0, 1 / k)
  Kit.untint()
  Kit.gradient(x, y, w, ht, { 0, 0, 0, 0 }, { 0, 0, 0, pale and 0.08 or 0.35 })
  local len = upright and w or ht
  local iw, ih = fret.img:getDimensions()
  fret.quad:setViewport(0, 0, len / FRET_W * iw, ih, iw, ih)
  Kit.tint(Kit.mix(c, { 0, 0, 0 }, pale and 0.1 or 0.72), Kit.mix(GOLD, c, pale and 0.1 or 0.42))
  g.setColor(1, 1, 1)
  if upright then g.draw(fret.img, fret.quad, x, y, 0, FRET_W / iw, FRET_H / ih)
  else g.draw(fret.img, fret.quad, x + FRET_H, y, math.pi / 2, FRET_W / iw, FRET_H / ih) end
  Kit.untint()
  g.setColor(0, 0, 0, 0.5)
  if upright then
    g.rectangle("fill", x, y - 1.5, w, 1.5)
    Kit.gradient(x, y + FRET_H, w, 8, { 0, 0, 0, 0.5 }, { 0, 0, 0, 0 })
  else
    g.rectangle("fill", x - 1.5, y, 1.5, ht)
    g.rectangle("fill", x + FRET_H, y, 1.5, ht)
  end
end
M.FRET = FRET_H

-- La miccia: k = quanto tempo resta (1 = tutto). Scintilla sulla punta
function M.fuse(x, y, w, k, time)
  g.setColor(0, 0, 0, Style.pale and 0.2 or 0.5)
  g.rectangle("fill", x - 4, y - 5, w + 8, 10, 5)
  g.setColor(1, 1, 1, 0.08)
  g.rectangle("fill", x - 4, y + 4, w + 8, 1)
  if k <= 0 then return end
  local len = w * k
  local hot = k < 0.33
  local c = hot and Kit.hex "D9482B" or Kit.hex "C99A58"
  Kit.set(Kit.mix(c, { 0, 0, 0 }, 0.35))
  g.rectangle("fill", x, y - 2.6, len, 5.2, 2.6)
  Kit.set(c)
  g.rectangle("fill", x, y - 2.6, len, 3.4, 1.7)
  Kit.set(Kit.mix(c, { 1, 1, 0.9 }, 0.35))
  g.setLineWidth(1.2)
  for i = 4, len - 3, 7 do g.line(x + i, y + 1.6, x + i + 2.6, y - 2.2) end
  local f = 1 + 0.25 * math.sin(time * 31) * math.sin(time * 17)
  Kit.glow(x + len, y, 26 * f, 20 * f, { 1, 0.55, 0.15 }, 0.8, true)
  Kit.glow(x + len, y, 8 * f, 8 * f, { 1, 0.95, 0.7 }, 1, true)
  for i = 1, 4 do
    local t = (time * 2.6 + i * 0.27) % 1
    Kit.color(1, 0.8, 0.35, 1 - t)
    g.circle("fill", x + len + math.sin(i * 9.1 + math.floor(time * 2.6 + i * 0.27) * 5) * 12 * t, y - 12 * t * (i % 2 == 0 and 1 or -0.6), 1.3)
  end
end

-- Una scritta che si stringe se non ci sta
function M.fit(str, x, y, w, size, color, alpha, name)
  name = name or "title"
  local tw = Kit.textWidth(str, name, size)
  if tw > w then size = math.floor(size * w / tw) end
  Kit.shadowText(str, x, y, name, size, color, "center", alpha)
end

-- ---------------------------------------------------------
-- Pulsanti: M.begin() a ogni disegno, poi M.button(...). M.hit dice
-- quale c'è sotto un punto; sel = quello scelto con la tastiera.
-- ---------------------------------------------------------
M.rects, M.sel = {}, nil

function M.begin() M.rects = {} end

function M.add(id, x, y, w, h) M.rects[#M.rects + 1] = { id = id, x = x, y = y, w = w, h = h } end

function M.hit(x, y)
  for _, r in ipairs(M.rects) do
    if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then return r.id, r end
  end
  return nil
end

--   opts = { gold, sub, piece, size }
function M.button(id, x, y, w, h, label, opts)
  opts = opts or {}
  M.add(id, x, y, w, h)
  local r = math.min(12, h * 0.26)
  local face = opts.gold and GOLD or Kit.hex "35525A"
  local ink = opts.gold and DARK or CREAM
  g.setColor(0, 0, 0, 0.4)
  g.rectangle("fill", x - 1, y + 2, w + 2, h + 3, r)
  Kit.set(Kit.mix(face, { 0, 0, 0 }, 0.45))
  g.rectangle("fill", x, y, w, h, r)
  Kit.set(face)
  g.rectangle("fill", x, y, w, h - 4, r)
  Kit.set(Kit.mix(face, { 1, 1, 1 }, 0.4))
  g.setLineWidth(1)
  g.line(x + r, y + 0.8, x + w - r, y + 0.8)
  if M.sel == id then
    Kit.set(CREAM)
    g.setLineWidth(2.5)
    g.rectangle("line", x - 3.5, y - 3.5, w + 7, h + 3 + 4, r + 3)
  end
  local size = opts.size or math.min(24, h * 0.42)
  local tx, cy = x + w / 2, y + (h - 4) / 2
  if opts.piece then
    local s = math.min(h * 0.86, 78)
    Pieces.draw(opts.piece, x + s * 0.56, y + h / 2 + s * 0.44, s)
    tx = x + s + (w - s) / 2
  end
  if opts.sub then
    local bw = opts.piece and w - h * 0.95 - 8 or w - 20
    Kit.text(label, tx, cy - (opts.foot and size * 0.95 or size * 0.45), "title", size, ink, "center")
    local small = math.min(size * 0.62, 17)
    local tw = Kit.textWidth(opts.sub, "text", small)
    if tw > bw then small = small * bw / tw end
    Kit.text(opts.sub, tx, cy + (opts.foot and size * 0.05 or size * 0.55), "text", math.floor(small), ink, "center", 0.86)
    if opts.foot then Kit.text(opts.foot, tx, cy + size * 0.95, "text", math.floor(small), opts.gold and Kit.hex "6E3412" or GOLD, "center") end
  else
    Kit.text(label, tx, cy, "title", size, ink, "center")
  end
end

-- Pulsante tondo sopra la scena (pausa)
function M.round(id, cx, cy, r, draw)
  M.add(id, cx - r - 8, cy - r - 8, 2 * r + 16, 2 * r + 16)
  Kit.veil(0.62)
  g.circle("fill", cx, cy, r)
  Kit.set(GOLD, 0.9)
  g.setLineWidth(1.6)
  g.circle("line", cx, cy, r)
  Kit.set(CREAM)
  draw(cx, cy)
end

return M
