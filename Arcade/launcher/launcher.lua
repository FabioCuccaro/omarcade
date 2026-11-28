-- =========================================================
-- launcher/launcher.lua – la prima schermata della piattaforma
-- Scopo: mostrare i giochi in una griglia di "cartucce" e aprirli.
-- Si naviga con le frecce (o col mouse) e si apre con Invio/clic.
--
-- Il launcher NON conosce i giochi uno per uno: legge la lista
-- Registry.games e per ognuno usa solo i campi comuni
-- (title, info, icon, start). Aggiungere un gioco = una riga in main.lua.
-- =========================================================

local Registry     = require("core.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Update       = require("core.update")

local M = {}

-- Griglia di 6 slot. Gli slot senza gioco restano "liberi".
-- Di solito 3 colonne x 2 righe; se la finestra è alta e stretta
-- (es. affiancata ad altre in Hyprland) diventa 2 x 3.
local SLOTS = 6
local COLS, ROWS = 3, 2
local CARD_W, CARD_H = 261, 112
local GAP = 16
local TITLE_H = 100       -- spazio sopra la griglia per il titolo a punti

-- Il blocco "titolo + griglia" si disegna in coordinate sue, con
-- l'angolo in alto a sinistra in (0, 0). relayout() decide dove
-- metterlo nel display (BX, BY) e quanto ingrandirlo (ZOOM), così
-- con una finestra grande le schede crescono e riempiono il display.
local GRID_X, GRID_Y, GRID_W = 0, TITLE_H, 0
local TOP = 0
local BX, BY, ZOOM = 0, 0, 1
local MAX_ZOOM = 2

-- ---------------------------------------------------------
-- Sceglie colonne e righe e centra il blocco nel display allargato.
-- ---------------------------------------------------------
local function relayout()
  local fx, fy, fw, fh = Screen.field()
  -- Da coordinate della tela a coordinate del display
  local px, py = fx - L.FIELD_X, fy - L.FIELD_Y

  if fh > fw * 0.75 then COLS = 2 else COLS = 3 end
  ROWS = SLOTS / COLS

  GRID_W = COLS * CARD_W + (COLS - 1) * GAP
  local blockH = TITLE_H + ROWS * CARD_H + (ROWS - 1) * GAP + 20
  GRID_Y = TOP + TITLE_H

  -- Ingrandimento: quanto entra il blocco nel display (con un margine
  -- di 33 px per lato), mai più piccolo di 1 e mai oltre MAX_ZOOM.
  ZOOM = math.min(fw / (GRID_W + 66), fh / blockH)
  ZOOM = math.max(1, math.min(MAX_ZOOM, ZOOM))

  -- Blocco centrato nel display
  BX = px + (fw - GRID_W * ZOOM) / 2
  BY = py + (fh - blockH * ZOOM) / 2
end

local selected = 1
local cursor = { x = 0, y = 0 }   -- posizione animata della cornice arancione
local lastMouse = { x = -1, y = -1 }

-- Angolo in alto a sinistra della carta numero i (coordinate del display)
local function cardPos(i)
  local col = (i - 1) % COLS
  local row = math.floor((i - 1) / COLS)
  return GRID_X + col * (CARD_W + GAP), GRID_Y + row * (CARD_H + GAP)
end

-- Quale carta c'è sotto il punto (x, y) della tela? nil se nessuna.
local function cardAt(x, y)
  -- Da coordinate della tela a coordinate del blocco (togli
  -- spostamento e ingrandimento, al contrario di M.draw)
  x = (x - L.FIELD_X - BX) / ZOOM
  y = (y - L.FIELD_Y - BY) / ZOOM
  for i = 1, SLOTS do
    local cx, cy = cardPos(i)
    if x >= cx and x < cx + CARD_W and y >= cy and y < cy + CARD_H then return i end
  end
  return nil
end

local function open(index)
  local game = Registry.games[index]
  if game then
    Sfx.play("select")
    print("Launcher: apro " .. game.title)
    game.start()
  else
    Sfx.play("select", 0.5)   -- slot vuoto: nota più bassa, non succede nulla
  end
end

-- La schermata UPDATES ("check for updates"), vedi launcher/updates.lua
local function openUpdates()
  Sfx.play("select")
  StateManager.switch(require("launcher.updates"))
end

function M.enter(previousState, params)
  print("Entered state: launcher")
  relayout()
  cursor.x, cursor.y = cardPos(selected)
  -- Il mouse seleziona solo quando SI MUOVE (non appena si entra)
  lastMouse.x, lastMouse.y = Screen.mouse()
end

function M.update(dt)
  relayout()
  -- La cornice "scivola" verso la carta scelta (come il cursore di Pong)
  local tx, ty = cardPos(selected)
  local k = 1 - math.exp(-dt * 18)
  cursor.x = cursor.x + (tx - cursor.x) * k
  cursor.y = cursor.y + (ty - cursor.y) * k

  -- Mouse: se si muove sopra una carta, la seleziona
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = cardAt(mx, my)
    if i and i ~= selected then
      selected = i
      Sfx.play("move")
    end
  end
end

-- ---------------------------------------------------------
-- Una carta: riquadro icona a sinistra, testi a destra.
-- ---------------------------------------------------------
local function drawCard(i, x, y)
  local game = Registry.games[i]
  local active = (i == selected)

  love.graphics.setColor(Ui.C.white)
  love.graphics.rectangle("fill", x, y, CARD_W, CARD_H, 4)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("line", x + 0.5, y + 0.5, CARD_W - 1, CARD_H - 1, 4)

  -- Riquadro dell'icona
  local ix, iy, iw, ih = x + 10, y + 10, 104, CARD_H - 20
  love.graphics.setColor(Ui.C.panel)
  love.graphics.rectangle("fill", ix, iy, iw, ih, 3)

  local tx = ix + iw + 14
  Ui.text(string.format("%02d", i), tx, y + 12, active and Ui.C.accent or Ui.C.mid, Fonts.tiny)

  if game then
    -- L'icona la disegna il gioco stesso, dentro il suo riquadro.
    -- setScissor "ritaglia": niente può uscire dal riquadro.
    -- (lo scissor vuole pixel della finestra, quindi convertiamo)
    local s = Screen.scale
    local wx = Screen.ox + (L.FIELD_X + BX + ix * ZOOM) * s
    local wy = Screen.oy + (L.FIELD_Y + BY + iy * ZOOM) * s
    love.graphics.setScissor(wx, wy, iw * ZOOM * s, ih * ZOOM * s)
    game.icon(ix, iy, iw, ih)
    love.graphics.setScissor()

    -- Titolo lungo (es. MINESWEEPER)? Font più piccolo, così resta nella carta
    local titleFont = Fonts.bold
    if Fonts.width(titleFont, game.title) > x + CARD_W - tx - 10 then titleFont = Fonts.small end
    Ui.text(game.title, tx, y + 34, Ui.C.ink, titleFont)
    Ui.text(game.info, tx, y + 60, Ui.C.mid, Fonts.tiny)
    Ui.chip(active and "ENTER  PLAY" or "READY", tx, y + CARD_H - 30, active)
  else
    -- Slot libero: una crocetta al centro e la scritta
    love.graphics.setColor(Ui.C.line)
    local cx, cy = ix + iw / 2, iy + ih / 2
    love.graphics.line(cx - 6, cy, cx + 6, cy)
    love.graphics.line(cx, cy - 6, cx, cy + 6)
    Ui.text("- - -", tx, y + 34, Ui.C.line, Fonts.bold)
    Ui.text("EMPTY SLOT", tx, y + 60, Ui.C.line, Fonts.tiny)
  end
end

function M.draw()
  relayout()
  -- Se un controllo ha trovato una versione nuova, lo diciamo anche qui
  local status = string.format("%02d GAMES · %02d SLOTS", #Registry.games, SLOTS)
  if Update.status == "available" then status = "UPDATE AVAILABLE · PRESS U" end
  if Update.status == "updated" then status = "UPDATED · PRESS U TO RESTART" end
  Ui.header("ARCADE", { { "GAMES", true }, { "UPDATES", Update.status == "available" } }, status, true)
  Ui.panel()

  love.graphics.push()
  love.graphics.translate(L.FIELD_X + BX, L.FIELD_Y + BY)
  love.graphics.scale(ZOOM)
  -- Font ricreati per l'ingrandimento, così il testo resta nitido
  Fonts.use(Screen.scale * ZOOM)

  Dot.draw("ARCADE", GRID_X, TOP + 28, 6, Ui.C.ink, Ui.C.ghost)
  local game = Registry.games[selected]
  local label = game and ("> " .. game.title) or "> EMPTY SLOT"
  Ui.text(label, GRID_X, TOP + 40, Ui.C.accent, Fonts.medium, "right", GRID_W)
  Ui.text("CHOOSE A GAME", GRID_X, TOP + 62, Ui.C.mid, Fonts.tiny, "right", GRID_W)

  for i = 1, SLOTS do
    local x, y = cardPos(i)
    drawCard(i, x, y)
  end

  -- Cornice arancione della selezione
  love.graphics.setColor(Ui.C.accent)
  love.graphics.setLineWidth(2)
  love.graphics.rectangle("line", cursor.x - 3, cursor.y - 3, CARD_W + 6, CARD_H + 6, 6)
  love.graphics.setLineWidth(1)

  Fonts.use(Screen.scale)
  love.graphics.pop()

  Ui.footer(
    { { selected / (SLOTS), "ink", "SLOT", string.format("%02d", selected) },
      { #Registry.games / (SLOTS), "mid", "GAMES", string.format("%02d", #Registry.games) },
      { (Ui.time * 0.1) % 1, "white", "T", string.format("%03d", math.floor(Ui.time) % 1000) },
      Ui.volumeKnob() },
    { { "ARROWS", "SELECT" }, { "ENTER", "PLAY" }, { "U", "UPDATES" }, { "-/+", "VOL" }, { "ESC", "QUIT" } })
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  local total = SLOTS
  local before = selected
  if key == "left" or key == "a" then
    selected = (selected - 2) % total + 1
  elseif key == "right" or key == "d" then
    selected = selected % total + 1
  elseif key == "up" or key == "w" then
    selected = (selected - 1 - COLS) % total + 1
  elseif key == "down" or key == "s" then
    selected = (selected - 1 + COLS) % total + 1
  elseif key == "return" or key == "kpenter" or key == "space" then
    open(selected)
  elseif tonumber(key) and tonumber(key) >= 1 and tonumber(key) <= total then
    selected = tonumber(key)
    open(selected)
  elseif key == "u" or key == "tab" then
    openUpdates()
  elseif key == "escape" then
    love.event.quit()
  end
  if selected ~= before then Sfx.play("move") end
end

function M.mousepressed(x, y, button)
  -- La pillola UPDATES in alto apre la schermata degli aggiornamenti
  if button == 1 and Ui.chipAt(x, y) == 2 then openUpdates() return end
  local i = cardAt(x, y)
  if button == 1 and i then
    selected = i
    open(i)
  end
end

return M
