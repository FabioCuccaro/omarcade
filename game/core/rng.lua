-- =========================================================
-- core/rng.lua
-- Scopo: numeri casuali RIPETIBILI. Con lo stesso seme esce sempre la
-- stessa sequenza, su ogni computer: serve ai mondi generati (stesso
-- seme = stesso dungeon), ai test e ai salvataggi.
--
-- Tutto lo stato è UN numero (r.s): si salva insieme alla partita e,
-- ricaricando, il caso riprende da dov'era (niente "ricarico finché
-- mi va bene").
--
--   local r = Rng.new(1234)      -- oppure Rng.wrap(tabella con .s)
--   r:int(1, 6)   r:chance(0.3)   r:pick(lista)   r:shuffle(lista)
--   r:weighted({ rat = 3, bat = 1 }, { "rat", "bat" })
--
-- È il generatore "minimal standard" di Park e Miller: i prodotti
-- stanno sotto 2^53, quindi i numeri di Lua li fanno esatti.
-- =========================================================
local M = {}
M.__index = M

local MOD, MUL = 2147483647, 48271

function M.new(seed)
  local s = math.floor(math.abs(seed or 1)) % MOD
  if s == 0 then s = 1 end
  local r = setmetatable({ s = s }, M)
  for _ = 1, 4 do r:next() end   -- semi vicini: allontana subito le sequenze
  return r
end

-- Ridà i metodi a uno stato appena letto da un salvataggio
function M.wrap(t) return setmetatable(t, M) end

function M:next()
  self.s = (self.s * MUL) % MOD
  return self.s / MOD
end

-- Intero tra a e b, compresi
function M:int(a, b) return a + math.floor(self:next() * (b - a + 1)) end
function M:chance(p) return self:next() < p end
function M:pick(list) return list[self:int(1, #list)] end

function M:shuffle(list)
  for i = #list, 2, -1 do
    local j = self:int(1, i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end

-- Sceglie una chiave secondo il suo peso. L'ordine va dato a parte:
-- pairs() non ne garantisce uno, e lo stesso seme darebbe cose diverse.
function M:weighted(weights, order)
  local total = 0
  for _, k in ipairs(order) do total = total + (weights[k] or 0) end
  local x = self:next() * total
  for _, k in ipairs(order) do
    local w = weights[k] or 0
    if w > 0 then
      if x < w then return k end
      x = x - w
    end
  end
  for _, k in ipairs(order) do if (weights[k] or 0) > 0 then return k end end
end

return M
