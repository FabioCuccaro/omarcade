-- =========================================================
-- games/holdem/draw.lua – i pezzi del tavolo di Hold'em: le facce
-- degli avversari, le pile di fiches, il bottone del mazziere e il
-- riquadro di un posto. Niente regole: riceve tutto da states/play.lua.
-- =========================================================
local Fonts = require("core.fonts")
local Ui    = require("core.ui")
local Cards = require("core.cards")

local M = {}

-- ---------------------------------------------------------
-- Le facce, 8 x 8 punti: "#" capelli e occhi, "x" pelle, "o" accento
-- ---------------------------------------------------------
local FACES = {
  [2] = { ".######.", "########", "##xxxx##", "#x#xx#x#", "#xxxxxx#", "##xoox##", "##xxxx##", "#..xx..#" },   -- IVY
  [3] = { "..xxxx..", ".xxxxxx.", "xxxxxxxx", "x#xxxx#x", "xxxxxxxx", "x######x", "x#xxxx#x", ".xxxxxx." },   -- OTTO
  [4] = { "..oooo..", ".oooooo.", "oooooooo", "#xxxxxx#", "#x#xx#x#", "#xxxxxx#", "#xx##xx#", "#.xxxx.#" },   -- NINA
  [5] = { "####....", "#######.", ".######.", ".xxxxxx.", "x######x", ".##xx##.", ".xxxxxx.", "..x##x.." },   -- REX
}

function M.face(p, x, y, dot, alpha)
  local colors = { ["#"] = Ui.C.cardInk, x = Ui.C.trail, o = Ui.C.accent }
  for j, row in ipairs(FACES[p]) do
    for i = 1, 8 do
      local c = colors[row:sub(i, i)]
      if c then
        love.graphics.setColor(Ui.alpha(c, alpha or 1))
        love.graphics.rectangle("fill", x + (i - 1) * dot, y + (j - 1) * dot, dot - 0.5, dot - 0.5)
      end
    end
  end
end

-- ---------------------------------------------------------
-- Le fiches: pile da quattro (al massimo tre pile), i tagli più grandi
-- per primi. (x, y) è il centro della base.
-- ---------------------------------------------------------
local VALUES = { 1000, 500, 100, 50, 10 }
local function chipColors(v)
  if v == 1000 then return Ui.C.accent, Ui.C.white end
  if v == 500 then return Ui.C.ink, Ui.C.white end
  if v == 100 then return Ui.C.trail, Ui.C.ink end
  if v == 50 then return Ui.C.mid, Ui.C.white end
  return Ui.C.line, Ui.C.ink
end

M.CHIP_W, M.CHIP_H = 18, 5
local PILE = 4

function M.chips(x, y, amount)
  local list = {}
  for _, v in ipairs(VALUES) do
    while amount >= v and #list < 12 do
      list[#list + 1] = v
      amount = amount - v
    end
  end
  local cols = math.ceil(#list / PILE)
  local w, h = M.CHIP_W, M.CHIP_H
  for i, v in ipairs(list) do
    local col, row = math.floor((i - 1) / PILE), (i - 1) % PILE
    local cx = x - (cols * (w + 2) - 2) / 2 + col * (w + 2)
    local cy = y - (row + 1) * (h - 1)
    local fill, mark = chipColors(v)
    love.graphics.setColor(fill)
    love.graphics.rectangle("fill", cx, cy, w, h, 2)
    love.graphics.setColor(mark)
    love.graphics.rectangle("fill", cx + 4, cy + 1.5, 2, h - 3)
    love.graphics.rectangle("fill", cx + w - 6, cy + 1.5, 2, h - 3)
    love.graphics.setColor(Ui.C.panel)      -- un filo tra una fiche e l'altra
    love.graphics.setLineWidth(0.8)
    love.graphics.rectangle("line", cx, cy, w, h, 2)
  end
  love.graphics.setLineWidth(1)
end

local function chipsWidth(amount)
  local n = 0
  for _, v in ipairs(VALUES) do n = n + math.floor(amount / v); amount = amount % v end
  return math.ceil(math.min(12, n) / PILE) * (M.CHIP_W + 2)
end

-- Fiches e cifra affiancate, centrate su cx; y = centro della riga
function M.bet(cx, y, amount)
  if amount <= 0 then return end
  local text = tostring(amount)
  local tw = Fonts.width(Fonts.small, text)
  local cw = chipsWidth(amount)
  local w = cw + 6 + tw
  M.chips(cx - w / 2 + cw / 2, y + 9, amount)
  Ui.text(text, cx - w / 2 + cw + 6, y - 9, Ui.C.ink, Fonts.small)
end

-- Il bottone del mazziere
function M.dealer(cx, cy)
  love.graphics.setColor(Ui.C.ink)
  love.graphics.circle("fill", cx, cy, 9, 32)
  Ui.text("D", cx - 10, cy - 8, Ui.C.panel, Fonts.tiny, "center", 20)
end

-- Angoli arancioni attorno a un rettangolo
function M.brackets(x, y, w, h, color)
  local l, p = 9, 4
  x, y, w, h = x - p, y - p, w + 2 * p, h + 2 * p
  love.graphics.setColor(color)
  love.graphics.setLineWidth(2.5)
  love.graphics.line(x, y + l, x, y, x + l, y)
  love.graphics.line(x + w - l, y, x + w, y, x + w, y + l)
  love.graphics.line(x, y + h - l, x, y + h, x + l, y + h)
  love.graphics.line(x + w - l, y + h, x + w, y + h, x + w, y + h - l)
  love.graphics.setLineWidth(1)
end

-- ---------------------------------------------------------
-- Il riquadro di un avversario (le carte le mette play.lua, che sa
-- da dove arrivano). info = { name, stack, label, hot, active, dim }
-- ---------------------------------------------------------
M.SEAT_H = 78
M.CARD_W, M.CARD_H = 45, 64

function M.seat(p, r, info)
  local a = info.dim and 0.35 or 1
  love.graphics.setColor(Ui.C.white)
  love.graphics.rectangle("fill", r.x, r.y, r.w, r.h, 6)
  love.graphics.setColor(info.active and Ui.C.accent or Ui.C.line)
  love.graphics.setLineWidth(info.active and 2.5 or 1)
  love.graphics.rectangle("line", r.x + 0.5, r.y + 0.5, r.w - 1, r.h - 1, 6)
  love.graphics.setLineWidth(1)
  M.face(p, r.x + 9, r.y + 9, 4, a)
  Ui.text(info.name, r.x + 48, r.y + 6, Ui.alpha(Ui.C.mid, info.dim and 0.6 or 1), Fonts.tiny)
  Ui.text(info.stack, r.x + 48, r.y + 20, Ui.alpha(Ui.C.ink, a), Fonts.bold)
  if info.label then
    Ui.text(info.label, r.x + 9, r.y + 54, info.hot and Ui.C.accent or Ui.C.mid, Fonts.tiny)
  end
end

-- Dove stanno le due carte nel riquadro
function M.seatCard(r, i)
  return r.x + r.w - 7 - (3 - i) * (M.CARD_W + 2) + 2, r.y + (r.h - M.CARD_H) / 2
end

-- L'icona del launcher: due assi e una pila di fiches
function M.icon(x, y, w, h)
  local ch = math.min(h - 8, w * 0.5)
  local cw = ch * 64 / 92
  local cx, cy = x + w / 2 - w * 0.08, y + h / 2 + 1
  for i, c in ipairs({ { r = 1, s = 3 }, { r = 1, s = 1 } }) do
    love.graphics.push()
    love.graphics.translate(cx + (i - 1.5) * cw * 0.6, cy)
    love.graphics.rotate((i - 1.5) * 0.25)
    Cards.face(c, -cw / 2, -ch / 2, cw, ch)
    love.graphics.pop()
  end
  -- la pila cresce una fiche alla volta
  local n = math.floor(Ui.time * 1.5) % 5 + 1
  love.graphics.push()
  love.graphics.translate(cx + cw * 1.35, cy + ch / 2)
  love.graphics.scale(h / 70)
  M.chips(0, 0, ({ 1000, 1500, 1600, 1650, 1660 })[n])
  love.graphics.pop()
end

return M
