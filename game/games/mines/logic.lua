-- =========================================================
-- games/mines/logic.lua – le regole del Campo minato, senza grafica
--
-- Come per il Tris: qui non c'è nessuna chiamata a love.*,
-- solo dati e funzioni. Così si prova da sola (love tests/mines).
--
-- Il campo è una lista di cols * rows caselle, numerate riga per riga:
--     1  2  3 ... cols
--     cols+1 ...
-- Da indice a (colonna, riga) e ritorno, con colonne e righe da 0:
--     col = (i - 1) % cols        row = floor((i - 1) / cols)
--     i   = row * cols + col + 1
--
-- Ogni casella è una piccola tabella:
--     mine  = true se c'è una mina
--     n     = quante mine ci sono nelle 8 caselle intorno
--     open  = true se è già stata scoperta
--     flag  = true se c'è una bandierina
-- =========================================================

local M = {}

-- ---------------------------------------------------------
-- Un campo nuovo, ancora SENZA mine: le mettiamo al primo clic,
-- così il primo clic è sempre sicuro (vedi placeMines).
-- ---------------------------------------------------------
function M.new(cols, rows, mines)
  local b = {
    cols = cols, rows = rows, mines = mines,
    cells = {},
    placed = false,     -- le mine sono già state messe?
    opened = 0,         -- caselle scoperte
    flags = 0,          -- bandierine piazzate
    state = "play",     -- "play" | "won" | "lost"
    boom = nil,         -- la casella della mina esplosa
  }
  for i = 1, cols * rows do
    b.cells[i] = { mine = false, n = 0, open = false, flag = false }
  end
  return b
end

-- ---------------------------------------------------------
-- Le (fino a) 8 caselle intorno alla casella i.
-- Ai bordi sono meno: quelle fuori dal campo si saltano.
-- ---------------------------------------------------------
function M.neighbours(b, i)
  local col, row = (i - 1) % b.cols, math.floor((i - 1) / b.cols)
  local list = {}
  for dy = -1, 1 do
    for dx = -1, 1 do
      local c, r = col + dx, row + dy
      local inside = c >= 0 and c < b.cols and r >= 0 and r < b.rows
      if inside and not (dx == 0 and dy == 0) then
        list[#list + 1] = r * b.cols + c + 1
      end
    end
  end
  return list
end

-- ---------------------------------------------------------
-- Mette le mine a caso, MA non sulla casella "safe" e nemmeno
-- intorno a lei: così il primo clic apre sempre una zona vuota.
--   random = funzione che dà un numero tra 0 e 1
-- ---------------------------------------------------------
function M.placeMines(b, safe, random)
  random = random or math.random

  -- Caselle vietate: quella cliccata + le sue vicine
  local forbidden = { [safe] = true }
  for _, j in ipairs(M.neighbours(b, safe)) do forbidden[j] = true end

  -- Le candidate sono tutte le altre
  local free = {}
  for i = 1, #b.cells do
    if not forbidden[i] then free[#free + 1] = i end
  end

  -- Ne pesco "mines" a caso, togliendole dalla lista man mano
  -- (così non pesco mai due volte la stessa)
  for _ = 1, math.min(b.mines, #free) do
    local k = math.floor(random() * #free) + 1
    b.cells[free[k]].mine = true
    free[k] = free[#free]     -- trucco: sposto l'ultima al posto di quella presa
    free[#free] = nil         -- ...e accorcio la lista (più veloce di table.remove)
  end

  -- Ogni casella conta le mine intorno
  for i, cell in ipairs(b.cells) do
    cell.n = 0
    for _, j in ipairs(M.neighbours(b, i)) do
      if b.cells[j].mine then cell.n = cell.n + 1 end
    end
  end
  b.placed = true
end

-- ---------------------------------------------------------
-- Scopre la casella i. Restituisce la lista delle caselle aperte,
-- ognuna con la sua "distanza" dal clic (serve per l'animazione).
--
-- FLOOD FILL: se una casella ha n = 0 (nessuna mina intorno),
-- è sicuro aprire anche tutte le vicine; se una di queste ha
-- a sua volta n = 0, si continua da lì, e così via.
-- Lo facciamo con una "coda": una lista di caselle da visitare.
-- (Con la ricorsione su un campo grande si rischia di riempire
-- lo stack; con la coda no, ed è anche più facile da seguire.)
-- ---------------------------------------------------------
function M.open(b, i, random)
  if b.state ~= "play" then return {} end
  local cell = b.cells[i]
  if cell.open or cell.flag then return {} end

  if not b.placed then M.placeMines(b, i, random) end

  -- Mina! Partita persa
  if cell.mine then
    cell.open = true
    b.state = "lost"
    b.boom = i
    return { { i = i, d = 0 } }
  end

  local opened = {}
  local queue = { { i = i, d = 0 } }
  local head = 1
  cell.open = true
  while head <= #queue do
    local item = queue[head]
    head = head + 1
    opened[#opened + 1] = item
    b.opened = b.opened + 1

    if b.cells[item.i].n == 0 then
      for _, j in ipairs(M.neighbours(b, item.i)) do
        local c = b.cells[j]
        if not c.open and not c.flag and not c.mine then
          c.open = true                        -- la segno subito, così non entra due volte
          queue[#queue + 1] = { i = j, d = item.d + 1 }
        end
      end
    end
  end

  -- Vinto quando restano chiuse solo le caselle con le mine
  if b.opened == #b.cells - b.mines then
    b.state = "won"
  end
  return opened
end

-- ---------------------------------------------------------
-- "Accordo" (chord): clic su un numero già scoperto.
-- Se intorno ci sono già tante bandierine quanto il numero,
-- apre tutte le altre vicine in un colpo solo.
-- (Se una bandierina è sbagliata... si scopre una mina!)
-- ---------------------------------------------------------
function M.chord(b, i)
  local cell = b.cells[i]
  if b.state ~= "play" or not cell.open or cell.n == 0 then return {} end

  local flags = 0
  for _, j in ipairs(M.neighbours(b, i)) do
    if b.cells[j].flag then flags = flags + 1 end
  end
  if flags ~= cell.n then return {} end

  local all = {}
  for _, j in ipairs(M.neighbours(b, i)) do
    for _, item in ipairs(M.open(b, j)) do
      item.d = item.d + 1
      all[#all + 1] = item
    end
  end
  return all
end

-- ---------------------------------------------------------
-- Accordo "dalla bandierina" (doppio clic su una bandierina):
-- fa l'accordo su tutti i numeri scoperti intorno a lei.
-- Così si aprono le caselle che quella bandierina rende sicure.
-- ---------------------------------------------------------
function M.chordFlag(b, i)
  if b.state ~= "play" or not b.cells[i].flag then return {} end
  local all = {}
  for _, j in ipairs(M.neighbours(b, i)) do
    if b.cells[j].open and b.cells[j].n > 0 then
      for _, item in ipairs(M.chord(b, j)) do all[#all + 1] = item end
    end
  end
  return all
end

-- ---------------------------------------------------------
-- Mette o toglie la bandierina. Restituisce true se ora c'è.
-- ---------------------------------------------------------
function M.toggleFlag(b, i)
  local cell = b.cells[i]
  if b.state ~= "play" or cell.open then return nil end
  cell.flag = not cell.flag
  b.flags = b.flags + (cell.flag and 1 or -1)
  return cell.flag
end

-- Il contatore classico: mine meno bandierine (può andare sotto zero)
function M.minesLeft(b)
  return b.mines - b.flags
end

-- ---------------------------------------------------------
-- Un "aiutante" semplice, usato dalla modalità DEMO.
-- Guarda ogni numero scoperto e applica le due regole base:
--   1) se le caselle chiuse intorno sono TANTE QUANTO il numero,
--      sono tutte mine -> bandierina
--   2) se le bandierine intorno sono già TANTE QUANTO il numero,
--      le altre chiuse sono sicure -> apri
-- Se nessuna regola funziona, tira a indovinare (come una persona).
-- Restituisce: "open" o "flag", e la casella.
-- ---------------------------------------------------------
function M.hint(b, random)
  random = random or math.random
  if not b.placed then
    -- Prima mossa: al centro, tanto è sempre sicura
    return "open", math.floor(b.rows / 2) * b.cols + math.floor(b.cols / 2) + 1
  end

  for i, cell in ipairs(b.cells) do
    if cell.open and cell.n > 0 then
      local closed, flags = {}, 0
      for _, j in ipairs(M.neighbours(b, i)) do
        local c = b.cells[j]
        if c.flag then flags = flags + 1
        elseif not c.open then closed[#closed + 1] = j end
      end
      if #closed > 0 and flags + #closed == cell.n then return "flag", closed[1] end
      if #closed > 0 and flags == cell.n then return "open", closed[1] end
    end
  end

  local guesses = {}
  for i, cell in ipairs(b.cells) do
    if not cell.open and not cell.flag then guesses[#guesses + 1] = i end
  end
  return "open", guesses[math.floor(random() * #guesses) + 1]
end

return M
