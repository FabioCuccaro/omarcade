-- =========================================================
-- games/breakout/registry.lua
-- Gli stati di Breakout (menu, play) si richiamano a vicenda:
-- init.lua li mette qui, e loro li leggono al momento del cambio.
-- (Stesso trucco di Pong, per evitare i require circolari.)
-- =========================================================

return {}
