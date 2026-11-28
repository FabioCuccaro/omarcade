-- =========================================================
-- conf.lua
-- Scopo: configurazione della finestra, eseguita PRIMA di main.lua.
-- =========================================================

function love.conf(t)
  t.version = "11.5"            -- versione di LÖVE per cui è scritto il gioco
  t.identity = "omarcade"     -- nome della cartella dei salvataggi
  t.console = true              -- su Windows mostra la console per i print()
  t.window.title = "OMARCADE"
  t.window.icon = "assets/icon/omarcade.png"  -- icona della finestra (e nel launcher di Linux)
  t.window.msaa = 2             -- bordi lisci (si cambia in GRAPHICS > ANTIALIAS)
  t.window.width = 960
  t.window.height = 540
  t.window.vsync = 1
  t.window.resizable = true     -- la grafica si adatta (vedi main.lua)
  t.window.minwidth = 480
  t.window.minheight = 270
  t.window.highdpi = true       -- nitido anche sugli schermi Retina

  -- Telefono / tablet (vedi docs/android.md):
  --   * schermo intero: niente barre di Android sopra il gioco;
  --   * finestra "ridimensionabile": per SDL vuol dire che il telefono
  --     può girare in tutti i versi (rispettando il blocco della
  --     rotazione del telefono). Girandolo arriva love.resize e la
  --     tela passa da orizzontale a verticale (core/screen.lua);
  --     le schermate senza disegno verticale restano orizzontali,
  --     rimpicciolite.
  --   * highdpi su Android è sempre attivo: LÖVE disegna ai pixel
  --     veri dello schermo e i font sono già creati a quella densità.
  if love._os == "Android" or love._os == "iOS" then
    t.window.fullscreen = true
    t.window.resizable = true
    t.window.msaa = 2           -- basta e avanza a quella densità di pixel
  end
end

-- ---------------------------------------------------------
-- Solo per i test automatici (love game --frames N):
-- invece della schermata blu di errore, stampa l'errore ed esce con codice 1.
-- Giocando normalmente questo blocco non fa nulla.
-- ---------------------------------------------------------
if arg and table.concat(arg, " "):find("--frames", 1, true) then
  function love.errorhandler(msg)
    print("ERROR: " .. tostring(msg) .. debug.traceback("", 2))
    return function() return 1 end
  end
end

-- ---------------------------------------------------------
-- Windows: nitido anche con la scala dello schermo al 150-200%
-- (tipico dei monitor 4K).
-- Di suo LÖVE 11 su Windows NON dice al sistema di saper gestire i
-- DPI: allora Windows disegna la finestra piccola e poi la ingrandisce
-- come una foto, e tutto viene sfocato (anche rimpicciolendo la
-- finestra). Con questa chiamata, fatta PRIMA che si apra la finestra,
-- OmArcade riceve i pixel veri dello schermo e li disegna lui
-- (screen.lua e fonts.lua scalano tutto).
-- Se non funziona (Windows vecchio, LÖVE già "DPI aware") non fa nulla.
-- ---------------------------------------------------------
if love._os == "Windows" then
  pcall(function()
    local ffi = require("ffi")
    ffi.cdef [[
      int SetProcessDpiAwarenessContext(intptr_t value);
      int SetProcessDPIAware(void);
    ]]
    local user32 = ffi.load("user32")
    -- -4 = PER_MONITOR_AWARE_V2 (Windows 10 1703+); altrimenti il vecchio modo
    local ok, done = pcall(function() return user32.SetProcessDpiAwarenessContext(-4) ~= 0 end)
    if not (ok and done) then user32.SetProcessDPIAware() end
  end)
end
