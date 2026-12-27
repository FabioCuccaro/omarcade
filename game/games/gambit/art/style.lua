-- =========================================================
-- games/gambit/art/style.lua – i colori di Gambit Run nei quattro temi
--
-- I disegni sono sempre gli stessi, cambiano solo i colori. Nel codice
-- ogni colore è scritto con la sua sigla "di fabbrica" (l'aspetto
-- originale del gioco: giungla verde, scacchiera di giada) e qui sotto
-- c'è la tabella che dice cosa diventa in ogni tema di core/theme.lua:
--   LIGHT, DARK   grigi e arancione
--   PAPER         avorio e seppia, sole rosso
--   TABLE         verde panno e oro
-- Le ore del giorno (cielo e giungla) stanno invece in palette.lua.
--
-- M.color(sigla) restituisce sempre la STESSA tabellina: M.apply copia
-- dentro i nuovi numeri, così chi ha fatto "local X = Kit.hex ..."
-- all'avvio vede il colore giusto anche dopo un cambio di tema.
--
-- M.OWN = true ridà al gioco i suoi colori originali in ogni tema
-- (serve se un giorno Gambit Run diventa un'app a sé).
-- =========================================================

local Theme = require("core.theme")

local M = {}

M.OWN = false
M.name = "own"          -- light | dark | paper | table | own
M.pale = false          -- fondo chiaro e scritte scure (LIGHT, PAPER)
M.grey = false          -- solo grigi e arancione (LIGHT, DARK)

local function raw(h)
  return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
end

-- Il velo dietro le scritte e sotto pause e regole
local SHADES = { own = "050D14", light = "F7F7F4", dark = "060606", paper = "FBF7EC", table = "07211A" }
M.shade = { raw(SHADES.own) }

-- sigla originale -> colore nel tema. Quello che manca resta com'è (in
-- LIGHT e DARK diventa grigio o arancione, vedi M.grade)
local MAP = {
  light = { ["2A1608"]="FFFFFF", ["FBF0D9"]="1C1C1C", ["F2B84B"]="FF5D17", ["FF7A52"]="E2480A", ["0A151A"]="FFFFFF", ["35525A"]="FCFCFB", ["6E3412"]="FFE9DE",
    FFC65A="FF5D17", E8452A="1C1C1C", CDB98F="F0F0ED", E6D5AC="FCFCFA", ["4B6F68"]="B4B4B0", ["66897B"]="C4C4C0",
    ["3A2418"]="8C8C88", ["5C3A24"]="DEDEDA", ["1D3B40"]="F4F4F1", ["0A171C"]="C9C9C5",
    ["5E4028"]="6E6E6A", C9A877="C9C9C5", FFF3D8="FAFAF8", ["2A1B12"]="2A2A29",
    ["05080D"]="080808", ["05080E"]="080808", ["1B2A35"]="222221", ["47606C"]="4A4A48", C8E4E4="E0E0DC" },
  dark = { ["FBF0D9"]="ECECE8", ["F2B84B"]="FF6A24", ["FF7A52"]="FF8A55", ["0A151A"]="140A05", ["35525A"]="3A3A38", ["6E3412"]="3A1503",
    FFC65A="FF5D17", E8452A="F4F4F0", CDB98F="5E5E5B", E6D5AC="6C6C69", ["4B6F68"]="333331", ["66897B"]="3D3D3B",
    ["3A2418"]="0C0C0C", ["5C3A24"]="2A2A29", ["1D3B40"]="242423", ["0A171C"]="0A0A0A",
    ["5E4028"]="6E6E6A", C9A877="BEBEBA", FFF3D8="F4F4F0", ["2A1B12"]="0A0A0A",
    ["05080D"]="9A9A96", ["05080E"]="080808", ["1B2A35"]="121212", ["47606C"]="4A4A48", C8E4E4="D8D8D4" },
  paper = { ["2A1608"]="FFF9EC", ["FBF0D9"]="241E19", ["F2B84B"]="B3261E", ["FF7A52"]="B3261E", ["0A151A"]="FFF9EC", ["35525A"]="FFFDF7", ["6E3412"]="FFE2C8",
    FFC65A="C8861C", E8452A="B3261E", CDB98F="EAD0A8", E6D5AC="F5E2C2", ["4B6F68"]="AB7D58", ["66897B"]="BE9370",
    ["3A2418"]="5A3A24", ["5C3A24"]="7E5536", ["1D3B40"]="FBF7EC", ["0A171C"]="DCCFB4",
    ["47606C"]="55483E", ["1B2A35"]="2A221D", C8E4E4="EADFCB", ["05080D"]="0F0B09", ["05080E"]="0F0B09",
    ["3E6470"]="5A4B3E", ["294653"]="3E3229", F0502E="C62828", B4311F="8E1C18", ["12202B"]="241E19",
    ["2F5B35"]="6A6238", ["8DB450"]="ABA066", ["3F6B3A"]="6A6238", ["8FB152"]="ABA066" },
  table = { ["FBF0D9"]="FBF5E3", ["F2B84B"]="F2C14E", ["FF7A52"]="FF9A7A", ["0A151A"]="12291F", ["35525A"]="2B7156",
    FFC65A="F2C14E", E8452A="C62828", CDB98F="EAD0A8", E6D5AC="F5E2C2", ["4B6F68"]="A87A55", ["66897B"]="BC906C",
    ["3A2418"]="3A2418", ["1D3B40"]="1C5440", ["0A171C"]="0C2A20",
    ["47606C"]="55483E", ["1B2A35"]="2A221D", C8E4E4="EADFCB", ["05080D"]="0F0B09", ["05080E"]="0F0B09",
    ["3E6470"]="2F6B55", ["294653"]="1E4A3A", F0502E="D23A30", B4311F="8E1C18" },
}
-- L'esploratore e il giaguaro, uguali in LIGHT e DARK
for _, n in ipairs({ "light", "dark" }) do
  local m = MAP[n]
  m.F0502E, m.B4311F = "FF5D17", "C7430C"
  m.E8A23C, m.B9702A, m.F6DDAA, m["3A2016"] = "FF6A24", "CF4A0E", "FFDCC8", "1C1C1C"
  m.F2E3C2, m.C9AE84 = "F6F6F3", "C2C2BE"
  m["3E6470"], m["294653"] = "5C5C5A", "3E3E3C"
  m["8A4B2C"], m["5E3020"], m["12202B"] = "2E2E2C", "1C1C1C", "141414"
end

-- LIGHT e DARK: i toni caldi e accesi diventano arancione, il resto grigio.
-- Un colore già sistemato resta uguale, quindi si può chiamare due volte.
local OG, OB = 0.365, 0.09                  -- l'arancione: verde e blu per ogni punto di rosso
function M.grade(r, g, b)
  if not M.grey then return r, g, b end
  -- arancione schiarito col bianco: va già bene
  if r > 0.99 and b < 0.95 then
    local k = (1 - g) / (1 - b)
    if k > 0.6 and k < 0.76 then return r, g, b end
  end
  if r - b > 0.5 and r > 0.78 then
    if g > 0.95 then return 1, 1, 1 end                     -- giallo chiarissimo: gli occhi
    if g > 0.8 then return 1, 0.714, 0.59 end               -- scintille
    return r, OG * r, OB * r
  end
  if r > 0.35 and b < r * 0.45 and g < r * 0.58 and g > r * 0.2 then return r, OG * r, OB * r end
  local l = 0.3 * r + 0.59 * g + 0.11 * b
  return l, l, l * 0.985
end

local colors = {}
local function fill(c, h)
  local to = MAP[M.name] and MAP[M.name][h]
  if to then c[1], c[2], c[3] = raw(to) else c[1], c[2], c[3] = M.grade(raw(h)) end
end

function M.color(h)
  if not colors[h] then
    colors[h] = { 0, 0, 0, 1 }
    fill(colors[h], h)
  end
  return colors[h]
end

-- Prende il tema scelto in GRAPHICS. true = è cambiato, e i disegni già
-- pronti con dentro i vecchi colori vanno rifatti (vedi loader.lua)
function M.apply()
  local name = M.OWN and "own" or Theme.name
  if name == M.name then return false end
  M.name = name
  M.grey = name == "light" or name == "dark"
  M.pale = name == "light" or name == "paper"
  M.shade[1], M.shade[2], M.shade[3] = raw(SHADES[name])
  for h, c in pairs(colors) do fill(c, h) end
  return true
end

return M
