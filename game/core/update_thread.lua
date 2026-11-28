-- =========================================================
-- core/update_thread.lua – il "lavoratore" di core/update.lua
-- Gira in un thread di LÖVE: può aspettare git per secondi
-- senza bloccare la finestra.
--
-- Riceve: il canale per rispondere + i comandi da eseguire in fila.
-- Per ogni comando manda { step, ok, out }; al primo che fallisce
-- si ferma. Alla fine manda { done = true }.
-- =========================================================

local channel = ...
local commands = { select(2, ...) }

-- Esegue un comando e dice se è andato bene.
-- io.popen in LuaJIT non restituisce il codice di uscita, quindi
-- facciamo stampare un segnale alla shell: "&& echo @@OK" scrive
-- @@OK solo se il comando è riuscito (vale sia in sh sia in cmd).
local function run(cmd)
  local p = io.popen("(" .. cmd .. ") 2>&1 && echo @@OK")
  if not p then return false, "cannot run commands" end
  local out = p:read("*a") or ""
  p:close()
  local ok = out:find("@@OK%s*$") ~= nil
  out = out:gsub("@@OK%s*$", "")
  return ok, out
end

for i, cmd in ipairs(commands) do
  local ok, out = run(cmd)
  channel:push({ step = i, ok = ok, out = out })
  if not ok then break end
end
channel:push({ done = true })
