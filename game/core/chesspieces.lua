-- =========================================================
-- core/chesspieces.lua – come si disegna un pezzo degli scacchi
--
-- Stile del display: ogni pezzo è una piccola figura a PUNTI 9x9
-- (come le lettere di core/dotfont.lua).
--   Bianco  punti chiari (stoneLight), come led accesi, su una base
--           grigio scuro che fa anche da contorno
--   Nero    figura piena scura (stoneDark); nel tema scuro un contorno chiaro
-- Sono "oggetti" come le pedine di Checkers: restano chiari e scuri
-- in tutti e due i temi (core/theme.lua, stone*).
-- Lo usano Chess Puzzles oggi e la partita a scacchi domani.
-- =========================================================

local Ui = require("core.ui")
local Theme = require("core.theme")
local Fonts = require("core.fonts")

local M = {}

local SHAPES = {
  p = { ".........", ".........", "...###...", "..#####..", "...###...", "...###...", "..#####..", ".#######.", ".#######." },
  r = { ".........", ".##.#.##.", ".#######.", "..#####..", "..#####..", "..#####..", "..#####..", ".#######.", ".#######." },
  n = { ".........", "...##.#..", "..######.", ".#######.", ".###.###.", ".....###.", "....####.", "..######.", ".#######." },
  b = { "....#....", "...###...", "..##.##..", "..#####..", "...###...", "...###...", "..#####..", ".#######.", ".#######." },
  q = { ".#..#..#.", ".#..#..#.", ".##.#.##.", ".#######.", "..#####..", "..#####..", "...###...", "..#####..", ".#######." },
  k = { "....#....", "...###...", "....#....", ".#######.", ".#######.", "..#####..", "...###...", "..#####..", ".#######." },
}

-- Per ogni pezzo: i punti accesi e quelli del contorno (calcolati una volta)
local DOTS, EDGE = {}, {}
for kind, rows in pairs(SHAPES) do
  local on = {}
  for r = 1, 9 do
    for c = 1, 9 do
      if rows[r]:sub(c, c) == "#" then on[r * 16 + c] = true end
    end
  end
  local dots, edge = {}, {}
  for r = 0, 10 do
    for c = 0, 10 do
      if on[r * 16 + c] then
        dots[#dots + 1] = { c, r }
      else
        local near = false
        for dr = -1, 1 do
          for dc = -1, 1 do
            if on[(r + dr) * 16 + c + dc] then near = true end
          end
        end
        if near then edge[#edge + 1] = { c, r } end
      end
    end
  end
  DOTS[kind], EDGE[kind] = dots, edge
end

-- Tema classico: la figura dei libri di scacchi, con il contorno
local SYMBOL = { k = "♚", q = "♛", r = "♜", b = "♝", n = "♞", p = "♟" }
function M.smooth(kind, white, cx, cy, size, alpha)
  local f, k = Fonts.symbols(size * 0.92), Fonts.scale
  local s = SYMBOL[kind]
  local x, y = cx - f:getWidth(s) / k / 2, cy - f:getHeight() / k / 2
  love.graphics.setFont(f)
  local fill, edge = Ui.C.stoneDark, Ui.C.stoneLight
  if white then fill, edge = edge, fill end
  local e = math.max(0.7, size * (white and 0.03 or 0.018))
  love.graphics.setColor(edge[1], edge[2], edge[3], alpha)
  for i = 0, 11 do
    local a = i * math.pi / 6
    love.graphics.print(s, x + math.cos(a) * e, y + math.sin(a) * e, 0, 1 / k, 1 / k)
  end
  love.graphics.setColor(fill[1], fill[2], fill[3], alpha)
  love.graphics.print(s, x, y, 0, 1 / k, 1 / k)
end

-- ---------------------------------------------------------
-- p     = lettera del pezzo ("K" re bianco, "q" donna nera...)
-- cx,cy = centro; size = lato del riquadro (di solito la casella)
-- alpha = trasparenza; lift = 0..1 sollevato (selezionato)
-- ---------------------------------------------------------
function M.draw(p, cx, cy, size, alpha, lift)
  alpha, lift = alpha or 1, lift or 0
  local kind = p:lower()
  local white = p ~= kind
  local d = size / 11.5                 -- passo dei punti (9 + contorno)
  local dot = math.max(1, d * 0.86)
  local x0 = cx - 5 * d - d / 2
  local y0 = cy - 5 * d - d / 2 - lift * size * 0.08

  if lift > 0 then
    love.graphics.setColor(0, 0, 0, 0.12 * alpha * lift)
    love.graphics.ellipse("fill", cx, cy + size * 0.36, size * 0.34, size * 0.08)
  end

  if Theme.classic then return M.smooth(kind, white, cx, cy - lift * size * 0.08, size, alpha) end

  -- Bianco: una base scura piena (contorno + figura) e sopra i punti
  -- chiari, come led accesi. Nero: la figura piena, scura, con il filo
  -- del contorno solo dove serve (tema scuro).
  local function cells(list, color, a, size)
    love.graphics.setColor(color[1], color[2], color[3], a)
    for _, e in ipairs(list) do
      love.graphics.rectangle("fill", x0 + e[1] * d, y0 + e[2] * d, size, size)
    end
  end
  local full = d + 0.5
  if white then
    cells(EDGE[kind], Ui.C.stoneRing, alpha, full)
    cells(DOTS[kind], Ui.C.stoneRing, alpha, full)
    cells(DOTS[kind], Ui.C.stoneLight, alpha, dot)
  else
    local edge = Ui.C.stoneEdge
    if edge[4] > 0 then cells(EDGE[kind], edge, edge[4] * alpha, full) end
    cells(DOTS[kind], Ui.C.stoneDark, alpha, full)
    -- i punti "spenti" dentro la figura: un filo più chiaro, si vede la griglia
    love.graphics.setColor(1, 1, 1, 0.07 * alpha)
    for _, e in ipairs(DOTS[kind]) do
      love.graphics.rectangle("line", x0 + e[1] * d + 0.5, y0 + e[2] * d + 0.5, dot - 1, dot - 1)
    end
  end
end

return M
