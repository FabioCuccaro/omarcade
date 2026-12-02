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
-- =========================================================

local M = {}

function M.write(file, text)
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
