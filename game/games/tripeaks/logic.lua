-- =========================================================
-- games/tripeaks/logic.lua – le regole di TriPeaks
--   28 carte a tre cime, 23 nel tallone, 1 negli scarti. Una carta
--   libera va sugli scarti se è di un punto sopra o sotto quella in
--   cima. wrap = K e A si toccano. La serie di carte prese senza
--   pescare vale 1, 2, 3... punti; ogni cima tolta +15.
-- Niente love.* qui dentro (tests/tripeaks).
-- =========================================================
local M = {}

-- Posti: x in mezze carte (0..18), riga 1..4
M.SPOT = {}
for _, x in ipairs({ 3, 9, 15 }) do M.SPOT[#M.SPOT + 1] = { x = x, row = 1 } end
for _, x in ipairs({ 2, 4, 8, 10, 14, 16 }) do M.SPOT[#M.SPOT + 1] = { x = x, row = 2 } end
for i = 0, 8 do M.SPOT[#M.SPOT + 1] = { x = 1 + i * 2, row = 3 } end
for i = 0, 9 do M.SPOT[#M.SPOT + 1] = { x = i * 2, row = 4 } end

-- chi copre chi: le due carte della riga sotto, mezza carta a sinistra e a destra
local COVER = {}
for i, a in ipairs(M.SPOT) do
  COVER[i] = {}
  for j, b in ipairs(M.SPOT) do
    if b.row == a.row + 1 and math.abs(b.x - a.x) == 1 then COVER[i][#COVER[i] + 1] = j end
  end
end
M.COVER = COVER

function M.new(wrap, shuffle)
  local deck = {}
  for s = 1, 4 do for r = 1, 13 do deck[#deck + 1] = { r = r, s = s, k = #deck + 1 } end end
  shuffle(deck)
  local g = { peaks = {}, stock = {}, waste = {}, wrap = wrap, streak = 0, score = 0, removed = 0 }
  for i = 1, 28 do g.peaks[i] = deck[i] end
  for i = 29, 51 do g.stock[#g.stock + 1] = deck[i] end
  g.waste[1] = deck[52]
  return g
end

function M.free(g, i)
  if not g.peaks[i] then return false end
  for _, j in ipairs(COVER[i]) do if g.peaks[j] then return false end end
  return true
end

function M.fits(g, a, b)
  local d = math.abs(a.r - b.r)
  return d == 1 or (g.wrap and d == 12)
end

function M.play(g, i)
  if not M.free(g, i) or not M.fits(g, g.peaks[i], g.waste[#g.waste]) then return false end
  g.waste[#g.waste + 1] = g.peaks[i]
  g.peaks[i] = false
  g.removed = g.removed + 1
  g.streak = g.streak + 1
  g.score = g.score + g.streak + (i <= 3 and 15 or 0)
  return true
end

function M.draw(g)
  if #g.stock == 0 then return false end
  g.waste[#g.waste + 1] = table.remove(g.stock)
  g.streak = 0
  return true
end

function M.won(g) return g.removed == 28 end

-- La carta da prendere: quella che poi ne lascia prendere di più
function M.best(g)
  local function chain(top, used, depth)
    local best = 0
    if depth >= 5 then return 0 end
    for i = 28, 1, -1 do
      local c = g.peaks[i]
      if c and not used[i] and M.fits(g, c, top) then
        local open = true
        for _, j in ipairs(COVER[i]) do if g.peaks[j] and not used[j] then open = false end end
        if open then
          used[i] = true
          best = math.max(best, 1 + chain(c, used, depth + 1))
          used[i] = nil
        end
      end
    end
    return best
  end
  local pick, pickV
  for i = 1, 28 do
    if M.free(g, i) and M.fits(g, g.peaks[i], g.waste[#g.waste]) then
      local v = chain(g.peaks[i], { [i] = true }, 1) * 10 + M.SPOT[i].row
      if not pickV or v > pickV then pick, pickV = i, v end
    end
  end
  return pick
end

function M.stuck(g) return not M.won(g) and #g.stock == 0 and not M.best(g) end

return M
