-- =========================================================
-- tests/migrate – prova automatica di core/migrate.lua
-- Il vecchio nome salvava in "arcade-fabio", il nuovo in "omarcade".
-- Qui usiamo due cartelle di prova (mai quelle vere):
--   1) la vecchia ha dei record, la nuova è vuota -> si copiano tutti
--   2) si rilancia -> la nuova ha già i dati, non si tocca niente
--   3) la vecchia resta (è il backup)
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/migrate
package.path = "./game/?.lua;" .. package.path
local Migrate = require("core.migrate")

local OLD, NEW = "omarcade-test-old", "omarcade-test-new"
local ok = true
local function check(cond, msg)
  if not cond then ok = false; print("FAIL: " .. msg) end
end

-- svuota la cartella di salvataggio dell'identità attuale
local function wipe(dir)
  dir = dir or ""
  for _, name in ipairs(love.filesystem.getDirectoryItems(dir)) do
    local path = dir == "" and name or (dir .. "/" .. name)
    if love.filesystem.getRealDirectory(path) == love.filesystem.getSaveDirectory() then
      if love.filesystem.getInfo(path, "directory") then wipe(path) end
      love.filesystem.remove(path)
    end
  end
end

function love.load()
  -- la vecchia cartella, con un record, un file in una sottocartella e dati binari
  love.filesystem.setIdentity(OLD)
  wipe()
  love.filesystem.write("snake-scores.txt", "best=42\n")
  love.filesystem.createDirectory("shots")
  love.filesystem.write("shots/a.bin", "\0\1\2\255")
  -- la nuova, vuota
  love.filesystem.setIdentity(NEW)
  wipe()

  check(Migrate.run(OLD) == 2, "dovevano essere copiati 2 file")
  check(love.filesystem.getIdentity() == NEW, "l'identità deve tornare quella nuova")
  check(love.filesystem.read("snake-scores.txt") == "best=42\n", "record non copiato")
  check(love.filesystem.read("shots/a.bin") == "\0\1\2\255", "file binario rovinato")
  -- i file del gioco (main.lua dei test) non sono salvataggi
  check(love.filesystem.getRealDirectory("main.lua") ~= love.filesystem.getSaveDirectory(),
    "copiato anche un file del gioco")

  -- seconda volta: la nuova ha già i dati, non si sovrascrive niente
  love.filesystem.write("snake-scores.txt", "best=99\n")
  check(Migrate.run(OLD) == 0, "la seconda volta non deve copiare")
  check(love.filesystem.read("snake-scores.txt") == "best=99\n", "record nuovo sovrascritto")

  -- la vecchia resta com'era
  love.filesystem.setIdentity(OLD)
  check(love.filesystem.read("snake-scores.txt") == "best=42\n", "la vecchia cartella è cambiata")

  -- niente vecchia cartella: non succede niente
  wipe()
  love.filesystem.setIdentity(NEW)
  wipe()
  check(Migrate.run(OLD) == 0, "senza vecchi dati non c'è niente da copiare")

  -- tetti di byte: il file troppo grosso resta, i piccoli passano finché c'è posto
  local maxFile, maxTotal = Migrate.MAX_FILE, Migrate.MAX_TOTAL
  Migrate.MAX_FILE, Migrate.MAX_TOTAL = 100, 150
  love.filesystem.setIdentity(OLD)
  love.filesystem.write("big.bin", string.rep("x", 101))
  love.filesystem.write("a.txt", string.rep("a", 60))
  love.filesystem.write("b.txt", string.rep("b", 70))
  love.filesystem.write("c.txt", string.rep("c", 80))
  love.filesystem.setIdentity(NEW)
  check(Migrate.run(OLD) == 2, "con i tetti dovevano passare solo 2 file")
  check(love.filesystem.read("a.txt") and love.filesystem.read("b.txt"), "i file piccoli non sono passati")
  check(not love.filesystem.getInfo("big.bin"), "copiato un file oltre MAX_FILE")
  check(not love.filesystem.getInfo("c.txt"), "superato MAX_TOTAL")
  Migrate.MAX_FILE, Migrate.MAX_TOTAL = maxFile, maxTotal

  -- pulizia
  love.filesystem.setIdentity(OLD); wipe()
  love.filesystem.setIdentity(NEW); wipe()

  print(ok and "MIGRATE OK" or "MIGRATE FAILED")
  love.event.quit(ok and 0 or 1)
end
