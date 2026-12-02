-- =========================================================
-- core/registry.lua
-- Scopo: un "elenco" condiviso, riempito UNA volta da main.lua.
--   Registry.launcher = lo stato del menu della piattaforma
--   Registry.games    = la lista dei giochi (vedi games/*/init.lua)
--
-- Perché serve: il launcher apre un gioco e il gioco, con ESC,
-- torna al launcher. Se i due file facessero require() l'uno
-- dell'altro, Lua andrebbe in loop. Invece leggono questa
-- tabella al momento del cambio (es. Registry.launcher).
--   Registry.current  = la scheda del gioco aperto (per RULES)
-- Ogni gioco ha poi il suo registry.lua per i propri stati.
-- =========================================================

return { launcher = nil, games = {}, current = nil }
