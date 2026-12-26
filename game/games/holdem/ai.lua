-- =========================================================
-- games/holdem/ai.lua – come gioca il computer
--   Ai.choose(g, p) -> "fold" | "call" | "raise", totale
--
-- Non bara: guarda solo le SUE due carte e quello che vedono tutti
-- (carte comuni, puntate, fiches). tests/holdem lo controlla
-- cambiando le carte degli altri: la mossa non deve cambiare.
--
-- L'idea è la stessa a ogni livello:
--   1) quanto spesso vinco? (Hands.equity: mani giocate a caso)
--   2) quanto mi costa? Vedere 50 per un piatto di 150 conviene se
--      vinco più di 50 / 200 = 25% delle volte ("pot odds")
--   3) forte -> punta; abbastanza -> vede; no -> passa, o ogni tanto
--      bluffa
-- EASY   stima male, vede quasi tutto, punta solo con mani grosse
-- NORMAL stima benino, aspetta le carte buone, crede che gli altri
--        abbiano due carte qualsiasi
-- PRO    capisce che chi rilancia ha carte buone, sfrutta la
--        posizione, ruba i bui, punta più forte e bluffa di più
-- Il carattere di ogni avversario (S.SEATS) sposta un po' le soglie.
-- =========================================================
local Hands = require("games.holdem.hands")
local Logic = require("games.holdem.logic")
local S     = require("games.holdem.settings")

local M = {}

M.EASY, M.NORMAL, M.PRO = 1, 2, 3

-- Un totale valido vicino a "want". Se resterebbero poche fiches, tutte.
local function size(o, want)
  local a = math.floor(want / S.CHIP + 0.5) * S.CHIP
  a = math.max(o.min, math.min(o.max, a))
  if a > o.max * 0.65 then a = o.max end
  return a
end

-- Posizione: 0 = parla per primo dopo il flop, 1 = per ultimo
local function position(g, p)
  local n, before = 0, 0
  for i = 1, #g.seats do
    local q = (g.button - 1 + i) % #g.seats + 1
    if Logic.inHand(g.seats[q]) then
      n = n + 1
      if q == p then before = n end
    end
  end
  return n > 1 and (before - 1) / (n - 1) or 1
end

-- Quanto sono buone, almeno, le mani degli altri a giudicare da come
-- hanno puntato (solo PRO)
local function floors(g, p)
  local out = {}
  for q, s in ipairs(g.seats) do
    if q ~= p and Logic.inHand(s) then
      out[#out + 1] = s.heat == 0 and 0 or s.heat == 1 and 0.45 or s.heat <= 3 and 0.6 or 0.78
    end
  end
  return out
end

-- ---------------------------------------------------------
-- Prima del flop: conta il voto delle due carte (Hands.preflop)
-- ---------------------------------------------------------
local function preflop(g, p, level, o, who)
  local s, rng = g.seats[p], g.rng
  local bb = Logic.blinds(g)[2]
  local q = Hands.preflop(s.cards[1], s.cards[2])
  local all = s.stack + s.bet
  local pot = Logic.pot(g)
  local odds = o.call / (pot + o.call)
  -- in pochi al tavolo valgono anche mani più deboli
  local short = (#S.SEATS - Logic.alive(g)) * 0.09 + who.loose

  if level == M.EASY then
    if o.raise and q > 0.95 and rng:chance(0.6) then return "raise", size(o, g.bet + 2 * bb) end
    if o.call == 0 then return "call" end
    local need = 0.22 - short + math.min(0.6, 1.3 * o.call / all)
    if q > need then return "call" end
    return "fold"
  end

  local pos = position(g, p)
  local pro = level == M.PRO

  if g.raises == 0 then
    local open = (pro and 0.66 - 0.36 * pos or 0.82 - 0.06 * pos) - short
    if o.raise and q > open then
      -- pochi bui davanti: o tutto o niente
      if all <= (pro and 10 or 6) * bb then
        if q > open + 0.04 then return "raise", o.max end
      else
        local limpers = math.max(0, (pot - 1.5 * bb) / bb)
        return "raise", size(o, (2.5 + limpers) * bb)
      end
    end
    if o.call == 0 then return "call" end
    if q > (pro and open - 0.05 or 0.5 - short) and all > 9 * bb then return "call" end
    return "fold"
  end

  -- qualcuno ha rilanciato
  local top = 0.955 - who.aggro * 0.1 - short * 0.25
  if o.raise and q > top and g.raises < 4 then
    if all <= 14 * bb or g.raises >= 2 then return "raise", o.max end
    return "raise", size(o, g.bet * 3)
  end
  if o.call == 0 then return "call" end
  if pro then
    local e = Hands.equity(s.cards, g.board, Logic.contenders(g) - 1, S.SIMS, rng, floors(g, p))
    -- fuori posizione si vince meno di quanto dicano le carte
    local margin = 0.05 - 0.05 * pos - who.loose * 0.4
    if e > odds + margin and (q > 0.45 or odds < 0.2) then return "call" end
  else
    local need = 0.72 - short + 0.22 * math.min(1, o.call / all * 2) + 0.08 * (g.raises - 1)
    if odds < 0.18 then need = need - 0.2 end
    if q > need then return "call" end
  end
  return "fold"
end

-- ---------------------------------------------------------
-- Dal flop in poi: conta la probabilità di vincere
-- ---------------------------------------------------------
local function postflop(g, p, level, o, who)
  local s, rng = g.seats[p], g.rng
  local foes = Logic.contenders(g) - 1
  local pot = Logic.pot(g)
  local e = Hands.equity(s.cards, g.board, foes, S.SIMS, rng, level == M.PRO and floors(g, p) or nil)
  e = e + (rng:next() - 0.5) * ({ 0.3, 0.14, 0 })[level]   -- la stima è più o meno sicura
  -- da 0 (come gli altri) a 1 (vinco di sicuro)
  local fair = 1 / (foes + 1)
  local x = (e - fair) / (1 - fair)
  local pos = position(g, p)

  if o.call == 0 then
    if not o.raise then return "call" end
    local need = ({ 0.68, 0.45, 0.4 })[level] - who.aggro * 0.4 - (level == M.PRO and 0.08 * pos or 0)
    if x > need then
      -- ogni tanto una mano enorme si nasconde
      if x > 0.9 and g.street < 4 and rng:chance(0.25) then return "call" end
      return "raise", size(o, pot * ((level == M.PRO and 0.7 or 0.45) + 0.4 * rng:next()))
    end
    -- bluff: meglio contro pochi, per ultimo, e con qualche speranza
    local bluff = ({ 0.02, 0.07, 0.16 })[level] * who.bluff * (0.5 + pos) / foes
    if e > 0.25 and g.street < 4 then bluff = bluff * 1.8 end
    if rng:chance(bluff) then return "raise", size(o, pot * (0.4 + 0.3 * rng:next())) end
    return "call"
  end

  local odds = o.call / (pot + o.call)
  -- chi punta tanto di solito ha qualcosa
  local doubt = level == M.NORMAL and 0.05 * g.raises + 0.12 * math.min(1, o.call / pot)
    or level == M.PRO and 0.03 * g.raises + 0.10 * math.min(1, o.call / pot) or 0
  local ee = e - doubt
  local strong = ({ 0.82, 0.68, 0.62 })[level] - who.aggro * 0.3 + 0.08 * (g.raises - 1)
  if o.raise and (ee - fair) / (1 - fair) > strong and g.raises < 4 then
    return "raise", size(o, g.bet + (pot + o.call) * (0.6 + 0.4 * rng:next()))
  end
  if ee > odds + ({ -0.1, 0.02, 0 })[level] - who.loose * 0.3 then return "call" end
  -- rilancio in bluff, raro
  if level == M.PRO and o.raise and g.raises == 1 and foes == 1 and rng:chance(0.05 * who.bluff) then
    return "raise", size(o, g.bet + pot * 0.8)
  end
  return "fold"
end

-- level è facoltativo (i test fanno sedere livelli diversi allo
-- stesso tavolo): di solito è quello della partita
function M.choose(g, p, level)
  p = p or g.turn
  level = level or g.level
  local o = Logic.options(g)
  local what, amount = (g.street == 1 and preflop or postflop)(g, p, level, o, S.SEATS[p])
  if what == "fold" and o.call == 0 then what = "call" end
  if what == "raise" and not o.raise then what = "call" end
  return what, amount
end

return M
