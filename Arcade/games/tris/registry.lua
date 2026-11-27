-- =========================================================
-- games/tris/registry.lua
-- Gli stati del Tris (menu, play, gameover) si richiamano a vicenda:
-- init.lua li mette qui, e loro li leggono al momento del cambio.
-- (Stesso trucco di Pong, per evitare i require circolari.)
-- =========================================================

return {}
