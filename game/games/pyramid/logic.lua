-- =========================================================
-- games/pyramid/logic.lua – le regole di Pyramid
--   28 carte a piramide (7 righe), 24 nel tallone. Si tolgono coppie
--   di carte libere che fanno 13 (il K da solo). Libera = nessuna
--   carta sopra. Si usa anche la carta in cima agli scarti.
--   passes = quante volte si può girare il tallone.
-- Niente love.* qui dentro (tests/pyramid).
-- =========================================================
local M = {}

function M.new(passes, shuffle)
  local deck = {}
  for s = 1, 4 do for r = 1, 13 do deck[#deck + 1] = { r = r, s = s, k = #deck + 1 } end end
  shuffle(deck)
  local g = { pyr = {}, stock = {}, waste = {}, pass = 1, passes = passes, removed = 0 }
  for i = 1, 28 do g.pyr[i] = deck[i] end
  for i = 29, 52 do g.stock[#g.stock + 1] = deck[i] end
  return g
end

-- indice 1..28 -> riga (1..7) e posto nella riga
function M.place(i)
  local row = 1
  while i > row do i = i - row; row = row + 1 end
  return row, i
end

function M.free(g, i)
  if not g.pyr[i] then return false end
  local row = M.place(i)
  if row == 7 then return true end
  return not g.pyr[i + row] and not g.pyr[i + row + 1]
end

-- La carta in un posto: 1..28 piramide, "w" scarti (se è libera)
function M.at(g, p)
  if p == "w" then return g.waste[#g.waste] end
  return M.free(g, p) and g.pyr[p] or nil
end

local function take(g, p)
  if p == "w" then table.remove(g.waste)
  else g.pyr[p] = false; g.removed = g.removed + 1 end
end

-- Toglie un K (b = nil) o due carte che fanno 13
function M.remove(g, a, b)
  local ca, cb = M.at(g, a), b and M.at(g, b)
  if not ca then return false end
  if not b then
    if ca.r ~= 13 then return false end
    take(g, a)
    return true
  end
  if a == b or not cb or ca.r + cb.r ~= 13 then return false end
  take(g, a)
  take(g, b)
  return true
end

-- Gira una carta dal tallone (o rigira gli scarti)
function M.draw(g)
  if #g.stock > 0 then
    g.waste[#g.waste + 1] = table.remove(g.stock)
    return true
  end
  if g.pass >= g.passes or #g.waste == 0 then return false end
  while #g.waste > 0 do g.stock[#g.stock + 1] = table.remove(g.waste) end
  g.pass = g.pass + 1
  return true
end

function M.won(g) return g.removed == 28 end

-- Una mossa possibile { a, b } oppure nil
function M.best(g)
  local spots = {}
  for i = 28, 1, -1 do if M.free(g, i) then spots[#spots + 1] = i end end
  if #g.waste > 0 then spots[#spots + 1] = "w" end
  for _, a in ipairs(spots) do
    if M.at(g, a).r == 13 then return { a = a } end
  end
  for x = 1, #spots do
    for y = x + 1, #spots do
      if M.at(g, spots[x]).r + M.at(g, spots[y]).r == 13 then return { a = spots[x], b = spots[y] } end
    end
  end
end

function M.stuck(g)
  return not M.won(g) and not M.best(g) and #g.stock == 0 and (g.pass >= g.passes or #g.waste == 0)
end

return M
