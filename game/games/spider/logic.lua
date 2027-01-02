-- =========================================================
-- games/spider/logic.lua – le regole di Spider (due mazzi)
--   10 colonne (le prime 4 di 6 carte, le altre di 5), 50 carte nel
--   tallone (5 distribuzioni da 10). Si impila in ordine decrescente,
--   qualsiasi seme; si spostano insieme solo le file di un seme solo.
--   Una fila K..A dello stesso seme esce dal gioco; con otto si vince.
--   suits = 1, 2 o 4: quanti semi diversi (la difficoltà).
-- Una carta: { r, s, up, k } (k = numero unico, per l'animazione).
-- Niente love.* qui dentro (tests/spider).
-- =========================================================
local M = {}

function M.new(suits, shuffle)
  local deck = {}
  local list = suits == 1 and { 3 } or suits == 2 and { 3, 1 } or { 1, 2, 3, 4 }
  for i = 0, 103 do
    deck[#deck + 1] = { r = i % 13 + 1, s = list[math.floor(i / 13) % #list + 1], up = false, k = i + 1 }
  end
  shuffle(deck)
  local g = { cols = {}, stock = {}, done = {}, moves = 0, score = 500 }
  for c = 1, 10 do g.cols[c] = {} end
  for i = 1, 54 do
    local col = g.cols[(i - 1) % 10 + 1]
    col[#col + 1] = table.remove(deck)
  end
  for c = 1, 10 do g.cols[c][#g.cols[c]].up = true end
  g.stock = deck
  return g
end

-- Da index in su la colonna è una fila ordinata di un seme?
function M.movable(g, c, index)
  local col = g.cols[c]
  if not col[index] or not col[index].up then return false end
  for i = index + 1, #col do
    if col[i].s ~= col[i - 1].s or col[i].r ~= col[i - 1].r - 1 then return false end
  end
  return true
end

function M.legal(g, from, index, to)
  if from == to or not M.movable(g, from, index) then return false end
  local top = g.cols[to][#g.cols[to]]
  return not top or top.r == g.cols[from][index].r + 1
end

-- Scopre l'ultima carta e toglie le file complete
local function tidy(g, c)
  local col = g.cols[c]
  local n = #col
  if n >= 13 and col[n].r == 1 and col[n - 12].r == 13 and M.movable(g, c, n - 12) then
    local suit = col[n].s
    for _ = 1, 13 do table.remove(col) end
    g.done[#g.done + 1] = suit
    g.score = g.score + 100
  end
  if #col > 0 then col[#col].up = true end
end

function M.move(g, from, index, to)
  if not M.legal(g, from, index, to) then return false end
  local col = g.cols[from]
  for i = index, #col do
    g.cols[to][#g.cols[to] + 1] = col[i]
    col[i] = nil
  end
  g.moves, g.score = g.moves + 1, math.max(0, g.score - 1)
  tidy(g, to)
  tidy(g, from)
  return true
end

function M.canDeal(g)
  if #g.stock == 0 then return false, "empty" end
  for c = 1, 10 do if #g.cols[c] == 0 then return false, "gap" end end
  return true
end

function M.deal(g)
  if not M.canDeal(g) then return false end
  for c = 1, 10 do
    local card = table.remove(g.stock)
    card.up = true
    g.cols[c][#g.cols[c] + 1] = card
    tidy(g, c)
  end
  g.moves, g.score = g.moves + 1, math.max(0, g.score - 1)
  return true
end

-- Quanto è avanti la partita: file complete, carte scoperte, coppie
-- in fila dello stesso seme, colonne vuote (la demo guarda se cresce)
function M.progress(g)
  local v = #g.done * 100
  for c = 1, 10 do
    local col = g.cols[c]
    if #col == 0 then v = v + 3 end
    for i, card in ipairs(col) do
      local prev = col[i - 1]
      if not card.up then v = v - 5
      elseif prev and prev.up and prev.s == card.s and prev.r == card.r + 1 then v = v + 1 end
    end
  end
  return v
end

function M.won(g) return #g.done == 8 end

-- La mossa migliore per il suggerimento e la demo: { from, index, to }.
-- Conta solo le mosse che fanno progressi (niente avanti e indietro).
-- La "fotografia" delle colonne dopo una mossa: serve a non rifarla
function M.key(g, m)
  local out = {}
  for c = 1, 10 do
    local col = g.cols[c]
    local last = #col
    if m and c == m.from then last = m.index - 1 end
    for i = 1, last do out[#out + 1] = col[i].k end
    if m and c == m.to then
      for i = m.index, #g.cols[m.from] do out[#out + 1] = g.cols[m.from][i].k end
    end
    out[#out + 1] = 0
  end
  return table.concat(out, ",")
end

function M.best(g, seen)
  local best, bestV
  for from = 1, 10 do
    local col = g.cols[from]
    for index = 1, #col do
      if M.movable(g, from, index) then
        local card, below = col[index], col[index - 1]
        -- già sopra la carta giusta dello stesso seme: lasciarla lì
        local good = below and below.up and below.r == card.r + 1
        local same = good and below.s == card.s
        for to = 1, 10 do
          if M.legal(g, from, index, to) then
            local top = g.cols[to][#g.cols[to]]
            local v
            if top then
              if top.s == card.s then v = same and nil or 50 + top.r
              elseif not good then v = 10 + top.r end
            elseif index > 1 and not good then v = 5 + card.r end
            if v then
              if below and not below.up then v = v + 30 end
              if index == 1 then v = v + 20 end
              local m = { from = from, index = index, to = to }
              if (not bestV or v > bestV) and not (seen and seen[M.key(g, m)]) then best, bestV = m, v end
            end
          end
        end
      end
    end
  end
  if best or #g.stock == 0 then return best end
  -- con una colonna vuota non si distribuisce: ci va la carta in cima a un'altra
  for to = 1, 10 do
    if #g.cols[to] == 0 then
      for from = 1, 10 do
        local n = #g.cols[from]
        if n > 1 then return { from = from, index = n, to = to } end
      end
    end
  end
end

return M
