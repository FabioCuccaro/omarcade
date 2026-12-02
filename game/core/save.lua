-- =========================================================
-- core/save.lua – scrivere un file di salvataggio senza perderlo in silenzio
--
--   Save.write("chesspuzzles-progress.txt", testo)  -> true | false
--
-- love.filesystem.write può fallire (disco pieno, cartella senza
-- permessi...). Se succede lo diciamo: una riga nel terminale e un
-- avviso arancione "SAVE FAILED" nella barra in alto, così non si
-- scopre solo al riavvio che record e progressi non ci sono più.
-- I dati restano in memoria: il prossimo salvataggio riprova.
--
-- Scrittura "atomica": prima un file temporaneo (<nome>.tmp), poi lo
-- si rinomina sopra quello vero. Se il gioco si chiude a metà resta il
-- file vecchio intero, mai uno troncato. Dove la rinomina non riesce
-- (Windows non rinomina sopra un file esistente) si scrive direttamente.
-- =========================================================

local M = {}

local function atomic(file, text)
  local tmp = file .. ".tmp"
  if not love.filesystem.write(tmp, text) then return false end
  local dir = love.filesystem.getSaveDirectory()
  if dir and dir ~= "" and os.rename(dir .. "/" .. tmp, dir .. "/" .. file) then return true end
  love.filesystem.remove(tmp)
  return false
end

function M.write(file, text)
  if atomic(file, text) then return true end
  local ok, err = love.filesystem.write(file, text)
  if ok then return true end
  print("SAVE FAILED: " .. file .. " (" .. tostring(err) .. ")")
  -- (core.ui si carica qui e non in cima: core/screen.lua usa questo
  -- modulo e core/ui.lua usa core/screen.lua)
  local okUi, Ui = pcall(require, "core.ui")
  if okUi and Ui.toast then Ui.toast("SAVE FAILED", 4) end
  return false
end

return M
