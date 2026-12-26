-- =========================================================
-- core/platform.lua
-- Scopo: sapere UNA volta sola su che cosa gira OmArcade.
--
--   Platform.os      "Linux", "Windows", "OS X", "Android", "iOS"
--   Platform.mobile  true su telefono / tablet (Android, iOS)
--   Platform.touch   true se si gioca con le dita: sempre sui
--                    telefoni, e anche su un PC appena arriva un
--                    tocco vero (schermo touch). Serve a scegliere
--                    la legenda in basso (TAP / DRAG invece di tasti).
--
-- Su Android LÖVE fa già due cose da solo:
--   * il tasto (o il gesto) INDIETRO arriva come il tasto "escape",
--     quindi "indietro" funziona come ESC ovunque;
--   * un tocco arriva ANCHE come clic del mouse (tasto 1), quindi i
--     giochi che si giocano col mouse si giocano anche col dito.
-- =========================================================

local M = {}

-- love.system c'è sempre (anche nei test senza finestra);
-- love._os è lo stesso valore, disponibile perfino in conf.lua.
M.os = (love.system and love.system.getOS()) or love._os or "Linux"
M.mobile = (M.os == "Android" or M.os == "iOS")
M.touch = M.mobile

-- Solo per gli screenshot su PC: --touch mostra la legenda "da telefono"
function M.fakeTouch()
  M.touch = true
end

-- Solo per i test su PC: --phone usa anche la tela del telefono
-- (va chiamata prima di caricare i giochi)
function M.fakePhone()
  M.touch, M.mobile = true, true
end

-- Un tocco vero (main.lua lo chiama da love.touchpressed)
function M.sawTouch()
  M.touch = true
end

-- Piccola vibrazione (solo telefono; sul PC non fa nulla)
function M.buzz(seconds)
  if M.mobile and love.system.vibrate then
    love.system.vibrate(seconds or 0.02)
  end
end

return M
