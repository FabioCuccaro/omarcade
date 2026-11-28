-- =========================================================
-- games/connect4/registry.lua
-- Gli stati di Connect 4 (menu, play) si richiamano a vicenda:
-- init.lua li mette qui, e loro li leggono al momento del cambio.
-- (Stesso trucco di Pong, per evitare i require circolari.)
-- =========================================================

return {}
