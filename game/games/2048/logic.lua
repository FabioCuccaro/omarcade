-- =========================================================
-- games/2048/logic.lua – le regole di 2048, senza grafica
--
-- Come per Tris e Campo minato: nessuna chiamata a love.*,
-- solo dati e funzioni. Così si prova da sola (love tests/2048).
--
-- La griglia è una lista di size * size numeri, riga per riga:
--     1  2  3  4
--     5  6  7  8
--     9 10 11 12
--    13 14 15 16
-- 0 = casella vuota, altrimenti il valore della tessera (2, 4, 8...).
--
-- L'idea chiave: una mossa in QUALSIASI direzione è sempre la
-- stessa operazione su 4 "linee". Per sinistra la linea di una riga
-- è  1 2 3 4  (le tessere scivolano verso la 1), per destra è
-- 4 3 2 1, per su è una colonna dall'alto, per giù dal basso.
-- Basta quindi scrivere UNA funzione che compatta una linea.
-- =========================================================

local M = {}

M.DIRS = { "left", "right", "up", "down" }

-- ---------------------------------------------------------
-- Una griglia nuova, vuota. Le prime due tessere le mette
-- chi la usa con M.addRandom (così i test possono scegliere).
-- ---------------------------------------------------------
function M.new(size)
  local b = { size = size or 4, cells = {}, score = 0, moves = 0 }
  for i = 1, b.size * b.size do b.cells[i] = 0 end
  return b
end

-- Copia (serve per "annulla" e per provare le mosse nella demo)
function M.copy(b)
  local c = { size = b.size, cells = {}, score = b.score, moves = b.moves }
  for i, v in ipairs(b.cells) do c.cells[i] = v end
  return c
end

-- ---------------------------------------------------------
-- Le linee di una direzione. Ogni linea è una lista di indici,
-- che parte dal bordo VERSO CUI le tessere scivolano.
-- ---------------------------------------------------------
function M.lines(size, dir)
  local lines = {}
  for a = 0, size - 1 do
    local line = {}
    for k = 0, size - 1 do
      local col, row
      if dir == "left" then  col, row = k, a
      elseif dir == "right" then col, row = size - 1 - k, a
      elseif dir == "up" then col, row = a, k
      else                   col, row = a, size - 1 - k   -- "down"
      end
      line[#line + 1] = row * size + col + 1
    end
    lines[#lines + 1] = line
  end
  return lines
end

-- ---------------------------------------------------------
-- La mossa. Modifica b e restituisce la lista dei movimenti,
-- che serve alla grafica per animare:
--   { from = indice, to = indice, value = valore, merge = true/false }
-- merge = true sulla tessera che "entra" in un'altra uguale.
-- Se nessuna tessera si sposta restituisce nil: mossa non valida.
--
-- Regola importante: una tessera si fonde UNA sola volta per mossa.
-- Con  2 2 4 _  verso sinistra si ottiene  4 4 _ _  e non  8 _ _ _.
-- ---------------------------------------------------------
function M.move(b, dir)
  local moves, moved, gained = {}, false, 0
  local new = {}
  for i = 1, #b.cells do new[i] = 0 end

  for _, line in ipairs(M.lines(b.size, dir)) do
    local target = 1      -- prossimo posto libero nella linea
    local last = nil      -- ultima tessera messa: { pos, value, merged }
    for k = 1, #line do
      local v = b.cells[line[k]]
      if v > 0 then
        if last and last.value == v and not last.merged then
          -- Uguale all'ultima e non ancora fusa: si fondono
          new[line[last.pos]] = v * 2
          last.merged = true
          gained = gained + v * 2
          moves[#moves + 1] = { from = line[k], to = line[last.pos], value = v, merge = true }
          moved = true
        else
          -- Altrimenti scivola nel primo posto libero
          new[line[target]] = v
          last = { pos = target, value = v, merged = false }
          moves[#moves + 1] = { from = line[k], to = line[target], value = v, merge = false }
          if line[k] ~= line[target] then moved = true end
          target = target + 1
        end
      end
    end
  end

  if not moved then return nil end
  b.cells = new
  b.score = b.score + gained
  b.moves = b.moves + 1
  return moves, gained
end

-- ---------------------------------------------------------
-- Mette una tessera nuova in una casella vuota a caso:
-- un 2 nove volte su dieci, altrimenti un 4.
--   random = funzione che dà un numero tra 0 e 1
-- Restituisce l'indice e il valore (nil se è tutto pieno).
-- ---------------------------------------------------------
function M.addRandom(b, random)
  random = random or math.random
  local empty = {}
  for i, v in ipairs(b.cells) do
    if v == 0 then empty[#empty + 1] = i end
  end
  if #empty == 0 then return nil end
  local i = empty[math.floor(random() * #empty) + 1]
  b.cells[i] = (random() < 0.9) and 2 or 4
  return i, b.cells[i]
end

-- ---------------------------------------------------------
-- Si può ancora muovere? Sì se c'è una casella vuota oppure
-- due tessere uguali vicine (a destra o sotto basta).
-- ---------------------------------------------------------
function M.canMove(b)
  local n = b.size
  for i, v in ipairs(b.cells) do
    if v == 0 then return true end
    local col = (i - 1) % n
    if col < n - 1 and b.cells[i + 1] == v then return true end
    if i + n <= #b.cells and b.cells[i + n] == v then return true end
  end
  return false
end

-- La tessera più grande sulla griglia
function M.maxTile(b)
  local best = 0
  for _, v in ipairs(b.cells) do best = math.max(best, v) end
  return best
end

-- ---------------------------------------------------------
-- La DEMO: quale mossa fare?
-- Il computer prova le mosse su una COPIA della griglia e dà un
-- voto a ogni risultato. Il voto premia una strategia classica
-- dei giocatori umani: tessere grandi in un angolo, in ordine
-- "a serpente". Ogni casella ha un peso (WEIGHTS): l'angolo in
-- alto a sinistra pesa di più, poi si scende a zig zag.
--   voto = somma di (valore * 2^peso), più un bonus per ogni
--          casella vuota (più spazio = meno rischi)
-- (I pesi sono pensati per la griglia 4x4.)
-- ---------------------------------------------------------
local WEIGHTS = {
  15, 14, 13, 12,
   8,  9, 10, 11,
   7,  6,  5,  4,
   0,  1,  2,  3,
}

local function rate(b)
  local total, empty = 0, 0
  for i, v in ipairs(b.cells) do
    if v == 0 then
      empty = empty + 1
    else
      total = total + v * 2 ^ WEIGHTS[i]
    end
  end
  return total * (1 + empty * 0.3)
end

-- ---------------------------------------------------------
-- Voto di una mossa, guardando avanti di "depth" mosse.
-- Dopo la mossa la tessera nuova può comparire in QUALSIASI
-- casella vuota: proviamo un 2 in ognuna e facciamo la MEDIA.
-- Con depth = 2, per ogni casella immaginiamo anche la nostra
-- mossa successiva migliore (la funzione chiama se stessa).
-- Si chiama "expectimax": media dove decide il caso, massimo
-- dove decidiamo noi.
-- ---------------------------------------------------------
local function rateMove(b, dir, depth)
  local test = M.copy(b)
  if not M.move(test, dir) then return nil end   -- mossa non valida

  local sum, count = 0, 0
  for i, v in ipairs(test.cells) do
    if v == 0 then
      test.cells[i] = 2
      local score = 0
      if depth > 1 then
        for _, dir2 in ipairs(M.DIRS) do
          score = math.max(score, rateMove(test, dir2, depth - 1) or 0)
        end
      else
        score = rate(test)
      end
      sum, count = sum + score, count + 1
      test.cells[i] = 0
    end
  end
  return sum / count   -- dopo una mossa valida c'è sempre almeno un vuoto
end

function M.bestMove(b, depth)
  local bestDir, bestScore = nil, -1
  for _, dir in ipairs(M.DIRS) do
    local score = rateMove(b, dir, depth or 2)
    if score and score > bestScore then bestDir, bestScore = dir, score end
  end
  return bestDir   -- nil = nessuna mossa possibile: partita finita
end

return M
