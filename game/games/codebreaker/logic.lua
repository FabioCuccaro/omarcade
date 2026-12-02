-- =========================================================
-- games/codebreaker/logic.lua – le regole, senza disegno né suoni
-- (le prova tests/codebreaker).
--
-- Il computer sceglie un codice segreto di N pioli (simboli 1..6).
-- Tu provi un codice; per ogni tentativo la risposta dice:
--   exact = pioli giusti al posto giusto      (segnalino arancione)
--   near  = simboli giusti ma al posto sbagliato (segnalino vuoto)
-- Indovini tutto entro i tentativi: vinto.
-- =========================================================

local M = {}

-- Un codice a caso (rng() in [0, 1)); senza ripetizioni se il
-- livello non le vuole
function M.secret(level, rng)
  local code, pool = {}, {}
  for s = 1, level.symbols do pool[s] = s end
  for i = 1, level.pegs do
    if level.repeats then
      code[i] = math.min(level.symbols, math.floor(rng() * level.symbols) + 1)
    else
      local k = math.min(#pool, math.floor(rng() * #pool) + 1)
      code[i] = table.remove(pool, k)
    end
  end
  return code
end

-- La risposta a un tentativo: exact, near
function M.score(secret, guess)
  local exact, near = 0, 0
  local restS, restG = {}, {}
  for i = 1, #secret do
    if guess[i] == secret[i] then
      exact = exact + 1
    else
      restS[secret[i]] = (restS[secret[i]] or 0) + 1
      if guess[i] then restG[guess[i]] = (restG[guess[i]] or 0) + 1 end
    end
  end
  for s, n in pairs(restG) do near = near + math.min(n, restS[s] or 0) end
  return exact, near
end

function M.new(level, rng, secret)
  return {
    level = level,
    secret = secret or M.secret(level, rng),
    rows = {},             -- { guess = {...}, exact, near }
    current = {},          -- il tentativo che stai componendo
    cursor = 1,
    over = false, won = false,
  }
end

-- Un tentativo è valido se è completo e (senza ripetizioni) non ne ha
function M.valid(g, guess)
  guess = guess or g.current
  for i = 1, g.level.pegs do if not guess[i] then return false, "FILL ALL PEGS" end end
  if not g.level.repeats then
    local seen = {}
    for i = 1, g.level.pegs do
      if seen[guess[i]] then return false, "NO REPEATS AT EASY" end
      seen[guess[i]] = true
    end
  end
  return true
end

-- Mette un simbolo al cursore; il cursore va avanti al primo vuoto
function M.put(g, symbol)
  if g.over then return false end
  g.current[g.cursor] = symbol
  for k = 1, g.level.pegs do
    local i = (g.cursor + k - 1) % g.level.pegs + 1
    if not g.current[i] then g.cursor = i return true end
  end
  g.cursor = math.min(g.level.pegs, g.cursor + 1)
  return true
end

-- Cancella: il piolo al cursore, o se è vuoto quello prima
function M.delete(g)
  if g.over then return false end
  if not g.current[g.cursor] and g.cursor > 1 then g.cursor = g.cursor - 1 end
  if not g.current[g.cursor] then return false end
  g.current[g.cursor] = nil
  return true
end

-- Conferma il tentativo. Restituisce "invalid" (con il motivo),
-- "row", "won" o "lost"
function M.submit(g)
  if g.over then return "ignored" end
  local ok, why = M.valid(g)
  if not ok then return "invalid", why end
  local guess = {}
  for i = 1, g.level.pegs do guess[i] = g.current[i] end
  local exact, near = M.score(g.secret, guess)
  g.rows[#g.rows + 1] = { guess = guess, exact = exact, near = near }
  g.current, g.cursor = {}, 1
  if exact == g.level.pegs then
    g.over, g.won = true, true
    return "won"
  end
  if #g.rows >= g.level.tries then
    g.over = true
    return "lost"
  end
  return "row"
end

-- ---------------------------------------------------------
-- Demo: sceglie a caso un codice ancora possibile, cioè che
-- avrebbe dato le stesse risposte a tutti i tentativi fatti.
-- (Con 6 simboli e 5 pioli sono al massimo 7776 codici: si fa.)
-- ---------------------------------------------------------
local function allCodes(level)
  local list, code = {}, {}
  local function rec(i)
    if i > level.pegs then
      local ok = true
      if not level.repeats then
        local seen = {}
        for k = 1, level.pegs do
          if seen[code[k]] then ok = false break end
          seen[code[k]] = true
        end
      end
      if ok then
        local c = {}
        for k = 1, level.pegs do c[k] = code[k] end
        list[#list + 1] = c
      end
      return
    end
    for s = 1, level.symbols do code[i] = s; rec(i + 1) end
  end
  rec(1)
  return list
end

function M.candidates(g)
  local out = {}
  for _, c in ipairs(allCodes(g.level)) do
    local ok = true
    for _, row in ipairs(g.rows) do
      local e, n = M.score(c, row.guess)
      if e ~= row.exact or n ~= row.near then ok = false break end
    end
    if ok then out[#out + 1] = c end
  end
  return out
end

-- Gli stessi candidati, ricordati finché non cambia il numero di
-- tentativi (la demo li mostra a ogni disegno)
function M.candidatesCache(g)
  if not g.cache or g.cache.n ~= #g.rows then
    g.cache = { n = #g.rows, list = M.candidates(g) }
  end
  return g.cache.list
end

function M.demoGuess(g, rng)
  local list = M.candidatesCache(g)
  return list[math.min(#list, math.floor(rng() * #list) + 1)], #list
end

return M
