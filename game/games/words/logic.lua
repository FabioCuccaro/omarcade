-- =========================================================
-- games/words/logic.lua – le regole di WORDS, senza grafica né
-- suoni: nessuna chiamata a love.*
--
-- Una partita:
--   g = { level, secret, rows = { { word, marks } }, current, over, won }
--   marks[i] = "exact"   lettera giusta al posto giusto
--              "present" lettera nella parola, ma altrove
--              "absent"  lettera che non c'è (o non ce n'è un'altra)
-- Le parole stanno minuscole; la grafica le scrive maiuscole.
-- =========================================================

local S     = require("games.words.settings")
local Words = require("games.words.wordlist")

local M = {}

-- ---------------------------------------------------------
-- Le liste, spezzate una volta sola
-- ---------------------------------------------------------
M.answers, M.valid = {}, {}
for w in Words.ANSWERS:gmatch("%a+") do M.answers[#M.answers + 1] = w; M.valid[w] = true end
for w in Words.EXTRA:gmatch("%a+") do M.valid[w] = true end

function M.isWord(w) return M.valid[w] == true end

-- ---------------------------------------------------------
-- La risposta a un tentativo. Le lettere doppie contano giuste:
-- prima si segnano le "exact", poi le "present" usando solo le
-- lettere del segreto non ancora prese.
-- ---------------------------------------------------------
function M.score(guess, secret)
  local marks, left = {}, {}
  for i = 1, #secret do
    local s, c = secret:sub(i, i), guess:sub(i, i)
    if c == s then marks[i] = "exact" else left[s] = (left[s] or 0) + 1 end
  end
  for i = 1, #secret do
    if not marks[i] then
      local c = guess:sub(i, i)
      if (left[c] or 0) > 0 then
        marks[i] = "present"
        left[c] = left[c] - 1
      else
        marks[i] = "absent"
      end
    end
  end
  return marks
end

local function pickSecret(rng)
  return M.answers[math.min(#M.answers, math.floor(rng() * #M.answers) + 1)]
end

function M.new(level, rng, secret)
  return { level = level, secret = secret or pickSecret(rng), rows = {}, current = "", over = false, won = false }
end

-- ---------------------------------------------------------
-- Scrivere e cancellare (restituiscono true se è cambiato qualcosa)
-- ---------------------------------------------------------
function M.type(g, letter)
  if g.over or #g.current >= S.LETTERS then return false end
  letter = letter:lower()
  if not letter:match("^%l$") then return false end
  g.current = g.current .. letter
  return true
end

function M.delete(g)
  if g.over or #g.current == 0 then return false end
  g.current = g.current:sub(1, -2)
  return true
end

local ORD = { "1ST", "2ND", "3RD", "4TH", "5TH" }

-- ---------------------------------------------------------
-- HARD: gli indizi già visti vanno usati. Restituisce il motivo
-- (testo per l'avviso) se il tentativo non li rispetta, o nil.
-- ---------------------------------------------------------
function M.hardProblem(g, word)
  for _, row in ipairs(g.rows) do
    for i = 1, S.LETTERS do
      if row.marks[i] == "exact" and word:sub(i, i) ~= row.word:sub(i, i) then
        return ORD[i] .. " LETTER MUST BE " .. row.word:sub(i, i):upper()
      end
    end
    -- le "present" (e le exact) di quella riga: quante volte almeno
    local need = {}
    for i = 1, S.LETTERS do
      if row.marks[i] ~= "absent" then
        local c = row.word:sub(i, i)
        need[c] = (need[c] or 0) + 1
      end
    end
    for c, n in pairs(need) do
      local _, have = word:gsub(c, "")
      if have < n then return "GUESS MUST CONTAIN " .. c:upper() end
    end
  end
  return nil
end

-- ---------------------------------------------------------
-- INVIO. Restituisce:
--   "ignored"            partita finita
--   "invalid", motivo    tentativo che non conta (nessuna riga usata)
--   "row" | "won" | "lost"
-- ---------------------------------------------------------
function M.submit(g)
  if g.over then return "ignored" end
  local w = g.current
  if #w < S.LETTERS then return "invalid", "NOT ENOUGH LETTERS" end
  if not M.isWord(w) then return "invalid", "NOT IN WORD LIST" end
  if g.level.hard then
    local why = M.hardProblem(g, w)
    if why then return "invalid", why end
  end
  g.rows[#g.rows + 1] = { word = w, marks = M.score(w, g.secret) }
  g.current = ""
  if w == g.secret then
    g.over, g.won = true, true
    return "won"
  elseif #g.rows >= g.level.tries then
    g.over = true
    return "lost"
  end
  return "row"
end

-- ---------------------------------------------------------
-- Il colore di ogni tasto: il meglio che si sa di quella lettera
-- (upto: solo le prime righe, per l'animazione)
-- ---------------------------------------------------------
local RANK = { absent = 1, present = 2, exact = 3 }
function M.keyStates(g, upto)
  local out = {}
  for r, row in ipairs(g.rows) do
    if upto and r > upto then break end
    for i = 1, S.LETTERS do
      local c, m = row.word:sub(i, i), row.marks[i]
      if not out[c] or RANK[m] > RANK[out[c]] then out[c] = m end
    end
  end
  return out
end

-- ---------------------------------------------------------
-- Le parole segrete ancora possibili dopo le righe giocate
-- ---------------------------------------------------------
local function same(a, b)
  for i = 1, #a do if a[i] ~= b[i] then return false end end
  return true
end

function M.candidates(g)
  local list = {}
  for _, w in ipairs(M.answers) do
    local ok = true
    for _, row in ipairs(g.rows) do
      if not same(M.score(row.word, w), row.marks) then ok = false break end
    end
    if ok then list[#list + 1] = w end
  end
  return list
end

-- La demo: una parola d'apertura, poi una a caso tra le possibili
function M.demoGuess(g, rng)
  if #g.rows == 0 then return S.OPENERS[math.min(#S.OPENERS, math.floor(rng() * #S.OPENERS) + 1)] end
  local list = M.candidates(g)
  if #list == 0 then return g.secret end
  return list[math.min(#list, math.floor(rng() * #list) + 1)]
end

-- ---------------------------------------------------------
-- Salvataggio di una partita a metà: "segreto parola parola ..."
-- ---------------------------------------------------------
function M.encode(g)
  local parts = { g.secret }
  for _, row in ipairs(g.rows) do parts[#parts + 1] = row.word end
  return table.concat(parts, " ")
end

-- Restituisce nil se il testo non è una partita valida e ancora aperta
function M.decode(level, text)
  local words = {}
  for w in (text or ""):gmatch("%S+") do words[#words + 1] = w end
  local secret = table.remove(words, 1)
  if not secret or #secret ~= S.LETTERS or not M.isWord(secret) then return nil end
  local g = M.new(level, nil, secret)
  for _, w in ipairs(words) do
    if #w ~= S.LETTERS or not M.isWord(w) then return nil end
    g.current = w
    local res = M.submit(g)
    if res ~= "row" then return nil end
  end
  return g
end

return M
