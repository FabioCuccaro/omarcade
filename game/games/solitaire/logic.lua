-- =========================================================
-- games/solitaire/logic.lua – le regole del solitario (Klondike)
-- Niente disegno e niente tasti: solo dati. Così si prova da sola
-- (tests/solitaire) e la usano sia chi gioca sia la demo.
--
-- La partita (g):
--   g.stock   il mazzo coperto (l'ultima carta è quella in cima)
--   g.waste   gli scarti scoperti (idem)
--   g.found   4 fondazioni, una per seme (1 cuori, 2 quadri, 3 picche, 4 fiori)
--   g.tab     7 colonne: { cards = {...}, down = quante coperte in fondo }
--   g.draw    1 o 3 (quante carte si girano)
--   g.score, g.moves, g.passes (giri del mazzo), g.fan (scarti visibili)
-- Una carta è { r = 1..13, s = 1..4 }: la stessa tabella per tutta la
-- partita (l'undo copia le liste, non le carte).
--
-- Le pile hanno un nome corto: "s" mazzo, "w" scarti,
-- "f1".."f4" fondazioni, "t1".."t7" colonne.
-- =========================================================

local S = require("games.solitaire.settings")

local M = {}

M.RANK = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }
M.SUIT = { "H", "D", "S", "C" }

-- Cuori e quadri sono "arancioni", picche e fiori "neri"
function M.orange(c) return c.s <= 2 end

function M.name(c) return M.RANK[c.r] .. M.SUIT[c.s] end

-- ---------------------------------------------------------
-- Nuova smazzata: il numero (seed) decide l'ordine delle carte,
-- così RESTART rigioca esattamente la stessa partita.
-- ---------------------------------------------------------
function M.newGame(seed, draw)
  local rng = love.math.newRandomGenerator(seed)
  local deck = {}
  for s = 1, 4 do for r = 1, 13 do deck[#deck + 1] = { r = r, s = s } end end
  for i = #deck, 2, -1 do
    local j = rng:random(i)
    deck[i], deck[j] = deck[j], deck[i]
  end
  local g = { seed = seed, draw = draw or 1, stock = {}, waste = {}, found = { {}, {}, {}, {} },
    tab = {}, score = 0, moves = 0, passes = 0, fan = 0, idle = 0, history = {} }
  local k = 1
  for c = 1, 7 do
    local col = { cards = {}, down = c - 1 }
    for i = 1, c do col.cards[i] = deck[k]; k = k + 1 end
    g.tab[c] = col
  end
  for i = 52, k, -1 do g.stock[#g.stock + 1] = deck[i] end
  return g
end

-- La lista di carte di una pila, dal nome
function M.list(g, id)
  local k, n = id:sub(1, 1), tonumber(id:sub(2))
  if k == "s" then return g.stock end
  if k == "w" then return g.waste end
  if k == "f" then return g.found[n] end
  return g.tab[n].cards
end

-- ---------------------------------------------------------
-- Undo: prima di ogni mossa si salva una copia delle liste.
-- ---------------------------------------------------------
local function copy(t)
  local o = {}
  for i, v in ipairs(t) do o[i] = v end
  return o
end

local FIELDS = { "score", "moves", "passes", "fan", "idle" }

local function push(g)
  local h = { stock = copy(g.stock), waste = copy(g.waste), found = {}, tab = {} }
  for i = 1, 4 do h.found[i] = copy(g.found[i]) end
  for i = 1, 7 do h.tab[i] = { cards = copy(g.tab[i].cards), down = g.tab[i].down } end
  for _, f in ipairs(FIELDS) do h[f] = g[f] end
  g.history[#g.history + 1] = h
end

function M.canUndo(g) return #g.history > 0 end

function M.undo(g)
  local h = table.remove(g.history)
  if not h then return false end
  g.stock, g.waste, g.found, g.tab = h.stock, h.waste, h.found, h.tab
  for _, f in ipairs(FIELDS) do g[f] = h[f] end
  return true
end

-- ---------------------------------------------------------
-- Regole
-- ---------------------------------------------------------

-- Si può prendere la carta "index" della pila "from" (con quelle sopra)?
function M.movable(g, from, index)
  local k = from:sub(1, 1)
  local list = M.list(g, from)
  if k == "w" or k == "f" then return index == #list and index > 0 end
  if k == "t" then
    local col = g.tab[tonumber(from:sub(2))]
    return index > col.down and index <= #col.cards
  end
  return false
end

-- Le carte "moving" (dal basso in alto) possono andare sulla pila "to"?
function M.canPlace(g, moving, to)
  local k, n = to:sub(1, 1), tonumber(to:sub(2))
  local c = moving[1]
  if not c then return false end
  if k == "f" then
    local pile = g.found[n]
    return #moving == 1 and c.s == n and c.r == #pile + 1
  end
  if k == "t" then
    local cards = g.tab[n].cards
    local top = cards[#cards]
    if not top then return c.r == 13 end
    return top.r == c.r + 1 and M.orange(top) ~= M.orange(c)
  end
  return false
end

local function slice(list, index)
  local o = {}
  for i = index, #list do o[#o + 1] = list[i] end
  return o
end

function M.legal(g, from, index, to)
  if from == to or not M.movable(g, from, index) then return false end
  return M.canPlace(g, slice(M.list(g, from), index), to)
end

-- ---------------------------------------------------------
-- Una mossa. Restituisce la lista degli eventi (per suoni e
-- disegno) oppure nil se non è valida:
--   { "place" } { "found", carta } { "flip", carta }
-- ---------------------------------------------------------
function M.move(g, from, index, to)
  if not M.legal(g, from, index, to) then return nil end
  push(g)
  local src = M.list(g, from)
  local moving = slice(src, index)
  for i = #src, index, -1 do src[i] = nil end
  local dst = M.list(g, to)
  for _, c in ipairs(moving) do dst[#dst + 1] = c end

  local ev = {}
  local fk, tk = from:sub(1, 1), to:sub(1, 1)
  if tk == "f" then
    g.score = g.score + S.SCORE_FOUNDATION
    ev[#ev + 1] = { "found", moving[1] }
  else
    if fk == "w" then g.score = g.score + S.SCORE_WASTE_TAB end
    if fk == "f" then g.score = math.max(0, g.score + S.SCORE_FOUND_BACK) end
    ev[#ev + 1] = { "place" }
  end
  if fk == "w" then
    g.fan = math.max(#g.waste > 0 and 1 or 0, g.fan - 1)
  elseif fk == "t" then
    -- la carta coperta che resta in cima si gira da sola
    local col = g.tab[tonumber(from:sub(2))]
    if col.down > 0 and col.down == #col.cards then
      col.down = col.down - 1
      g.score = g.score + S.SCORE_FLIP
      ev[#ev + 1] = { "flip", col.cards[#col.cards] }
    end
  end
  g.moves = g.moves + 1
  g.idle = 0
  return ev
end

-- ---------------------------------------------------------
-- Pesca: 1 o 3 carte dal mazzo agli scarti. Mazzo vuoto: gli
-- scarti tornano nel mazzo (costa punti). Eventi: { "draw", n } | { "recycle" }
-- ---------------------------------------------------------
function M.drawCards(g)
  if #g.stock == 0 then
    if #g.waste == 0 then return nil end
    push(g)
    for i = #g.waste, 1, -1 do g.stock[#g.stock + 1] = g.waste[i] end
    g.waste = {}
    g.fan = 0
    g.passes = g.passes + 1
    g.score = math.max(0, g.score + (S.SCORE_RECYCLE[g.draw] or 0))
    g.moves = g.moves + 1
    g.idle = g.idle + 1
    return { { "recycle" } }
  end
  push(g)
  local n = 0
  for _ = 1, g.draw do
    local c = table.remove(g.stock)
    if not c then break end
    g.waste[#g.waste + 1] = c
    n = n + 1
  end
  g.fan = g.draw == 1 and 1 or n
  g.moves = g.moves + 1
  g.idle = g.idle + 1
  return { { "draw", n } }
end

-- ---------------------------------------------------------
-- Suggerimenti: le mosse utili, dalla migliore. Servono a H e
-- alla demo. Niente mosse "avanti e indietro": una mossa tra
-- colonne si propone solo se scopre una carta, libera una colonna
-- o lascia andare in fondazione la carta di sotto.
--   { from, index, to }  oppure  { draw = true }
-- ---------------------------------------------------------
local function cycleLength(g)
  return math.ceil((#g.stock + #g.waste) / g.draw) + 1
end

function M.hints(g)
  local out = {}
  local function add(from, index, to, pri)
    out[#out + 1] = { from = from, index = index, to = to, pri = pri, n = #out }
  end
  -- Sorgenti: la cima degli scarti e ogni carta scoperta delle colonne
  local sources = {}
  if #g.waste > 0 then sources[#sources + 1] = { "w", #g.waste } end
  for c = 1, 7 do
    local col = g.tab[c]
    for i = col.down + 1, #col.cards do sources[#sources + 1] = { "t" .. c, i } end
  end
  for _, src in ipairs(sources) do
    local from, index = src[1], src[2]
    local list = M.list(g, from)
    local moving = slice(list, index)
    if #moving == 1 then
      for f = 1, 4 do
        if M.canPlace(g, moving, "f" .. f) then add(from, index, "f" .. f, 1) end
      end
    end
    for t = 1, 7 do
      local to = "t" .. t
      if to ~= from and M.canPlace(g, moving, to) then
        if from == "w" then
          add(from, index, to, 3)
        else
          local col = g.tab[tonumber(from:sub(2))]
          local empty = #g.tab[t].cards == 0
          if index == col.down + 1 and col.down > 0 then
            add(from, index, to, 2)                 -- scopre una carta
          elseif index == 1 and not empty then
            add(from, index, to, 4)                 -- libera una colonna
          elseif index > col.down + 1 then
            local under = col.cards[index - 1]       -- la carta di sotto va in fondazione?
            if under and M.canPlace(g, { under }, "f" .. under.s) then add(from, index, to, 2) end
          end
        end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.pri ~= b.pri then return a.pri < b.pri end
    return a.n < b.n
  end)
  if #g.stock + #g.waste > 0 and g.idle <= cycleLength(g) then out[#out + 1] = { draw = true } end
  return out
end

-- Bloccata: nessuna mossa utile e il mazzo ha già fatto un giro intero a vuoto
function M.stuck(g)
  if M.won(g) then return false end
  local h = M.hints(g)
  return #h == 0
end

function M.won(g)
  for i = 1, 4 do if #g.found[i] < 13 then return false end end
  return true
end

-- Auto-completamento: mazzo e scarti vuoti, tutto scoperto
function M.autoReady(g)
  if #g.stock > 0 or #g.waste > 0 or M.won(g) then return false end
  for c = 1, 7 do if g.tab[c].down > 0 then return false end end
  return true
end

-- Un passo: la carta più bassa che può salire in fondazione
function M.autoStep(g)
  local best
  for c = 1, 7 do
    local cards = g.tab[c].cards
    local top = cards[#cards]
    if top and M.canPlace(g, { top }, "f" .. top.s) and (not best or top.r < best.r) then
      best = { r = top.r, from = "t" .. c, index = #cards, to = "f" .. top.s }
    end
  end
  if not best then return nil end
  return M.move(g, best.from, best.index, best.to), best
end

-- Doppio clic / tasto F: dove mandare una carta? Prima la fondazione,
-- poi una colonna con carte, infine una colonna vuota.
function M.bestTarget(g, from, index)
  if not M.movable(g, from, index) then return nil end
  local list = M.list(g, from)
  if index == #list then
    for f = 1, 4 do
      if M.legal(g, from, index, "f" .. f) then return "f" .. f end
    end
  end
  local empty
  for t = 1, 7 do
    local to = "t" .. t
    if M.legal(g, from, index, to) then
      if #g.tab[t].cards > 0 then return to end
      -- un K che è già in fondo alla sua colonna non va spostato
      if not (from:sub(1, 1) == "t" and index == 1) then empty = empty or to end
    end
  end
  return empty
end

-- Bonus tempo alla vittoria
function M.timeBonus(seconds)
  return math.max(0, S.TIME_BONUS - math.floor(seconds))
end

-- Un passo della demo (e del "bot" dei test): la prima mossa suggerita
function M.botStep(g)
  local h = M.hints(g)[1]
  if not h then return nil end
  if h.draw then return M.drawCards(g), h end
  return M.move(g, h.from, h.index, h.to), h
end

return M
