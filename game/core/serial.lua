-- =========================================================
-- core/serial.lua
-- Scopo: trasformare una tabella in testo e viceversa, per salvare
-- partite complicate (mappa, nemici, inventario...) in un colpo solo.
--
--   Save.write("delve-run.txt", Serial.encode(stato))
--   local stato = Serial.decode(testo)      -- nil se il file è rovinato
--
-- Si salvano numeri, stringhe, booleani e tabelle dentro tabelle (chiavi
-- numeriche o stringhe). Niente funzioni, niente tabelle che contengono
-- sé stesse; una tabella usata in due posti torna come due copie.
--
-- Il testo si legge con un lettore scritto a mano, NON con load(): un
-- file di salvataggio modificato non può mai eseguire codice.
--
-- Formato: n12.5;  s5:ciao!  T  F  { chiave valore chiave valore }
-- Le liste sono più corte: [ valore valore ]
-- =========================================================
local M = {}

-- Lista = chiavi 1..n senza buchi. (#t da solo non basta: con dei buchi
-- può valere quanto il numero di chiavi anche se una sta più avanti)
local function isList(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  for i = 1, n do if t[i] == nil then return false end end
  return true
end

local function put(out, v)
  local k = type(v)
  if k == "number" then
    out[#out + 1] = "n" .. string.format(v == math.floor(v) and "%.0f" or "%.17g", v) .. ";"
  elseif k == "string" then out[#out + 1] = "s" .. #v .. ":" .. v
  elseif k == "boolean" then out[#out + 1] = v and "T" or "F"
  elseif k == "table" then
    if isList(v) then
      out[#out + 1] = "["
      for _, x in ipairs(v) do put(out, x) end
      out[#out + 1] = "]"
    else
      out[#out + 1] = "{"
      for key, x in pairs(v) do put(out, key); put(out, x) end
      out[#out + 1] = "}"
    end
  else
    error("Serial: non so salvare un valore di tipo " .. k)
  end
end

function M.encode(v)
  local out = {}
  put(out, v)
  return table.concat(out)
end

local MAX_DEPTH = 40

-- Legge un valore da s alla posizione i. Restituisce valore, posizione dopo.
local function get(s, i, depth)
  if depth > MAX_DEPTH then error("troppo profondo") end
  local c = s:sub(i, i)
  if c == "n" then
    local j = s:find(";", i, true)
    local n = j and tonumber(s:sub(i + 1, j - 1))
    if not n then error("numero") end
    return n, j + 1
  elseif c == "s" then
    local j = s:find(":", i, true)
    local len = j and tonumber(s:sub(i + 1, j - 1))
    if not len or len < 0 or j + len > #s then error("stringa") end
    return s:sub(j + 1, j + len), j + len + 1
  elseif c == "T" then return true, i + 1
  elseif c == "F" then return false, i + 1
  elseif c == "[" then
    local t = {}
    i = i + 1
    while s:sub(i, i) ~= "]" do t[#t + 1], i = get(s, i, depth + 1) end
    return t, i + 1
  elseif c == "{" then
    local t = {}
    i = i + 1
    while s:sub(i, i) ~= "}" do
      local k, v
      k, i = get(s, i, depth + 1)
      v, i = get(s, i, depth + 1)
      t[k] = v
    end
    return t, i + 1
  end
  error("carattere inatteso")
end

function M.decode(s)
  if type(s) ~= "string" then return nil end
  local ok, v, after = pcall(get, s, 1, 1)
  if not ok or after ~= #s + 1 then return nil end   -- rovinato o troncato
  return v
end

return M
