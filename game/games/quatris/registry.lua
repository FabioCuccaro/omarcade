-- =========================================================
-- games/quatris/registry.lua
-- Gli stati di Quatris (menu, play) si richiamano a vicenda:
-- init.lua li mette qui, e loro li leggono al momento del cambio.
-- (Stesso trucco degli altri giochi, per evitare i require circolari.)
-- =========================================================

return {}
