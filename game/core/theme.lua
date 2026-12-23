-- =========================================================
-- core/theme.lua
-- Scopo: i COLORI di tutta la piattaforma, in quattro temi:
--   LIGHT  corpo grigio chiaro, display bianco (l'originale)
--   DARK   corpo quasi nero, display nero, stesso arancione
--   PAPER  classico chiaro: avorio, testo quasi nero, rosso scuro
--   TABLE  classico scuro: panno verde, testo crema, oro
-- I due classici (Theme.classic = true) non cambiano solo i colori:
-- font liscio al posto dei punti (dotfont.lua, fonts.lua), carte rosse
-- e nere (cards.lua), scacchiere di legno, niente manopole (ui.lua) e
-- qualche tinta in più dove aiuta a distinguere i pezzi (Theme.hue).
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
-- Regola di stile di LIGHT e DARK: solo grigi, arancioni, nero e bianco.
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
    boardLight = {0.990, 0.990, 0.985, 1}, -- caselle chiare delle scacchiere
    mark = {1.000, 0.365, 0.090, 1},       -- i segni sopra la scacchiera (mosse, cursore)
    -- le carte da gioco: fondo, bordo, semi rossi, semi neri
    cardFace = {0.990, 0.990, 0.985, 1},
    cardLine = {0.760, 0.760, 0.745, 1},
    cardRed  = {1.000, 0.365, 0.090, 1},
    cardInk  = {0.110, 0.110, 0.110, 1},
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
    boardLight = hex("2E2E2C"),
    mark = hex("FF5D17"),
    cardFace = hex("2E2E2C"),
    cardLine = hex("3C3C3A"),
    cardRed  = hex("FF5D17"),
    cardInk  = hex("ECECE8"),
    sheen  = { 0, 0, 0, 1 },
    stoneDark  = hex("0C0C0C"),
    stoneLight = hex("E8E8E4"),
    stoneRing  = hex("545452"),
    stoneEdge  = hex("8C8C88"),  -- sul display nero la pedina scura ha un filo
  },
  -- CLASSIC, carta: avorio, testo quasi nero, rosso scuro, legno
  paper = {
    body = hex("E9E1D0"), panel = hex("FBF7EC"), ink = hex("241E19"), mid = hex("6A5F53"),
    line = hex("CDBFA6"), ghost = hex("F1EAD9"), white = hex("FFFFFF"), accent = hex("B3261E"), mark = hex("B3261E"),
    dark = hex("5A4B3E"), trail = hex("F2C879"), sunken = hex("EDE4D0"),
    cardBack = hex("9E2A2B"), backDot = hex("C76A63"), absent = hex("BDB6AA"), sheen = { 1, 1, 1, 1 },
    square = hex("B58863"), squareDot = hex("B58863"), boardLight = hex("F0D9B5"),
    cardFace = hex("FFFEFA"), cardLine = hex("BFB199"), cardRed = hex("C62828"), cardInk = hex("1A1A1A"),
    cardDot = hex("FFFEFA"),
    stoneDark = hex("231F1C"), stoneLight = hex("FBF6EA"), stoneRing = hex("4A3F36"), stoneEdge = hex("000000", 0),
  },
  -- CLASSIC, tavolo: panno verde, testo crema, oro, legno
  table = {
    body = hex("12382B"), panel = hex("1C5440"), ink = hex("FBF5E3"), mid = hex("B9CFC1"),
    line = hex("4B7F6A"), ghost = hex("1C5440"), white = hex("236049"), accent = hex("F2C14E"), mark = hex("C62828"),
    dark = hex("D9CDB0"), trail = hex("E3B34A"), sunken = hex("133F2F"),
    cardBack = hex("9E2A2B"), backDot = hex("C76A63"), absent = hex("6F7F78"), sheen = { 0, 0, 0, 1 },
    square = hex("B58863"), squareDot = hex("B58863"), boardLight = hex("F0D9B5"),
    cardFace = hex("FFFEFA"), cardLine = hex("0E2E23"), cardRed = hex("C62828"), cardInk = hex("1A1A1A"),
    cardDot = hex("FFFEFA"),
    stoneDark = hex("231F1C"), stoneLight = hex("FBF6EA"), stoneRing = hex("4A3F36"), stoneEdge = hex("000000", 0),
  },
}

M.CLASSIC = { paper = true, table = true }
M.NAMES = { "light", "dark", "paper", "table" }
M.name = "light"
M.dark = false
M.classic = false   -- tema classico: font lisci, niente punti

-- La tabella condivisa: parte con il tema chiaro
M.C = {}
for k, v in pairs(M.SETS.light) do M.C[k] = { v[1], v[2], v[3], v[4] } end

-- Passa a un tema ("light" o "dark"): copia i numeri dentro M.C
function M.set(name)
  local set = M.SETS[name] or M.SETS.light
  M.name = M.SETS[name] and name or "light"
  M.dark = (M.name == "dark" or M.name == "table")
  M.classic = M.CLASSIC[M.name] or false
  for k, v in pairs(set) do
    local c = M.C[k]
    c[1], c[2], c[3], c[4] = v[1], v[2], v[3], v[4]
  end
end

-- ---------------------------------------------------------
-- Le tinte dei temi classici, per i pezzi che lì si distinguono dal
-- colore (Quatris, Simon, Codebreaker, Words, i numeri di Minesweeper).
-- Su avorio servono tinte scure, sul panno verde tinte chiare.
-- ---------------------------------------------------------
local HUES = {
  paper = { red = hex("C0392B"), green = hex("2E7D4F"), blue = hex("2F6DB5"), yellow = hex("E3AE2B"),
            orange = hex("DB7326"), purple = hex("7A4E9E"), teal = hex("2390A0") },
  table = { red = hex("EF7564"), green = hex("8ED16F"), blue = hex("7DB7F0"), yellow = hex("F2C14E"),
            orange = hex("F29A4A"), purple = hex("C3A0EC"), teal = hex("63D3D0") },
}
function M.hue(name) return (HUES[M.name] or HUES.paper)[name] end
-- La scritta sopra una tinta: bianca sulle scure, scura sulle chiare
local ON_DARK, ON_LIGHT = hex("FFFFFF"), hex("1F2A24")
function M.onHue(c)
  return (0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3]) > 0.55 and ON_LIGHT or ON_DARK
end

-- ---------------------------------------------------------
-- I nomi dei colori nei testi: "Eat the {accent} food" diventa
-- "orange", "red" o "gold" secondo il tema.
-- ---------------------------------------------------------
local WORDS = {
  light = { accent = "orange", mark = "orange", card = "orange", exact = "orange", present = "light orange",
            border = "orange border", dots = "grey dots" },
  paper = { accent = "red", mark = "red", card = "red", exact = "green", present = "yellow", border = "yellow", dots = "dark dots" },
  table = { accent = "gold", card = "red", exact = "green", present = "yellow", border = "yellow", dots = "dark dots",
            mark = "red" },
}
function M.words(text)
  local names = WORDS[M.name] or WORDS.light
  return (text:gsub("{(%a+)}", function(key)
    local w = names[key:lower()] or names.accent
    if key == key:upper() then return w:upper() end
    if key:sub(1, 1):upper() == key:sub(1, 1) then return w:sub(1, 1):upper() .. w:sub(2) end
    return w
  end))
end

-- Sceglie tra due valori secondo il tema: Theme.pick(chiaro, scuro)
function M.pick(light, dark)
  if M.dark then return dark end
  return light
end

return M
