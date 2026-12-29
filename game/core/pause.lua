-- =========================================================
-- core/pause.lua
-- Scopo: la PAUSA uguale per tutti i giochi: il display si copre,
-- compare "PAUSED" e i pulsanti grandi, a portata di pollice:
--   RESUME   riprende la partita
--   RESTART  ricomincia da capo
--   NEW GAME (solo se il gioco la chiede) una partita diversa: serve dove
--            RESTART ridà le stesse carte o lo stesso schema
--   RULES    le regole del gioco (core/rules.lua), poi si torna qui
--   OPTIONS  tema, orientamento... e le opzioni del gioco
--            (launcher/graphics.lua sopra la partita), poi si torna qui
--   MENU     torna al menu del gioco
--
-- Come si usa in uno stato di gioco:
--   Pause.open()                       quando la partita va in pausa
--   Pause.open({ newGame = true })     con NEW GAME accanto a RESTART
--   Pause.draw("QUATRIS · LEVEL 05")   dopo il resto (coordinate della tela)
--   local a = Pause.keypressed(key)    "resume" | "restart" | "new" | "menu" | nil
--   local a = Pause.mousepressed(x, y) idem, per clic e tocchi
-- Cosa fare con la risposta lo decide il gioco. RULES e OPTIONS no: li
-- gestisce la pausa da sola (apre la schermata e restituisce nil).
--
-- Tastiera: le frecce scelgono, Invio conferma. Col dito basta un tocco:
-- i pulsanti sono grandi e la pausa stessa protegge dagli sbagli.
-- =========================================================

local L      = require("core.layout")
local Screen = require("core.screen")
local Fonts  = require("core.fonts")
local Sfx    = require("core.sfx")
local Ui     = require("core.ui")
local Dot    = require("core.dotfont")
local Rules  = require("core.rules")

local M = {}

-- row: la riga del pulsante. RULES e OPTIONS ne dividono una, così in
-- orizzontale sul telefono ci stanno tutti
M.ITEMS = {
  { id = "resume",  text = "RESUME",  row = 1 },
  { id = "rules",   text = "RULES",   row = 2, col = 1 },
  { id = "options", text = "OPTIONS", row = 2, col = 2 },
  { id = "restart", text = "RESTART", row = 3 },
  { id = "menu",    text = "MENU",    row = 4 },
}
-- La stessa lista con NEW GAME accanto a RESTART
local WITH_NEW = {}
for _, item in ipairs(M.ITEMS) do
  if item.id == "restart" then
    WITH_NEW[#WITH_NEW + 1] = { id = "new", text = "NEW GAME", row = 3, col = 1 }
    WITH_NEW[#WITH_NEW + 1] = { id = "restart", text = "RESTART", row = 3, col = 2 }
  else
    WITH_NEW[#WITH_NEW + 1] = item
  end
end
local items = M.ITEMS      -- quella di questa pausa
local ROWS = 4

local GAP = 10

-- Pulsanti alti 56, un po' più bassi se il display è basso (telefono
-- in orizzontale: 4 righe + titolo devono stare in 360 px)
local function buttonH()
  local _, _, _, fh = Screen.field()
  -- telefono: alti quanto permette lo schermo
  if L.PHONE then return math.min(68, (fh - 32 - 102 - (ROWS - 1) * GAP) / ROWS) end
  return fh < 420 and 46 or 56
end

local selected = 1
local rects = {}           -- dove sono i pulsanti (ultimo disegno)
local lastMouse = { x = -1, y = -1 }

-- Da chiamare quando la partita va in pausa: si riparte da RESUME
function M.open(opt)
  items = opt and opt.newGame and WITH_NEW or M.ITEMS
  selected = 1
  lastMouse.x, lastMouse.y = Screen.mouse()
end

-- ---------------------------------------------------------
-- Posizioni: un blocco "titolo + pulsanti" centrato nel display.
-- In verticale sta un po' più in basso (il pollice arriva lì).
-- ---------------------------------------------------------
local function block()
  local fx, fy, fw, fh = Screen.field()
  local bw = math.min(fw - 48, L.PHONE and 440 or 360)
  local blockH = 70 + 32 + ROWS * (buttonH() + GAP) - GAP
  local center = Screen.portrait and (fy + fh * 0.55) or (fy + fh / 2)
  local top = math.max(fy + 16, math.floor(center - blockH / 2))
  return fx + (fw - bw) / 2, top, bw
end

local function itemAt(x, y)
  for i, r in ipairs(rects) do
    if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then return i end
  end
  return nil
end

-- Il mouse che si muove sopra un pulsante lo sceglie
local function hover()
  local mx, my = Screen.mouse()
  if mx == lastMouse.x and my == lastMouse.y then return end
  lastMouse.x, lastMouse.y = mx, my
  local i = itemAt(mx, my)
  if i and i ~= selected then
    selected = i
    Sfx.play("move")
  end
end

-- ---------------------------------------------------------
-- Disegno, in coordinate della tela (fuori da ogni translate).
--   info = riga sotto "PAUSED" (es. "QUATRIS · LEVEL 05 · 020856")
-- ---------------------------------------------------------
function M.draw(info)
  hover()
  local fx, fy, fw, fh = Screen.field()
  -- Il display si copre del tutto: in pausa non si studia la partita
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.97))
  love.graphics.rectangle("fill", fx, fy, fw, fh, 6)

  local x, y, w = block()
  Dot.drawCentered("PAUSED", x + w / 2, y, 6, Ui.C.ink, Ui.C.ghost)
  if info then Ui.text(info, x - 40, y + 56, Ui.C.mid, L.PHONE and Fonts.small or Fonts.tiny, "center", w + 80) end

  rects = {}
  local BUTTON_H = buttonH()
  for i, item in ipairs(items) do
    local on = (i == selected)
    local by = y + 102 + (item.row - 1) * (BUTTON_H + GAP)
    local bw = item.col and (w - GAP) / 2 or w
    local bx = item.col == 2 and x + bw + GAP or x
    love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
    love.graphics.rectangle("fill", bx, by, bw, BUTTON_H, 6)
    if not on then
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", bx + 0.5, by + 0.5, bw - 1, BUTTON_H - 1, 6)
    end
    local font = (i == 1 or L.PHONE) and Fonts.bold or Fonts.small
    local th = font:getHeight() / Fonts.scale
    Ui.text(item.text, bx, by + (BUTTON_H - th) / 2, on and Ui.C.white or Ui.C.ink, font, "center", bw)
    rects[i] = { x = bx, y = by, w = bw, h = BUTTON_H }
  end
end

-- ---------------------------------------------------------
-- Tasti: ↑/↓ cambiano riga, ←/→ passano tra due pulsanti affiancati,
-- Invio/spazio conferma. Restituisce l'azione.
-- ---------------------------------------------------------
local function moveRow(d)
  local row = (items[selected].row - 1 + d) % ROWS + 1
  for i, item in ipairs(items) do
    if item.row == row then selected = i break end   -- il primo della riga
  end
  Sfx.play("move")
end

function M.keypressed(key)
  if key == "up" or key == "w" then
    moveRow(-1)
  elseif key == "down" or key == "s" then
    moveRow(1)
  elseif key == "left" or key == "a" or key == "right" or key == "d" then
    local other = selected + (items[selected].col == 1 and 1 or -1)
    if items[selected].col then selected = other; Sfx.play("move") end
  elseif key == "return" or key == "kpenter" or key == "space" then
    return M.choose(selected)
  end
  return nil
end

-- RULES e OPTIONS si aprono qui; le altre scelte le decide il gioco
function M.choose(i)
  local id = items[i].id
  if id == "rules" then
    Rules.open()
    return nil
  elseif id == "options" then
    -- si carica qui: launcher/graphics.lua usa mezzo core
    require("launcher.graphics").openOver()
    return nil
  end
  return id
end

-- Clic o tocco su un pulsante: restituisce l'azione (o nil)
function M.mousepressed(x, y)
  local i = itemAt(x, y)
  if not i then return nil end
  selected = i
  return M.choose(i)
end

return M
