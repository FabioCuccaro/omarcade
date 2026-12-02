-- =========================================================
-- core/history.lua
-- Scopo: la "macchina del tempo" dei giochi a mosse. Una pila di
-- stati (fotografie) con un cursore che può tornare indietro (UNDO)
-- e andare avanti (REDO). Usata da CRATES, LIGHTS e SLIDE.
--
--   local History = require("core.history")
--   local h = History.new(stato, copia)   -- copia(s) fa una copia vera
--   h:push(stato)        -- dopo ogni mossa: fotografa lo stato nuovo
--   s = h:undo()         -- lo stato di prima (una copia), o nil
--   s = h:redo()         -- di nuovo avanti, o nil se non c'è
--   s = h:reset()        -- torna all'inizio, ma come mossa nuova:
--                        -- con UNDO si recupera quello che c'era
--   h:canUndo(), h:canRedo(), h:size(), h:index()
--   s = h:at(i)          -- lo stato numero i senza muovere il cursore
--   s = h:seek(i)        -- salta allo stato i (riavvolgere a scatti)
--
-- Le regole che contano:
--   - una mossa nuova dopo qualche UNDO butta via il "futuro"
--     (come in un editor di testo): REDO non c'è più;
--   - chi chiama riceve sempre COPIE, così modificare lo stato in
--     gioco non cambia le fotografie salvate;
--   - limit (facoltativo) tiene solo gli ultimi N stati.
-- Niente love.* qui dentro: si prova nei test (tests/history).
-- =========================================================

local M = {}
M.__index = M

-- copia profonda di tabelle semplici (numeri, stringhe, tabelle)
function M.deepcopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = M.deepcopy(x) end
  return out
end

-- uguaglianza profonda (per non fotografare due volte lo stesso RESET)
function M.deepequal(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, x in pairs(a) do if not M.deepequal(x, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

function M.new(state, copy, limit)
  local h = setmetatable({ copy = copy or M.deepcopy, limit = limit }, M)
  h.first = h.copy(state)          -- l'inizio, anche se limit taglia la pila
  h.states = { h.copy(state) }
  h.pos = 1
  return h
end

function M:push(state)
  for i = #self.states, self.pos + 1, -1 do self.states[i] = nil end
  self.states[#self.states + 1] = self.copy(state)
  self.pos = #self.states
  if self.limit and #self.states > self.limit then
    table.remove(self.states, 1)
    self.pos = self.pos - 1
  end
end

function M:canUndo() return self.pos > 1 end
function M:canRedo() return self.pos < #self.states end
function M:size() return #self.states end
function M:index() return self.pos end

function M:current() return self.copy(self.states[self.pos]) end

function M:at(i)
  local s = self.states[i]
  return s and self.copy(s) or nil
end

function M:undo()
  if not self:canUndo() then return nil end
  self.pos = self.pos - 1
  return self:current()
end

function M:redo()
  if not self:canRedo() then return nil end
  self.pos = self.pos + 1
  return self:current()
end

function M:seek(i)
  i = math.max(1, math.min(#self.states, i))
  self.pos = i
  return self:current()
end

-- RESET come mossa: lo stato iniziale torna in cima alla pila.
-- Se siamo già sullo stato iniziale non aggiunge nulla.
function M:reset()
  if M.deepequal(self.states[self.pos], self.first) then return self:current() end
  self:push(self.first)
  return self:current()
end

return M
