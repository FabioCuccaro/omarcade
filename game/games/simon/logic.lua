-- =========================================================
-- games/simon/logic.lua – le regole di Simon, senza love.*
-- (così tests/simon le prova senza finestra)
--
-- Una partita è una tabella:
--   seq  = { 3, 1, 4, ... }  la sequenza da ripetere (pad 1..4)
--   pos  = quale passo della sequenza devi premere adesso
--   done = la sequenza più lunga che hai già ripetuto giusta (il punteggio)
--   over = true dopo un errore o un tempo scaduto
--   wrong = il pad sbagliato premuto (nil se è scaduto il tempo)
--
-- Ciclo di un round:  extend()  ->  il gioco mostra seq
--                     press() x #seq  ->  "round"  ->  extend() ...
-- =========================================================

local M = {}

M.PADS = 4

function M.new()
  return { seq = {}, pos = 1, done = 0, over = false, wrong = nil }
end

-- ---------------------------------------------------------
-- Aggiunge un pad a caso in fondo alla sequenza e riparte dal primo.
-- rng() dà un numero tra 0 e 1. maxRepeat (opzionale) evita che lo
-- stesso pad esca più di maxRepeat volte di fila.
-- ---------------------------------------------------------
function M.extend(g, rng, maxRepeat)
  local pad = math.floor(rng() * M.PADS) + 1
  if pad > M.PADS then pad = M.PADS end
  local n = #g.seq
  if maxRepeat and n >= maxRepeat then
    local same = true
    for i = n - maxRepeat + 1, n do
      if g.seq[i] ~= g.seq[n] then same = false end
    end
    if same and pad == g.seq[n] then
      pad = pad % M.PADS + 1      -- il pad dopo, in senso orario
    end
  end
  g.seq[n + 1] = pad
  g.pos = 1
  return pad
end

-- Il pad che il giocatore deve premere adesso
function M.expected(g)
  if g.over then return nil end
  return g.seq[g.pos]
end

-- ---------------------------------------------------------
-- Il giocatore preme un pad. Restituisce:
--   "ok"      giusto, la sequenza continua
--   "round"   giusto ed era l'ultimo: round finito
--   "wrong"   sbagliato: partita finita
--   "ignored" partita finita o sequenza vuota
-- ---------------------------------------------------------
function M.press(g, pad)
  if g.over or g.pos > #g.seq then return "ignored" end
  if pad ~= g.seq[g.pos] then
    g.over, g.wrong = true, pad
    return "wrong"
  end
  g.pos = g.pos + 1
  if g.pos > #g.seq then
    g.done = #g.seq
    return "round"
  end
  return "ok"
end

-- Tempo scaduto: conta come errore, senza pad sbagliato
function M.timeout(g)
  if g.over then return "ignored" end
  g.over, g.wrong = true, nil
  return "timeout"
end

-- ---------------------------------------------------------
-- Tempi della sequenza per una velocità e una lunghezza:
-- restituisce on, gap (secondi). speed = { on, gap },
-- speedup = lista { len, k } in ordine (vedi settings.lua).
-- ---------------------------------------------------------
function M.tempo(speed, len, speedup)
  local k = 1
  for _, s in ipairs(speedup or {}) do
    if len >= s.len then k = s.k end
  end
  return speed.on * k, speed.gap * k
end

-- Note al secondo mentre il gioco mostra la sequenza
function M.rate(speed, len, speedup)
  local on, gap = M.tempo(speed, len, speedup)
  return 1 / (on + gap)
end

-- =========================================================
-- Free play: il pattern sono gli ultimi pad suonati (al massimo max);
-- il sequencer lo ripete in loop un passo alla volta.
-- =========================================================
function M.record(pattern, pad, max)
  pattern[#pattern + 1] = pad
  while #pattern > max do table.remove(pattern, 1) end
  return #pattern
end

-- Il passo successivo del loop (1..n), dopo "step"
function M.nextStep(step, n)
  if n == 0 then return 0 end
  return step % n + 1
end

return M
