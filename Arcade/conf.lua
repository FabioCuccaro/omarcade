-- =========================================================
-- conf.lua
-- Scopo: configurazione della finestra, eseguita PRIMA di main.lua.
-- =========================================================

function love.conf(t)
  t.version = "11.5"            -- versione di LÖVE per cui è scritto il gioco
  t.identity = "arcade-fabio"     -- nome della cartella dei salvataggi
  t.console = true              -- su Windows mostra la console per i print()
  t.window.title = "ARCADE"
  t.window.icon = "assets/icon/arcade.png"  -- icona della finestra (e nel launcher di Linux)
  t.window.msaa = 4             -- bordi delle manopole più lisci
  t.window.width = 960
  t.window.height = 540
  t.window.vsync = 1
  t.window.resizable = true     -- la grafica si adatta (vedi main.lua)
  t.window.minwidth = 480
  t.window.minheight = 270
  t.window.highdpi = true       -- nitido anche sugli schermi Retina
end

-- ---------------------------------------------------------
-- Solo per i test automatici (love Arcade --frames N):
-- invece della schermata blu di errore, stampa l'errore ed esce con codice 1.
-- Giocando normalmente questo blocco non fa nulla.
-- ---------------------------------------------------------
if arg and table.concat(arg, " "):find("--frames", 1, true) then
  function love.errorhandler(msg)
    print("ERROR: " .. tostring(msg) .. debug.traceback("", 2))
    return function() return 1 end
  end
end
