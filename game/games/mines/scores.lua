-- =========================================================
-- games/mines/scores.lua – i record (tempo migliore) per difficoltà
--
-- È la prima cosa della piattaforma che SALVA dati su disco.
-- love.filesystem scrive solo nella cartella dei salvataggi del
-- gioco (decisa da t.identity in conf.lua), mai altrove:
--   Linux:   ~/.local/share/love/omarcade/
--   Windows: %APPDATA%\LOVE\omarcade\
-- Il file è testo semplice, una riga per difficoltà:
--   facile 42.3
--   medio 187.0
-- Si può aprire e leggere (o "barare" cambiandolo!).
-- =========================================================

local Save = require("core.save")
local M = {}

local FILE = "mines-records.txt"

-- M.best["facile"] = secondi, oppure nil se non c'è ancora un record
M.best = {}

function M.load()
  M.best = {}
  if not love.filesystem.getInfo(FILE) then return end
  for line in love.filesystem.lines(FILE) do
    -- "%w+" = una parola, "[%d%.]+" = un numero con il punto
    local id, time = line:match("^(%w+)%s+([%d%.]+)")
    if id then M.best[id] = tonumber(time) end
  end
end

local function save()
  local lines = {}
  for id, time in pairs(M.best) do
    lines[#lines + 1] = string.format("%s %.1f", id, time)
  end
  table.sort(lines)   -- ordine fisso, così il file non cambia a caso
  Save.write(FILE, table.concat(lines, "\n") .. "\n")
end

-- ---------------------------------------------------------
-- Prova un tempo: se è il migliore lo salva e restituisce true.
-- ---------------------------------------------------------
function M.submit(id, time)
  if M.best[id] and M.best[id] <= time then return false end
  M.best[id] = time
  save()
  return true
end

return M
