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
-- Tetti di byte: i salvataggi veri sono pochi KB. Un file più grande di
-- MAX_FILE si salta; quando il totale supererebbe MAX_TOTAL ci si ferma.
-- I file si copiano dal più piccolo, così i record passano per primi.
M.MAX_FILE = 4 * 1024 * 1024
M.MAX_TOTAL = 16 * 1024 * 1024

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

-- Copia i salvataggi entro i tetti MAX_FILE e MAX_TOTAL (quelli oltre
-- restano solo nella vecchia cartella).
-- Restituisce quanti file ha copiato (0 se non c'era niente da fare)
function M.run(old)
  old = old or M.OLD
  local new = love.filesystem.getIdentity()
  if not new or new == old then return 0 end
  if #savedFiles("", {}) > 0 then return 0 end   -- la nuova ha già i suoi dati

  local copied, data, skipped = 0, {}, 0
  local ok = pcall(function()
    love.filesystem.setIdentity(old)
    local files = {}
    for _, path in ipairs(savedFiles("", {})) do
      local info = love.filesystem.getInfo(path)
      files[#files + 1] = { path = path, size = info and info.size or math.huge }
    end
    table.sort(files, function(a, b) return a.size < b.size end)
    local total = 0
    for _, f in ipairs(files) do
      if f.size > M.MAX_FILE or total + f.size > M.MAX_TOTAL then
        skipped = skipped + 1
      else
        local bytes = love.filesystem.read(f.path)
        if bytes then
          total = total + #bytes
          data[#data + 1] = { path = f.path, bytes = bytes }
        end
      end
    end
  end)
  love.filesystem.setIdentity(new)   -- in ogni caso si torna alla nuova
  if not ok then return 0 end
  if skipped > 0 then
    print(string.format("Saves: %d files left in %s (too big to copy)", skipped, old))
  end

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
