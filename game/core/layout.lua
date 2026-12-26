-- =========================================================
-- core/layout.lua
-- Scopo: le misure dello "strumento", UGUALI per tutti i giochi.
-- Ogni gioco disegna su una tela virtuale (vedi core/screen.lua)
-- e usa lo stesso display bianco al centro: così la piattaforma
-- sembra un solo oggetto con tante "app".
-- Le misure del gioco vero e proprio (racchette, griglia...)
-- stanno invece nel settings.lua di ogni gioco.
--
-- Due "forme" della tela:
--   * orizzontale 960x540 (telefono girato)
--   * orizzontale 960x472 su PC: fondo compatto, display più alto
--   * tavolo      960x540 (telefono girato, stati con table = true):
--     il fondo sparisce e il display arriva quasi ai bordi
--   * verticale   540x960 (telefono dritto, o finestra alta):
--     barra in alto su due righe (titolo, poi pillole), display
--     alto e stretto, manopole e legenda sotto.
-- Screen.update() sceglie la forma con L.use(): i valori qui sotto
-- cambiano, quindi vanno letti quando servono (L.FIELD_W), non
-- copiati una volta sola all'avvio, nei giochi che girano in verticale.
-- =========================================================

local L = {}

local SHAPES = {
  landscape = { WIDTH = 960, HEIGHT = 540, FIELD_X = 40, FIELD_Y = 56, FIELD_W = 880, FIELD_H = 360, FOOTER_H = 124 },
  -- Su PC (tastiera e mouse) il fondo è compatto: manopole piccole e
  -- legenda su una riga sola, alti 56 px invece di 124. La tela è più
  -- bassa (960x472) ma il display è lo stesso 880x360: in una finestra
  -- 16:9 i 68 px risparmiati vanno al display (vedi Screen.my), quindi
  -- i giochi non cambiano nulla e hanno più spazio.
  desktop   = { WIDTH = 960, HEIGHT = 472, FIELD_X = 40, FIELD_Y = 56, FIELD_W = 880, FIELD_H = 360, FOOTER_H = 56 },
  -- Telefono girato, giochi di carte con table = true: niente manopole
  -- né legenda (volume e regole sono in PAUSE), pillole più alte per
  -- il pollice e margini stretti. Il display passa da 880x360 a 928x484.
  table     = { WIDTH = 960, HEIGHT = 540, FIELD_X = 16, FIELD_Y = 46, FIELD_W = 928, FIELD_H = 484, FOOTER_H = 10 },
  -- In verticale: 84 px sopra per titolo + pillole, 160 sotto per
  -- manopole + legenda (che può andare su due righe)
  portrait  = { WIDTH = 540, HEIGHT = 960, FIELD_X = 16, FIELD_Y = 84, FIELD_W = 508, FIELD_H = 716, FOOTER_H = 160 },
}

-- ---------------------------------------------------------
-- Sceglie la forma: "landscape", "desktop", "table" o "portrait".
-- L.COMPACT: fondo compatto (solo "desktop"). L.TABLE: senza fondo.
-- ---------------------------------------------------------
function L.use(shape)
  local s = SHAPES[shape] or SHAPES.landscape
  for k, v in pairs(s) do L[k] = v end
  L.PORTRAIT = (s == SHAPES.portrait)
  L.COMPACT = (s == SHAPES.desktop)
  L.TABLE = (s == SHAPES.table)
  L.SHAPE = L.PORTRAIT and "portrait" or "landscape"
end

-- All'avvio: orizzontale (i giochi che leggono le misure una volta
-- sola, quando vengono caricati, vedono sempre queste)
L.use("landscape")

-- Passo fisso della simulazione (60 aggiornamenti al secondo)
L.STEP = 1 / 60

return L
