-- =========================================================
-- games/domino/logic.lua – domino "con pescata", doppio sei
--
-- Una tessera è { a, b }. s.chain è la fila sul tavolo, già girata
-- (chain[i][2] == chain[i+1][1]). s.lacks[p] = i numeri che p ha
-- dimostrato di non avere (ha dovuto pescare o passare).
-- Mosse: { i = tessera in mano, left = true|false }, { draw = true },
-- { pass = true }, { next = true } (mano finita). Si vince a 100 punti.
-- =========================================================
local Rng = require("core.rng")

local M = {}
M.breathe = function() end
M.TARGET = 100

local function deal(s)
  local r = Rng.wrap({ s = s.seed })
  local tiles = {}
  for a = 0, 6 do for b = a, 6 do tiles[#tiles + 1] = { a, b } end end
  r:shuffle(tiles)
  s.hand = { {}, {} }
  for i = 1, 14 do table.insert(s.hand[(i - 1) % 2 + 1], table.remove(tiles)) end
  s.yard, s.chain, s.passes, s.over, s.lacks = tiles, {}, 0, false, { {}, {} }
  s.first = 0            -- dove sta in chain la prima tessera posata
  s.seed = r.s
end

function M.new(mode, seed)
  local s = { turn = 1, pts = { 0, 0 }, round = 1, note = "",
              seed = Rng.new(seed or (os.time() + math.floor(((love and love.timer.getTime()) or os.clock()) * 1000))).s }
  deal(s)
  return s
end

local function tiles(list)
  local out = {}
  for i, t in ipairs(list) do out[i] = { t[1], t[2] } end
  return out
end

local function copy(s)
  return { turn = s.turn, pts = { s.pts[1], s.pts[2] }, round = s.round, note = s.note, seed = s.seed,
    hand = { tiles(s.hand[1]), tiles(s.hand[2]) }, yard = tiles(s.yard), chain = tiles(s.chain),
    passes = s.passes, over = s.over, first = s.first,
    lacks = { { unpack(s.lacks[1], 0, 6) }, { unpack(s.lacks[2], 0, 6) } } }
end

function M.ends(s)
  if #s.chain == 0 then return nil end
  return s.chain[1][1], s.chain[#s.chain][2]
end

-- Le mosse di chi tocca
function M.moves(s)
  if s.over then return { { next = true } } end
  local out, l, r = {}, M.ends(s)
  for i, t in ipairs(s.hand[s.turn]) do
    if not l then
      out[#out + 1] = { i = i, left = false }
    else
      if t[1] == r or t[2] == r then out[#out + 1] = { i = i, left = false } end
      if (t[1] == l or t[2] == l) and (l ~= r or not (t[1] == r or t[2] == r)) then out[#out + 1] = { i = i, left = true } end
    end
  end
  if #out == 0 then out[1] = #s.yard > 0 and { draw = true } or { pass = true } end
  return out
end

local function pips(hand)
  local n = 0
  for _, t in ipairs(hand) do n = n + t[1] + t[2] end
  return n
end
M.pips = pips

local function endRound(s, winner, points, why)
  if winner > 0 then s.pts[winner] = s.pts[winner] + points end
  s.over, s.winner = true, winner
  s.note = why
end

function M.play(s, mv)
  local n = copy(s)
  local p = n.turn
  if mv.next then
    n.round = n.round + 1
    -- comincia chi non ha cominciato la mano prima
    n.turn = n.round % 2 == 1 and 1 or 2
    n.note = ""
    deal(n)
  elseif mv.draw or mv.pass then
    local l, r = M.ends(n)
    if l then n.lacks[p][l], n.lacks[p][r] = true, true end
    if mv.draw then
      local t = table.remove(n.yard)
      table.insert(n.hand[p], t)
      n.lacks[p][t[1]], n.lacks[p][t[2]] = nil, nil
      n.note = "DREW A TILE"
    else
      n.passes, n.turn, n.note = n.passes + 1, 3 - p, "PASS"
      if n.passes >= 2 then          -- bloccata: vince chi ha meno punti in mano
        local a, b = pips(n.hand[1]), pips(n.hand[2])
        local w = a < b and 1 or b < a and 2 or 0
        endRound(n, w, math.abs(a - b), "BLOCKED · " .. a .. " VS " .. b)
      end
    end
  else
    local t = table.remove(n.hand[p], mv.i)
    local l, r = M.ends(n)
    if not l then
      n.chain[1], n.first = t, 1
    elseif mv.left then
      if t[2] ~= l then t = { t[2], t[1] } end
      table.insert(n.chain, 1, t)
      n.first = n.first + 1
    else
      if t[1] ~= r then t = { t[2], t[1] } end
      n.chain[#n.chain + 1] = t
    end
    n.passes, n.note = 0, ""
    if #n.hand[p] == 0 then
      endRound(n, p, pips(n.hand[3 - p]), "DOMINO!")
    else
      n.turn = 3 - p
    end
  end
  return n
end

function M.score(s) return s.pts[1], s.pts[2] end

function M.result(s)
  for p = 1, 2 do
    if s.pts[p] >= M.TARGET then return { winner = p, why = s.pts[1] .. " - " .. s.pts[2] .. " POINTS" } end
  end
end

-- Il computer guarda solo la sua mano, il tavolo e chi ha pescato
function M.ai(s, level, random)
  random = random or math.random
  local moves = M.moves(s)
  if #moves == 1 or level == 1 then return moves[random(#moves)] end
  local p, best, bestV = s.turn, moves[1], -math.huge
  local l, r = M.ends(s)
  for _, mv in ipairs(moves) do
    local t = s.hand[p][mv.i]
    local v = t[1] + t[2] + (t[1] == t[2] and 6 or 0)
    if level == 3 then
      local nl, nr = l, r
      if not l then nl, nr = t[1], t[2]
      elseif mv.left then nl = t[1] == l and t[2] or t[1]
      else nr = t[1] == r and t[2] or t[1] end
      local mine = 0
      for i, u in ipairs(s.hand[p]) do
        if i ~= mv.i then
          for _, e in ipairs({ nl, nr }) do
            if u[1] == e or u[2] == e then mine = mine + 1 end
          end
        end
      end
      v = v + mine * 4
      if s.lacks[3 - p][nl] then v = v + 5 end
      if s.lacks[3 - p][nr] then v = v + 5 end
    end
    if v > bestV then best, bestV = mv, v end
  end
  return best
end

return M
