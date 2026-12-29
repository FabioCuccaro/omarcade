-- =========================================================
-- core/cards.lua – come si disegnano le carte (Solitaire, FreeCell,
-- Blackjack, Scopa)
-- Stile "dot-matrix" (variante B scelta da Fabio): numero e semi
-- fatti di punti quadrati, come il display dello strumento.
-- Nei temi classici (PAPER, TABLE): carte bianche, semi lisci rossi e neri.
--   cuori e quadri  -> arancione
--   picche e fiori  -> nero
-- Le figure (J, Q, K) non hanno illustrazioni: lettera grande in
-- una cornice. Il dorso è grigio chiaro a punti, con un rombo
-- arancione al centro.
--
-- Tutto si disegna con piccoli rettangoli: LÖVE 11 li mette
-- insieme da solo in pochi "draw call", quindi costa poco.
-- =========================================================

local Ui     = require("core.ui")
local Screen = require("core.screen")
local Theme  = require("core.theme")
local Fonts  = require("core.fonts")

local M = {}

-- Punti accesi "#" e spenti "."; numeri 3x5 (10 e Q 5x5), semi 7x7
local G = {
  A = { "###", "#.#", "###", "#.#", "#.#" },
  ["2"] = { "###", "..#", "###", "#..", "###" },
  ["3"] = { "###", "..#", "###", "..#", "###" },
  ["4"] = { "#.#", "#.#", "###", "..#", "..#" },
  ["5"] = { "###", "#..", "###", "..#", "###" },
  ["6"] = { "###", "#..", "###", "#.#", "###" },
  ["7"] = { "###", "..#", "..#", ".#.", ".#." },
  ["8"] = { "###", "#.#", "###", "#.#", "###" },
  ["9"] = { "###", "#.#", "###", "..#", "###" },
  ["10"] = { "#.###", "#.#.#", "#.#.#", "#.#.#", "#.###" },
  J = { "..#", "..#", "..#", "#.#", "###" },
  -- la Q è larga 5 come il 10: in 3 colonne sembrava un 9
  Q = { ".###.", "#...#", "#.#.#", "#..#.", ".##.#" },
  K = { "#.#", "#.#", "##.", "#.#", "#.#" },
  -- semi (1 cuori, 2 quadri, 3 picche, 4 fiori)
  { ".##.##.", "#######", "#######", "#######", ".#####.", "..###..", "...#..." },
  { "...#...", "..###..", ".#####.", "#######", ".#####.", "..###..", "...#..." },
  { "...#...", "..###..", ".#####.", "#######", "#######", "...#...", "..###.." },
  { "..###..", "..###..", "##.#.##", "#######", "##.#.##", "...#...", "..###.." },
}

local RANK = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }

M.GHOST = Ui.C.cardDot    -- punti spenti sul bianco della carta
M.BACK  = Ui.C.cardBack   -- il dorso
M.DOT   = Ui.C.backDot    -- i punti del dorso

-- Disegna un glifo: punti di lato p, con un pixel di spazio tra uno e
-- l'altro (mezzo pixel per i punti piccoli, così restano pieni)
local function glyph(g, x, y, p, on, ghost, solid)
  -- spazio tra i punti: un pixel vero dello schermo (con la tela
  -- ingrandita 2x è mezzo pixel della tela); i punti piccoli a scala 1
  -- diventano pieni, altrimenti sparirebbero
  local scale = Screen.scale or 1
  if p <= 2 and scale < 1.5 then solid = true end
  local d = solid and p or (p <= 3 and p - 1 / scale or p - 1)
  x, y = math.floor(x + 0.5), math.floor(y + 0.5)
  for j, row in ipairs(g) do
    for i = 1, #row do
      local lit = row:sub(i, i) == "#"
      if lit or ghost then
        love.graphics.setColor(lit and on or ghost)
        love.graphics.rectangle("fill", x + (i - 1) * p, y + (j - 1) * p, d, d)
      end
    end
  end
  return #g[1] * p
end

-- Lato dei punti, arrotondato a un intero (minimo 1)
local function px(v) return math.max(1, math.floor(v + 0.5)) end

function M.color(card)
  return card.s <= 2 and Ui.C.cardRed or Ui.C.cardInk
end

local function body(x, y, w, h, z, fill, line)
  love.graphics.setColor(fill)
  love.graphics.rectangle("fill", x, y, w, h, 5 * z)
  love.graphics.setColor(line)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 5 * z)
end

-- Tema classico: testo o simbolo liscio, centrato in (cx, cy) sull'inchiostro
local SUIT = { "♥", "♦", "♠", "♣" }
local function smooth(f, s, cx, cy, color, mid)
  local k = Fonts.scale
  love.graphics.setFont(f)
  love.graphics.setColor(color)
  love.graphics.print(s, cx - f:getWidth(s) / k / 2, cy - (f:getAscent() - mid * f:getHeight()) / k, 0, 1 / k, 1 / k)
end
local function rank(s, cx, cy, size, color) smooth(Fonts.title(size), s, cx, cy, color, 0.300) end
local function suit(n, cx, cy, size, color) smooth(Fonts.symbols(size), SUIT[n], cx, cy, color, 0.313) end

local function classicFace(card, x, y, w, h, z, on)
  local r = RANK[card.r]
  -- indice grande: si legge anche con le carte impilate
  rank(r, x + (r == "10" and 15 or 12) * z, y + 11 * z, 18 * z, on)
  suit(card.s, x + w - 13 * z, y + 11 * z, 19 * z, on)
  local cy = y + 26 * z + (h - 30 * z) / 2
  if card.r >= 11 then
    rank(r, x + w / 2, cy, 44 * z, on)
  else
    suit(card.s, x + w / 2, cy, 50 * z, on)
  end
end

-- ---------------------------------------------------------
-- Faccia della carta. alpha opzionale (carte "spente").
-- ---------------------------------------------------------
function M.face(card, x, y, w, h, alpha)
  local z = w / 64
  local on = M.color(card)
  if alpha and alpha < 1 then on = Ui.alpha(on, alpha) end
  body(x, y, w, h, z, Ui.C.cardFace, Ui.C.cardLine)
  if Theme.classic then return classicFace(card, x, y, w, h, z, on) end
  local r = RANK[card.r]
  -- indice in alto: il numero a sinistra, il seme piccolo a destra
  -- (è l'unica parte che si vede quando le carte sono impilate)
  local p, q2 = px(3 * z), px(2 * z)
  glyph(G[r], x + 6 * z, y + 5 * z, p, on)
  glyph(G[card.s], x + w - 5 * z - 7 * q2, y + 5 * z, q2, on)
  if card.r >= 11 then
    -- figura: lettera grande in una cornice
    love.graphics.setColor(on)
    love.graphics.setLineWidth(math.max(1, 1.2 * z))
    love.graphics.rectangle("line", x + 12 * z, y + 26 * z, w - 24 * z, h - 34 * z)
    local q = px(5 * z)
    glyph(G[r], x + w / 2 - #G[r][1] / 2 * q, y + 26 * z + (h - 34 * z) / 2 - 2.5 * q, q, on)
    love.graphics.setLineWidth(1)
  else
    -- numero: un seme grande al centro, con i punti spenti attorno
    local q = px((card.r == 1 and 5 or 4) * z)
    glyph(G[card.s], x + w / 2 - 3.5 * q, y + h / 2 + 6 * z - 3.5 * q, q, on, M.GHOST)
  end
end

-- Dorso: griglia di punti e un rombo arancione al centro
function M.back(x, y, w, h)
  local z = w / 64
  body(x, y, w, h, z, M.BACK, Ui.C.cardLine)
  love.graphics.setColor(M.DOT)
  local step, d = px(5 * z), px(2 * z)
  local x0, y0 = math.floor(x + 6 * z + 0.5), math.floor(y + 6 * z + 0.5)
  for i = x0, x + w - 6 * z, step do
    for j = y0, y + h - 6 * z, step do
      love.graphics.rectangle("fill", i, j, d, d)
    end
  end
  if Theme.classic then return end
  local q = px(2 * z)
  glyph(G[2], x + w / 2 - 3.5 * q, y + h / 2 - 3.5 * q, q, Ui.C.accent, nil, true)
end

-- Posto vuoto: tratteggio, con il seme (fondazioni) o una K (colonne)
function M.slot(x, y, w, h, mark)
  local z = w / 64
  love.graphics.setColor(Ui.C.line)
  love.graphics.setLineWidth(1.5)
  local dash, gap = 5, 4
  local function hline(x1, x2, yy) for a = x1, x2 - 1, dash + gap do love.graphics.line(a, yy, math.min(a + dash, x2), yy) end end
  local function vline(y1, y2, xx) for a = y1, y2 - 1, dash + gap do love.graphics.line(xx, a, xx, math.min(a + dash, y2)) end end
  hline(x + 4, x + w - 4, y + 1); hline(x + 4, x + w - 4, y + h - 1)
  vline(y + 4, y + h - 4, x + 1); vline(y + 4, y + h - 4, x + w - 1)
  love.graphics.setLineWidth(1)
  if Theme.classic and mark then
    if mark == "K" then rank("K", x + w / 2, y + h / 2, 34 * z, Ui.C.line)
    else suit(mark, x + w / 2, y + h / 2, 44 * z, Ui.C.line) end
    return
  end
  if mark == "K" then
    local q = px(4 * z)
    glyph(G.K, x + w / 2 - 1.5 * q, y + h / 2 - 2.5 * q, q, Ui.C.line)
  elseif type(mark) == "number" then
    local q = px(3 * z)
    glyph(G[mark], x + w / 2 - 3.5 * q, y + h / 2 - 3.5 * q, q, Ui.C.line)
  end
end

-- ---------------------------------------------------------
-- Quattro carte aperte a ventaglio attorno a (0, 0), per i menu da
-- telefono: circa 150x72.
-- ---------------------------------------------------------
function M.fan(list)
  for i, c in ipairs(list) do
    local d = i - (#list + 1) / 2
    love.graphics.push()
    love.graphics.translate(d * 31, math.abs(d) * 4)
    love.graphics.rotate(d * 0.16)
    M.face(c, -20, -29, 40, 58)
    love.graphics.pop()
  end
end

return M
