-- =========================================================
-- games/nonogram/logic.lua – regole di NONOGRAM (niente love.*)
-- I numeri accanto a ogni riga e colonna dicono i blocchi di caselle
-- piene, nell'ordine. Ogni disegno si risolve ragionando una linea
-- alla volta (lo controlla tests/puzzles): quindi la soluzione è una.
-- =========================================================

local P = require("games.nonogram.pictures")

local M = { LEVELS = #P }

local function runs(get, n)
  local out, len = {}, 0
  for i = 1, n do
    if get(i) then len = len + 1
    elseif len > 0 then out[#out + 1] = len; len = 0 end
  end
  if len > 0 then out[#out + 1] = len end
  return out
end

-- s.cells[i]: 0 vuota, 1 piena, 2 con la crocetta
function M.load(level)
  local pic = P[level]
  local n = #pic.rows
  local s = { n = n, cells = {}, sol = {}, rows = {}, cols = {}, name = pic.name, moves = 0 }
  for y = 1, n do
    for x = 1, n do
      local i = (y - 1) * n + x
      s.cells[i], s.sol[i] = 0, pic.rows[y]:sub(x, x) == "#"
    end
  end
  for k = 1, n do
    s.rows[k] = runs(function(x) return s.sol[(k - 1) * n + x] end, n)
    s.cols[k] = runs(function(y) return s.sol[(y - 1) * n + k] end, n)
  end
  return s
end

local function same(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do if a[i] ~= b[i] then return false end end
  return true
end

-- La linea k (riga se row, sennò colonna) rispetta i suoi numeri?
function M.lineDone(s, row, k)
  local n = s.n
  local got = runs(function(j)
    return s.cells[row and (k - 1) * n + j or (j - 1) * n + k] == 1
  end, n)
  return same(got, row and s.rows[k] or s.cols[k])
end

function M.solved(s)
  for k = 1, s.n do
    if not (M.lineDone(s, true, k) and M.lineDone(s, false, k)) then return false end
  end
  return true
end

-- Risolve una linea: line[i] = 0 non si sa, 1 piena, 2 vuota.
-- Restituisce la linea con tutto ciò che è certo (nil se impossibile).
function M.solveLine(line, clue)
  local n, k = #line, #clue
  local can1, can2, memo = {}, {}, {}
  local function fit(pos, c)       -- da pos in poi ci stanno i blocchi c..k?
    if pos > n then return c > k end
    local key = pos * 64 + c
    if memo[key] ~= nil then return memo[key] end
    local ok = false
    if line[pos] ~= 1 and fit(pos + 1, c) then ok, can2[pos] = true, true end
    if c <= k then
      local last = pos + clue[c] - 1
      local free = last <= n
      for i = pos, math.min(last, n) do if line[i] == 2 then free = false end end
      if free and line[last + 1] ~= 1 and fit(last + 2, c + 1) then
        ok = true
        for i = pos, last do can1[i] = true end
        if last < n then can2[last + 1] = true end
      end
    end
    memo[key] = ok
    return ok
  end
  if not fit(1, 1) then return nil end
  local out = {}
  for i = 1, n do out[i] = (can1[i] and can2[i]) and 0 or (can1[i] and 1 or 2) end
  return out
end

-- Una mossa: prima toglie gli errori, poi applica il primo
-- ragionamento su una linea che aggiunge qualcosa
function M.step(s)
  local n, wrong = s.n, false
  for i = 1, n * n do
    if (s.cells[i] == 1 and not s.sol[i]) or (s.cells[i] == 2 and s.sol[i]) then s.cells[i] = 0; wrong = true end
  end
  if wrong then s.moves = s.moves + 1 return true end
  for _, row in ipairs({ true, false }) do
    for k = 1, n do
      local line, idx = {}, {}
      for j = 1, n do
        idx[j] = row and (k - 1) * n + j or (j - 1) * n + k
        line[j] = s.cells[idx[j]]
      end
      local out = M.solveLine(line, row and s.rows[k] or s.cols[k])
      local new = false
      for j = 1, n do
        if out and out[j] ~= 0 and line[j] == 0 then s.cells[idx[j]] = out[j]; new = true end
      end
      if new then s.moves = s.moves + 1 return true end
    end
  end
  return false
end

return M
