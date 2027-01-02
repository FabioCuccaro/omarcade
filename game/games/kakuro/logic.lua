-- =========================================================
-- games/kakuro/logic.lua – regole di KAKURO (niente love.*)
-- Le cifre di ogni tratto bianco danno la somma scritta all'inizio,
-- senza ripetersi. Gli schemi (puzzles.lua) hanno una sola soluzione:
-- qui c'è anche il risolutore che lo controlla (tests/puzzles).
-- =========================================================

local Puzzles = require("games.kakuro.puzzles")

local M = { LEVELS = #Puzzles }

-- rows: "#" casella nera, cifra = casella bianca con la sua soluzione
function M.build(rows)
  local n = #rows
  local s = { n = n, white = {}, sol = {}, cells = {}, runs = {}, moves = 0 }
  for y = 1, n do
    for x = 1, n do
      local i, c = (y - 1) * n + x, rows[y]:sub(x, x)
      s.white[i] = c ~= "#"
      s.sol[i] = tonumber(c) or 0
      s.cells[i] = 0
    end
  end
  -- i tratti: across = orizzontale; head = la casella nera con la somma
  for _, across in ipairs({ true, false }) do
    local d = across and 1 or n
    for i = 1, n * n do
      local first = s.white[i] and (across and ((i - 1) % n == 0 or not s.white[i - 1])
        or (not across and (i <= n or not s.white[i - n])))
      if first then
        local run = { across = across, head = i - d, sum = 0, cells = {} }
        local j = i
        while j <= n * n and s.white[j] and (not across or math.floor((j - 1) / n) == math.floor((i - 1) / n)) do
          run.cells[#run.cells + 1] = j
          run.sum = run.sum + s.sol[j]
          j = j + d
        end
        s.runs[#s.runs + 1] = run
      end
    end
  end
  return s
end

function M.load(level) return M.build(Puzzles[level]) end

-- "ok" pieno e giusto · "bad" ripetizione o somma sbagliata · nil a metà
function M.runState(s, run)
  local seen, sum, empty = {}, 0, false
  for _, i in ipairs(run.cells) do
    local v = s.cells[i]
    if v == 0 then empty = true
    elseif seen[v] then return "bad"
    else seen[v], sum = true, sum + v end
  end
  if sum > run.sum or (not empty and sum ~= run.sum) then return "bad" end
  return not empty and "ok" or nil
end

function M.solved(s)
  for _, run in ipairs(s.runs) do if M.runState(s, run) ~= "ok" then return false end end
  return true
end

function M.set(s, i, v)
  if not s.white[i] or s.cells[i] == v then return false end
  s.cells[i] = v
  s.moves = s.moves + 1
  return true
end

-- Una mossa giusta: corregge una cifra sbagliata, sennò riempie la
-- casella vuota nel tratto più avanti
function M.step(s)
  for i = 1, s.n * s.n do
    if s.cells[i] ~= 0 and s.cells[i] ~= s.sol[i] then return M.set(s, i, s.sol[i]) end
  end
  local best, free = nil, 99
  for _, run in ipairs(s.runs) do
    local n, at = 0, nil
    for _, i in ipairs(run.cells) do if s.cells[i] == 0 then n, at = n + 1, at or i end end
    if at and n < free then best, free = at, n end
  end
  return best ~= nil and M.set(s, best, s.sol[best])
end

-- Quante soluzioni ha lo schema (si ferma a 2). "budget" limita i
-- tentativi: nil se non fa in tempo. Il secondo valore è la prima
-- soluzione diversa da quella scritta.
function M.count(s, budget)
  local n = s.n
  local of = {}
  for _, run in ipairs(s.runs) do
    for _, i in ipairs(run.cells) do of[i] = of[i] or {}; table.insert(of[i], run) end
  end
  -- tutte le combinazioni di cifre diverse: per lunghezza e somma
  local combos = {}
  local function comb(from, mask, len, sum)
    if len > 0 then
      local key = len * 100 + sum
      combos[key] = combos[key] or {}
      table.insert(combos[key], mask)
    end
    for d = from, 9 do comb(d + 1, mask + 2 ^ d, len + 1, sum + d) end
  end
  comb(1, 0, 0, 0)
  local function has(m, d) return math.floor(m / 2 ^ d) % 2 == 1 end
  local val, found, other, tries = {}, 0, nil, 0
  local function candidates(i)
    local ok = { true, true, true, true, true, true, true, true, true }
    for _, run in ipairs(of[i]) do
      local used, sum = {}, 0
      for _, j in ipairs(run.cells) do if val[j] then used[val[j]], sum = true, sum + val[j] end end
      local allow = {}
      for _, mask in ipairs(combos[#run.cells * 100 + run.sum] or {}) do
        local fits = true
        for d in pairs(used) do fits = fits and has(mask, d) end
        if fits then for d = 1, 9 do if has(mask, d) and not used[d] then allow[d] = true end end end
      end
      for d = 1, 9 do ok[d] = ok[d] and allow[d] end
    end
    local list = {}
    for d = 1, 9 do if ok[d] then list[#list + 1] = d end end
    return list
  end
  local function search()
    local best, list = nil, nil
    for i = 1, n * n do
      if s.white[i] and not val[i] then
        local c = candidates(i)
        if #c == 0 then return end
        if not list or #c < #list then best, list = i, c end
        if #c == 1 then break end
      end
    end
    if not best then
      found = found + 1
      for i = 1, n * n do
        if s.white[i] and val[i] ~= s.sol[i] then
          other = {}
          for k, v in pairs(val) do other[k] = v end
          break
        end
      end
      return
    end
    for _, d in ipairs(list) do
      tries = tries + 1
      if budget and tries > budget then return end
      val[best] = d
      search()
      val[best] = nil
      if found >= 2 then return end
    end
  end
  search()
  if budget and tries > budget then return nil end
  return found, other
end

function M.test(check)
  for level = 1, M.LEVELS do
    check(M.count(M.load(level)) == 1, "kakuro " .. level .. ": non ha una soluzione sola")
  end
end

return M
