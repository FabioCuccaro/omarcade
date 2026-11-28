-- =========================================================
-- core/migrate.lua – porta i salvataggi dal vecchio nome
-- Scopo: la piattaforma si chiamava "Arcade" e i record stavano
-- nella cartella di LÖVE "arcade-fabio". Ora si chiama OmArcade e la
-- cartella è "omarcade" (t.identity in conf.lua). Al primo avvio
-- copiamo tutto dalla vecchia cartella alla nuova, così non si perde
-- nessun record.
--
-- Regole:
--   * si copia solo se la cartella nuova è ancora vuota (mai due volte,
--     mai sopra record nuovi);
--   * la vecchia cartella resta com'è: è il backup
--     (tools/install-linux.sh --remove --purge cancella entrambe);
--   * funziona su ogni sistema (Linux, Windows...), perché usa solo
--     love.filesystem.
--
-- Come: love.filesystem vede UNA cartella di salvataggio alla volta,
-- quella dell'"identità". Quindi: identità vecchia -> leggi i file ->
-- identità nuova -> scrivili.
-- =========================================================

local M = {}

M.OLD = "arcade-fabio"

-- I file (con il percorso) che stanno davvero nella cartella dei
-- salvataggi. love.filesystem mostra anche i file del gioco: quelli
-- li riconosciamo perché la loro "cartella vera" è un'altra.
local function savedFiles(dir, out)
  local save = love.filesystem.getSaveDirectory()
  for _, name in ipairs(love.filesystem.getDirectoryItems(dir)) do
    local path = dir == "" and name or (dir .. "/" .. name)
    if love.filesystem.getRealDirectory(path) == save then
      local info = love.filesystem.getInfo(path)
      if info and info.type == "directory" then
        savedFiles(path, out)
      elseif info and info.type == "file" then
        out[#out + 1] = path
      end
    end
  end
  return out
end

-- Restituisce quanti file ha copiato (0 se non c'era niente da fare)
function M.run(old)
  old = old or M.OLD
  local new = love.filesystem.getIdentity()
  if not new or new == old then return 0 end
  if #savedFiles("", {}) > 0 then return 0 end   -- la nuova ha già i suoi dati

  local copied, data = 0, {}
  local ok = pcall(function()
    love.filesystem.setIdentity(old)
    for _, path in ipairs(savedFiles("", {})) do
      data[#data + 1] = { path = path, bytes = love.filesystem.read(path) }
    end
  end)
  love.filesystem.setIdentity(new)   -- in ogni caso si torna alla nuova
  if not ok then return 0 end

  for _, f in ipairs(data) do
    if f.bytes then
      local dir = f.path:match("^(.*)/[^/]*$")
      if dir then love.filesystem.createDirectory(dir) end
      if love.filesystem.write(f.path, f.bytes) then copied = copied + 1 end
    end
  end
  if copied > 0 then
    print(string.format("Saves: copied %d files from %s to %s", copied, old, new))
  end
  return copied
end

return M
