-- =========================================================
-- games/pong/registry.lua
-- Scopo: un "elenco" condiviso degli stati del gioco.
-- Perché serve: menu -> play -> gameover -> menu formano un cerchio.
-- Se ogni file facesse require() dell'altro, Lua andrebbe in loop.
-- Invece main.lua riempie questa tabella una volta sola, e gli stati
-- la leggono al momento del cambio (es. Registry.play).
-- =========================================================

return {}
