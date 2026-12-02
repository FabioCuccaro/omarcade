-- =========================================================
-- core/theme.lua
-- Scopo: i COLORI di tutta la piattaforma, in due temi:
--   LIGHT  corpo grigio chiaro, display bianco (l'originale)
--   DARK   corpo quasi nero, display nero, stesso arancione
-- Si sceglie nella schermata GRAPHICS (riga THEME) e viene salvato
-- con le altre impostazioni grafiche (core/display.lua).
--
-- Come funziona: Theme.C (che è anche Ui.C) è UNA tabella sola,
-- e ogni colore dentro è una tabellina {r, g, b, a}. Cambiando tema
-- copiamo i nuovi numeri DENTRO le stesse tabelline: così chi ha
-- fatto "local INK = Ui.C.ink" all'avvio vede comunque il colore
-- giusto, senza dover ricaricare niente.
--
-- I nomi dicono il RUOLO, non il colore: "white" è la superficie in
-- rilievo (tasti, carte, caselle chiare), che nel tema scuro diventa
-- un grigio scuro; "ink" è il segno sopra, che diventa quasi bianco.
-- Regola di stile: solo grigi, arancioni, nero e bianco.
-- =========================================================

local M = {}

local function hex(h, a)
  return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255,
           tonumber(h:sub(5, 6), 16) / 255, a or 1 }
end

M.SETS = {
  light = {
    body   = {0.858, 0.858, 0.843, 1},  -- corpo dello strumento
    panel  = {0.957, 0.957, 0.945, 1},  -- display
    ink    = {0.110, 0.110, 0.110, 1},  -- testo e pezzi "neri"
    mid    = {0.560, 0.560, 0.545, 1},  -- testo secondario
    line   = {0.760, 0.760, 0.745, 1},  -- linee sottili
    ghost  = {0.918, 0.918, 0.905, 1},  -- punti spenti del display
    white  = {0.990, 0.990, 0.985, 1},  -- superfici in rilievo (tasti, carte)
    accent = {1.000, 0.365, 0.090, 1},  -- arancione
    -- toni in più, usati da qualche gioco
    dark   = {0.330, 0.330, 0.322, 1},  -- grigio scuro (pezzi di Quatris, anelli delle pedine)
    square = {0.800, 0.800, 0.784, 1},  -- caselle scure delle scacchiere, telaio di Connect 4
    squareDot = {0.730, 0.730, 0.714, 1}, -- i punti sopra le caselle scure
    trail  = {1.000, 0.800, 0.678, 1},  -- arancio chiaro: l'ultima mossa
    sunken = {0.905, 0.905, 0.890, 1},  -- caselle incavate (2048 vuote, Minesweeper aperte)
    cardDot  = {0.930, 0.930, 0.918, 1}, -- punti spenti sulla carta
    cardBack = {0.900, 0.900, 0.888, 1}, -- il dorso delle carte
    backDot  = {0.760, 0.760, 0.745, 1}, -- i punti del dorso
    absent = {0.800, 0.800, 0.784, 1},  -- WORDS: lettera che non c'è (diversa dalle caselle vuote)
    sheen  = { 1, 1, 1, 1 }, -- riflesso sui pezzi scuri (si usa con poca alpha)
    -- Le pedine di Checkers, Connect 4 e Reversi sono "oggetti": le
    -- DARK restano scure e le LIGHT chiare in tutti e due i temi,
    -- così le scritte "YOU (DARK)" restano vere.
    stoneDark  = {0.110, 0.110, 0.110, 1},
    stoneLight = {0.990, 0.990, 0.985, 1},
    stoneRing  = {0.330, 0.330, 0.322, 1},  -- anello delle LIGHT
    stoneEdge  = hex("1C1C1C", 0), -- bordo delle DARK: nel tema chiaro non serve
  },
  dark = {
    body   = hex("1B1B1A"),
    panel  = hex("101010"),
    ink    = hex("ECECE8"),
    mid    = hex("8C8C88"),
    line   = hex("3C3C3A"),
    ghost  = hex("1D1D1C"),
    white  = hex("2E2E2C"),
    accent = hex("FF5D17"),
    dark   = hex("B4B4B0"),
    square = hex("3A3A38"),
    squareDot = hex("454543"),
    trail  = hex("6B2E12"),
    sunken = hex("171716"),
    cardDot  = hex("333331"),
    cardBack = hex("232322"),
    backDot  = hex("3E3E3C"),
    absent = hex("50504E"),  -- più chiaro delle caselle vuote (che qui sono quasi nere)
    sheen  = { 0, 0, 0, 1 },
    stoneDark  = hex("0C0C0C"),
    stoneLight = hex("E8E8E4"),
    stoneRing  = hex("545452"),
    stoneEdge  = hex("8C8C88"),  -- sul display nero la pedina scura ha un filo
  },
}

M.NAMES = { "light", "dark" }
M.name = "light"
M.dark = false

-- La tabella condivisa: parte con il tema chiaro
M.C = {}
for k, v in pairs(M.SETS.light) do M.C[k] = { v[1], v[2], v[3], v[4] } end

-- Passa a un tema ("light" o "dark"): copia i numeri dentro M.C
function M.set(name)
  local set = M.SETS[name] or M.SETS.light
  M.name = M.SETS[name] and name or "light"
  M.dark = (M.name == "dark")
  for k, v in pairs(set) do
    local c = M.C[k]
    c[1], c[2], c[3], c[4] = v[1], v[2], v[3], v[4]
  end
end

-- Sceglie tra due valori secondo il tema: Theme.pick(chiaro, scuro)
function M.pick(light, dark)
  if M.dark then return dark end
  return light
end

return M
