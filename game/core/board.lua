-- =========================================================
-- core/board.lua – una scacchiera di caselle, SENZA love.*
--
-- Serve ai giochi "da tavolo" a griglia quadrata: oggi Checkers,
-- domani Reversi (o Forza 4). Contiene solo i dati e i conti
-- uguali per tutti; le regole restano nel logic.lua del gioco.
--
-- Le caselle stanno in UNA lista (più veloce da copiare di una
-- tabella di righe), numerate riga per riga dall'alto:
--
--      col 1   2   3 ... cols
--   r1     1   2   3 ...
--   r2  cols+1 ...
--
-- Ogni casella contiene quello che vuole il gioco (nil = vuota,
-- oppure numeri: Checkers usa 1/2 per le nere e -1/-2 per le bianche).
-- =========================================================

local M = {}

-- Direzioni, come { dc, dr } (dc = colonne, dr = righe; dr < 0 = verso l'alto)
M.DIAGONAL   = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }
M.ORTHOGONAL = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
M.ALL8       = { { -1, -1 }, { 0, -1 }, { 1, -1 }, { 1, 0 },
                 { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 } }

-- ---------------------------------------------------------
-- Una scacchiera vuota cols x rows (fill = valore iniziale, di solito nil)
-- ---------------------------------------------------------
function M.new(cols, rows, fill)
  local b = { cols = cols, rows = rows, cells = {} }
  if fill ~= nil then
    for i = 1, cols * rows do b.cells[i] = fill end
  end
  return b
end

-- Colonna e riga -> numero della casella (nil se fuori)
function M.index(b, col, row)
  if col < 1 or col > b.cols or row < 1 or row > b.rows then return nil end
  return (row - 1) * b.cols + col
end

-- Numero della casella -> colonna, riga
function M.colRow(b, i)
  return (i - 1) % b.cols + 1, math.floor((i - 1) / b.cols) + 1
end

function M.inside(b, col, row)
  return col >= 1 and col <= b.cols and row >= 1 and row <= b.rows
end

function M.get(b, col, row)
  local i = M.index(b, col, row)
  return i and b.cells[i]
end

function M.set(b, col, row, v)
  b.cells[M.index(b, col, row)] = v
end

-- ---------------------------------------------------------
-- La casella a k passi in direzione dir da i (nil se si esce).
-- Esempio: M.step(b, i, M.DIAGONAL[1], 2) = due caselle in alto a sinistra.
-- ---------------------------------------------------------
function M.step(b, i, dir, k)
  local c, r = M.colRow(b, i)
  k = k or 1
  return M.index(b, c + dir[1] * k, r + dir[2] * k)
end

-- Copia (le caselle sono valori semplici: basta una copia "piatta")
function M.copy(b)
  local n = { cols = b.cols, rows = b.rows, cells = {} }
  for i = 1, b.cols * b.rows do n.cells[i] = b.cells[i] end
  return n
end

-- Casella "scura" di una scacchiera classica (in basso a sinistra è scura)
function M.isDark(b, i)
  local c, r = M.colRow(b, i)
  return (c + r) % 2 == (b.rows + 1) % 2
end

-- Nome stile scacchi: colonna a..h, riga 1 in basso ("a1" = in basso a sinistra)
function M.name(b, i)
  local c, r = M.colRow(b, i)
  return string.char(96 + c) .. (b.rows - r + 1)
end

-- Quante caselle soddisfano test(valore, i)
function M.count(b, test)
  local n = 0
  for i = 1, b.cols * b.rows do
    if test(b.cells[i], i) then n = n + 1 end
  end
  return n
end

return M
