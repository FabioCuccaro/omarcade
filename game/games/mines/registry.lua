-- =========================================================
-- games/mines/registry.lua
-- Gli stati del Campo minato (menu, play) si richiamano a vicenda:
-- init.lua li mette qui, e loro li leggono al momento del cambio.
-- (Stesso trucco di Pong e Tris, per evitare i require circolari.)
-- =========================================================

return {}
