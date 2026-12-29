-- =========================================================
-- launcher/launcher.lua – la prima schermata della piattaforma
-- Scopo: mostrare i giochi in una griglia di "cartucce" e aprirli.
-- Si naviga con le frecce (o col mouse) e si apre con Invio/clic.
--
-- I giochi stanno in PAGINE da 6 slot (3 x 2, oppure 2 x 3 nelle
-- finestre alte; in VERTICALE, telefono dritto, una colonna di 6
-- schede larghe e le pagine scorrono in su e in giù). Le pagine sono messe in fila come su un nastro:
-- si scorre con PGUP/PGDN (o Q/E), con la rotella, con le frecce
-- ai lati, trascinando di lato (touch), o andando oltre il bordo
-- con ←/→. C'è sempre almeno uno slot libero: quando i giochi
-- riempiono una pagina, ne compare una nuova.
--
-- Due livelli: prima le CATEGORIE (ARCADE, LOGIC, CARDS, BOARD:
-- vedi launcher/categories.lua), poi i giochi di quella
-- scelta. La griglia è la stessa: una categoria ha title, info e
-- icon come un gioco. ESC (o BACK sul telefono, o il tasto destro)
-- torna dai giochi alle categorie.
--
-- Il launcher NON conosce i giochi uno per uno: legge la lista
-- Registry.games e per ognuno usa solo i campi comuni
-- (title, info, icon, start, category). Aggiungere un gioco = una
-- riga in main.lua + category = "..." nella sua scheda.
-- =========================================================

local Registry     = require("core.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Platform     = require("core.platform")
local WinTitle     = require("core.wintitle")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Update       = require("core.update")
local Categories   = require("launcher.categories")

local M = {}

-- Questa schermata ha anche il disegno verticale (vedi core/screen.lua)
M.portrait = true

-- Ogni pagina ha 6 slot. Di solito 3 colonne x 2 righe; se la
-- finestra è alta e stretta (es. affiancata ad altre in Hyprland)
-- diventa 2 x 3.
local PER_PAGE = 6         -- (sulla schermata delle categorie: quante sono, vedi rebuild)
local COLS, ROWS = 3, 2
local CARD_W, CARD_H = 261, 112   -- (in verticale le decide relayoutTall)
local GAP = 16
local TITLE_H = 100       -- spazio sopra la griglia per il titolo a punti
local DOTS_H = 36         -- spazio sotto la griglia per l'indicatore delle pagine
local SIDE = 33           -- margine ai lati della griglia (lì stanno le frecce)
local SWIPE = 48          -- px di trascinamento orizzontale per cambiare pagina
local WHEEL_PAUSE = 0.25  -- s tra due pagine con la rotella (i touchpad mandano raffiche)

-- Il blocco "titolo + griglia" si disegna in coordinate sue, con
-- l'angolo in alto a sinistra in (0, 0). relayout() decide dove
-- metterlo nel display (BX, BY) e quanto ingrandirlo (ZOOM), così
-- con una finestra grande le schede crescono e riempiono il display.
local GRID_X, GRID_Y, GRID_W, GRID_H = 0, TITLE_H, 0, 0
local TOP = 0
local BX, BY, ZOOM = 0, 0, 1
local MAX_ZOOM = 2
local PAGE_DX = 0         -- distanza tra una pagina e la successiva sul "nastro"
local PAGE_DY = 0         -- (in verticale il nastro scorre in giù: PAGE_DY, e PAGE_DX = 0)
local TALL = false        -- disegno verticale (una colonna)

-- Cosa mostra la griglia: le categorie (cat = nil) o i giochi della
-- categoria aperta (cat = la categoria). Ricostruita a ogni entrata.
local cat = nil
local items = {}
local function rebuild()
  items = cat and cat.games or Categories.list()
  -- Le categorie stanno in una pagina sola, senza slot vuoti (fino a 6)
  PER_PAGE = (not cat and #items <= 6) and math.max(1, #items) or 6
end
local function catScreen() return not cat and PER_PAGE ~= 6 end

-- Quante pagine: sempre almeno uno slot libero per il prossimo gioco
local function pageCount()
  if catScreen() then return 1 end
  return math.floor(#items / PER_PAGE) + 1
end

local function totalSlots()
  return pageCount() * PER_PAGE
end

-- ---------------------------------------------------------
-- Sceglie colonne e righe e centra il blocco nel display allargato.
-- ---------------------------------------------------------
local function relayoutTall(px, py, fw, fh)
  -- Una colonna di 6 schede larghe quanto il display (meno i margini)
  -- e alte quanto basta a riempirlo, senza esagerare
  COLS, ROWS = 1, PER_PAGE
  ZOOM = 1
  CARD_W = fw - 2 * 16
  local free = fh - 24 - TITLE_H - DOTS_H - (ROWS - 1) * GAP
  CARD_H = math.floor(math.max(76, math.min(catScreen() and 140 or (Platform.mobile and 122 or 104), free / ROWS)))
  GRID_W = CARD_W
  GRID_H = ROWS * CARD_H + (ROWS - 1) * GAP
  GRID_Y = TOP + TITLE_H
  local blockH = TITLE_H + GRID_H + DOTS_H
  BX = px + 16
  BY = py + math.max(8, (fh - blockH) / 2)
  PAGE_DX, PAGE_DY = 0, GRID_H + 2 * GAP + fh
end

local function relayout()
  local fx, fy, fw, fh = Screen.field()
  -- Da coordinate della tela a coordinate del display
  local px, py = fx - L.FIELD_X, fy - L.FIELD_Y

  TALL = Screen.portrait
  if TALL then return relayoutTall(px, py, fw, fh) end
  CARD_W, CARD_H = 261, 112
  PAGE_DY = 0

  if fh > fw * 0.75 then COLS = 2 else COLS = 3 end
  -- 4 categorie: 2 x 2 con schede larghe quanto 3 colonne di giochi
  if catScreen() and PER_PAGE <= 4 then
    if COLS == 3 then CARD_W = (3 * CARD_W + GAP) / 2 end
    COLS = math.min(2, PER_PAGE)
  end
  ROWS = math.ceil(PER_PAGE / COLS)

  GRID_W = COLS * CARD_W + (COLS - 1) * GAP
  GRID_H = ROWS * CARD_H + (ROWS - 1) * GAP
  local blockH = TITLE_H + GRID_H + DOTS_H
  GRID_Y = TOP + TITLE_H

  -- Ingrandimento: quanto entra il blocco nel display (con un margine
  -- di SIDE px per lato), mai più piccolo di 1 e mai oltre MAX_ZOOM.
  ZOOM = math.min(fw / (GRID_W + 2 * SIDE), fh / blockH)
  ZOOM = math.max(1, math.min(MAX_ZOOM, ZOOM))

  -- Blocco centrato nel display
  BX = px + (fw - GRID_W * ZOOM) / 2
  BY = py + (fh - blockH * ZOOM) / 2

  -- Le pagine sono distanti una "larghezza di display": quando una
  -- entra da destra, l'altra è appena uscita a sinistra
  PAGE_DX = math.max(GRID_W + 2 * SIDE, fw / ZOOM)
end

local selected = 1        -- slot scelto, da 1 a totalSlots() (su tutte le pagine)
local scroll = 1          -- pagina mostrata, animata (1.0 = prima pagina ferma)
local cursor = { x = 0, y = 0 }   -- posizione animata della cornice arancione
local lastMouse = { x = -1, y = -1 }
local press               -- clic/tocco in corso: { x, y, slot }
local wheelWait = 0

local function pageOf(i) return math.floor((i - 1) / PER_PAGE) + 1 end
local function currentPage() return pageOf(selected) end

-- Angolo in alto a sinistra della carta numero i, sul "nastro" delle
-- pagine (la pagina 1 parte da x = 0, la 2 da PAGE_DX, ...)
local function cardPos(i)
  local page = pageOf(i)
  local k = (i - 1) % PER_PAGE
  local col = k % COLS
  local row = math.floor(k / COLS)
  return GRID_X + (page - 1) * PAGE_DX + col * (CARD_W + GAP),
         GRID_Y + (page - 1) * PAGE_DY + row * (CARD_H + GAP)
end

-- La stessa posizione, ma dentro la sua pagina: la cornice arancione
-- si muove così, e "viaggia" insieme alla pagina quando si sfoglia
local function localPos(i)
  local x, y = cardPos(i)
  return x - (pageOf(i) - 1) * PAGE_DX, y - (pageOf(i) - 1) * PAGE_DY
end

-- Da coordinate della tela a coordinate del nastro (il contrario di M.draw)
local function toStrip(x, y)
  x = (x - L.FIELD_X - BX) / ZOOM
  y = (y - L.FIELD_Y - BY) / ZOOM
  return x + (scroll - 1) * PAGE_DX, y + (scroll - 1) * PAGE_DY
end

-- Quale carta della pagina attuale c'è sotto il punto (x, y) della tela?
local function cardAt(x, y)
  x, y = toStrip(x, y)
  local first = (currentPage() - 1) * PER_PAGE
  for i = first + 1, first + PER_PAGE do
    local cx, cy = cardPos(i)
    if x >= cx and x < cx + CARD_W and y >= cy and y < cy + CARD_H then return i end
  end
  return nil
end

-- Le frecce ai lati della griglia: -1 (pagina prima), 1 (dopo) o nil
local function arrowAt(x, y)
  if TALL then return nil end            -- in verticale niente frecce: si scorre
  x = (x - L.FIELD_X - BX) / ZOOM      -- coordinate del blocco: le frecce non scorrono
  y = (y - L.FIELD_Y - BY) / ZOOM
  if y < GRID_Y or y > GRID_Y + GRID_H then return nil end
  if x < GRID_X and x > GRID_X - SIDE - 8 then return -1 end
  if x > GRID_X + GRID_W and x < GRID_X + GRID_W + SIDE + 8 then return 1 end
  return nil
end

local catSelected = 1     -- la categoria da riscegliere tornando indietro

local function open(index)
  local game = items[index]
  if game and not cat then
    -- una categoria: dentro si parte dal primo gioco
    Sfx.play("select")
    catSelected, cat = index, game
    rebuild()
    selected, scroll = 1, 1
    cursor.x, cursor.y = localPos(1)
  elseif game then
    Sfx.play("select")
    print("Launcher: apro " .. game.title)
    WinTitle.game(game)         -- titolo della finestra: "OMARCADE · NOME"
    Registry.current = game     -- per la schermata RULES
    game.start()
  else
    Sfx.play("select", 0.5)   -- slot vuoto: nota più bassa, non succede nulla
  end
end

-- Va alla pagina vicina (d = -1 o 1), restando nello stesso posto
-- della griglia. Restituisce false se non c'è.
local function turnPage(d)
  local page = currentPage() + d
  if page < 1 or page > pageCount() then
    Sfx.play("select", 0.5)
    return false
  end
  selected = selected + d * PER_PAGE
  Sfx.play("move", d > 0 and 1.2 or 0.9)
  return true
end

-- Dai giochi alle categorie (ESC, BACK, tasto destro)
local function back()
  if not cat then return false end
  Sfx.play("move", 0.9)
  local id = cat.id
  cat = nil
  rebuild()
  selected = catSelected
  -- la categoria potrebbe essere cambiata di posto (sempre la stessa, di solito)
  for i, c in ipairs(items) do if c.id == id then selected = i end end
  scroll = currentPage()
  cursor.x, cursor.y = localPos(selected)
  return true
end

-- La schermata UPDATES ("check for updates"), vedi launcher/updates.lua
local function openUpdates()
  Sfx.play("select")
  StateManager.switch(require("launcher.updates"))
end

-- La schermata GRAPHICS (impostazioni grafiche), vedi launcher/graphics.lua
local function openGraphics()
  Sfx.play("select")
  StateManager.switch(require("launcher.graphics"))
end

-- Per gli screenshot: love game --category arcade
function M.showCategory(id)
  cat = nil
  rebuild()
  for i, c in ipairs(items) do
    if c.id == id then catSelected, cat = i, c end
  end
  rebuild()
  selected, scroll = 1, 1
end

-- Per gli screenshot: love game --page 2
function M.showPage(n)
  n = math.max(1, math.min(pageCount(), n))
  selected = (n - 1) * PER_PAGE + 1
  scroll = n
end

function M.enter(previousState, params)
  print("Entered state: launcher")
  WinTitle.reset()
  -- le liste si rifanno (la categoria aperta resta aperta tornando da un gioco)
  if cat then
    for _, c in ipairs(Categories.list()) do if c.id == cat.id then cat = c end end
  end
  rebuild()
  relayout()
  selected = math.min(selected, totalSlots())
  scroll = currentPage()
  cursor.x, cursor.y = localPos(selected)
  press = nil
  -- Il mouse seleziona solo quando SI MUOVE (non appena si entra)
  lastMouse.x, lastMouse.y = Screen.mouse()
end

function M.update(dt)
  relayout()
  wheelWait = math.max(0, wheelWait - dt)
  -- Pagina e cornice "scivolano" verso la loro posizione (come il cursore di Pong)
  local k = 1 - math.exp(-dt * 14)
  scroll = scroll + (currentPage() - scroll) * k
  if math.abs(currentPage() - scroll) < 0.001 then scroll = currentPage() end
  local tx, ty = localPos(selected)
  k = 1 - math.exp(-dt * 18)
  cursor.x = cursor.x + (tx - cursor.x) * k
  cursor.y = cursor.y + (ty - cursor.y) * k

  local mx, my = Screen.mouse()

  -- Clic o tocco: si decide quando si alza il dito. Un trascinamento
  -- di lato sfoglia le pagine, un tocco fermo apre la carta.
  if press and not Screen.down() then
    local dx, dy = mx - press.x, my - press.y
    if TALL and math.abs(dy) >= SWIPE and math.abs(dy) > math.abs(dx) then
      turnPage(dy < 0 and 1 or -1)       -- in verticale: su = pagina dopo
    elseif not TALL and math.abs(dx) >= SWIPE and math.abs(dx) > math.abs(dy) then
      turnPage(dx < 0 and 1 or -1)
    elseif press.slot and cardAt(mx, my) == press.slot then
      -- col dito: il primo tocco sceglie la cartuccia, il secondo la
      -- apre (sul telefono le schede sono grandi: basta un tocco)
      if press.touch and press.was ~= press.slot and not Platform.mobile then
        selected = press.slot
        Sfx.play("move")
      else
        selected = press.slot
        open(press.slot)
      end
    end
    press = nil
  end

  -- Mouse: se si muove sopra una carta, la seleziona
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = cardAt(mx, my)
    if i and i ~= selected and not press then
      selected = i
      Sfx.play("move")
    end
  end
end

-- ---------------------------------------------------------
-- Una carta: riquadro icona a sinistra, testi a destra.
-- ---------------------------------------------------------
local function drawCard(i, x, y)
  local game = items[i]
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
  if not TALL then
    Ui.text(string.format("%02d", i), tx, y + 12, active and Ui.C.accent or Ui.C.mid, Fonts.tiny)
  end

  if game then
    -- L'icona la disegna il gioco stesso, dentro il suo riquadro.
    -- Lo scissor "ritaglia" (vuole pixel della finestra: transformPoint
    -- fa la conversione con tutti gli spostamenti e gli zoom attivi).
    -- intersectScissor tiene anche il ritaglio del display.
    local sx, sy, sw, sh = love.graphics.getScissor()
    local wx, wy = love.graphics.transformPoint(ix, iy)
    local wx2, wy2 = love.graphics.transformPoint(ix + iw, iy + ih)
    love.graphics.intersectScissor(wx, wy, math.max(0, wx2 - wx), math.max(0, wy2 - wy))
    game.icon(ix, iy, iw, ih)
    if sx then love.graphics.setScissor(sx, sy, sw, sh) else love.graphics.setScissor() end

    -- Titolo lungo (es. MINESWEEPER)? Font più piccolo, così resta nella carta
    local titleFont = Fonts.bold
    if Fonts.width(titleFont, game.title) > x + CARD_W - tx - 10 then titleFont = Fonts.small end
    if TALL then
      -- In verticale: testi centrati in altezza, la pillola a destra
      -- solo sulla scheda scelta (un tocco su quella la apre)
      local my = y + (CARD_H - 62) / 2
      Ui.text(string.format("%02d", i), tx, my, active and Ui.C.accent or Ui.C.mid, Fonts.tiny)
      Ui.text(game.title, tx, my + 18, Ui.C.ink, titleFont)
      Ui.text(game.info, tx, my + 44, Ui.C.mid, Platform.mobile and Fonts.small or Fonts.tiny)
      if active and not Platform.mobile then
        local text = (Platform.touch and "TAP  " or "ENTER  ") .. (cat and "PLAY" or "OPEN")
        local w = Fonts.width(Fonts.tiny, text) + 16
        Ui.chip(text, x + CARD_W - w - 12, y + (CARD_H - 24) / 2, true, 24)
      end
    else
      Ui.text(game.title, tx, y + 34, Ui.C.ink, titleFont)
      Ui.text(game.info, tx, y + 60, Ui.C.mid, Fonts.tiny)
      if not Platform.mobile then Ui.chip(active and ((Platform.touch and "TAP  " or "ENTER  ") .. (cat and "PLAY" or "OPEN")) or "READY",
        tx, y + CARD_H - 30, active) end
    end
  else
    -- Slot libero: una crocetta al centro e la scritta
    love.graphics.setColor(Ui.C.line)
    local cx, cy = ix + iw / 2, iy + ih / 2
    love.graphics.line(cx - 6, cy, cx + 6, cy)
    love.graphics.line(cx, cy - 6, cx, cy + 6)
    local my = TALL and (y + (CARD_H - 62) / 2 - 16) or y
    if TALL then Ui.text(string.format("%02d", i), tx, my + 16, active and Ui.C.accent or Ui.C.line, Fonts.tiny) end
    Ui.text("- - -", tx, my + 34, Ui.C.line, Fonts.bold)
    Ui.text("EMPTY SLOT", tx, my + 60, Ui.C.line, Fonts.tiny)
  end
end

-- Una freccia a punti (5 punti di altezza), punta a sinistra (d = -1) o a destra
local function drawArrow(cx, cy, d, on)
  love.graphics.setColor(on and Ui.C.ink or Ui.C.line)
  local p = 5
  for row = -2, 2 do
    local n = 3 - math.abs(row)          -- 1, 2, 3, 2, 1 punti
    for c = 0, n - 1 do
      local x = cx + d * (c - 1) * p
      love.graphics.rectangle("fill", x - 1.5, cy + row * p - 1.5, 3, 3)
    end
  end
end

-- Indicatore delle pagine: un punto per pagina, quella attuale è
-- una "pillola" arancione (come i led di selezione dei sintetizzatori)
local function drawPageDots(y)
  local n = pageCount()
  if TALL then
    -- In verticale: punti centrati, e sotto come si sfoglia
    local w = 0
    for p = 1, n do w = w + ((p == currentPage()) and 20 or 6) + 8 end
    local x = GRID_X + (GRID_W - (w - 8)) / 2
    for p = 1, n do
      local on = (p == currentPage())
      local dw = on and 20 or 6
      love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
      love.graphics.rectangle("fill", x, y, dw, 6, 3)
      x = x + dw + 8
    end
    if n > 1 then
      Ui.text(Platform.touch and "SWIPE UP FOR MORE" or "PGUP / PGDN · WHEEL · SWIPE UP",
        GRID_X, y + 14, Ui.C.mid, Fonts.tiny, "center", GRID_W)
    end
    return
  end
  local w = 0
  for p = 1, n do w = w + ((p == currentPage()) and 20 or 6) + 8 end
  w = w - 8
  local x = GRID_X + (GRID_W - w) / 2
  for p = 1, n do
    local on = (p == currentPage())
    local dw = on and 20 or 6
    love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", x, y, dw, 6, 3)
    x = x + dw + 8
  end
  Ui.text(string.format("PAGE %02d / %02d", currentPage(), n), GRID_X, y - 4, Ui.C.mid, Fonts.tiny,
    "right", GRID_W)
  if n > 1 then
    Ui.text(Platform.touch and "SWIPE FOR MORE" or "PGUP / PGDN · WHEEL · SWIPE", GRID_X, y - 4, Ui.C.line, Fonts.tiny)
  end
end

function M.draw()
  relayout()
  -- Se un controllo ha trovato una versione nuova, lo diciamo anche qui
  local status = cat and string.format("%s · %02d GAMES", cat.title, #items)
    or string.format("%02d GAMES · %02d CATEGORIES", #Registry.games, #items)
  if Update.status == "available" then status = "UPDATE AVAILABLE · PRESS U" end
  Ui.header("OMARCADE", { { "GAMES", true }, { "UPDATES", Update.status == "available" }, { "GRAPHICS", false } }, status, true)
  Ui.panel()

  love.graphics.push()
  love.graphics.translate(L.FIELD_X + BX, L.FIELD_Y + BY)
  love.graphics.scale(ZOOM)
  -- Font ricreati per l'ingrandimento, così il testo resta nitido
  Fonts.use(Screen.scale * ZOOM)

  local game = items[selected]
  local label = game and ("> " .. game.title) or "> EMPTY SLOT"
  -- dentro una categoria il titolo a punti è il suo nome
  local title = cat and cat.title or "OMARCADE"
  if TALL then
    -- In verticale: titolo a punti centrato, sotto il gioco scelto
    Dot.drawCentered(title, GRID_X + GRID_W / 2, TOP + 8, 6, Ui.C.ink, Ui.C.ghost)
    Ui.text(label, GRID_X, TOP + 60, Ui.C.accent, Fonts.medium, "center", GRID_W)
  else
    Dot.draw(title, GRID_X, TOP + 28, 6, Ui.C.ink, Ui.C.ghost)
    Ui.text(label, GRID_X, TOP + 40, Ui.C.accent, Fonts.medium, "right", GRID_W)
    Ui.text(cat and (Platform.touch and "CHOOSE A GAME" or "CHOOSE A GAME · ESC BACK") or "CHOOSE A CATEGORY", GRID_X, TOP + 62, Ui.C.mid, Fonts.tiny, "right", GRID_W)
  end

  -- Il nastro delle pagine, ritagliato sul display: le pagine
  -- entrano ed escono dai bordi del rettangolo bianco
  local fx, fy, fw, fh = Screen.field()
  local s = Screen.scale
  if TALL then
    -- in verticale le pagine scorrono in su: ritagliate sulla colonna,
    -- così non passano sopra il titolo
    local wx, wy = love.graphics.transformPoint(GRID_X - 8, GRID_Y - 8)
    local _, wy2 = love.graphics.transformPoint(GRID_X, GRID_Y + GRID_H + 8)
    love.graphics.setScissor(Screen.ox + fx * s, wy, fw * s, wy2 - wy)
  else
    love.graphics.setScissor(Screen.ox + fx * s, Screen.oy + fy * s, fw * s, fh * s)
  end
  love.graphics.push()
  love.graphics.translate(-(scroll - 1) * PAGE_DX, -(scroll - 1) * PAGE_DY)
  for page = 1, pageCount() do
    if math.abs(page - scroll) < 1.2 then
      for i = (page - 1) * PER_PAGE + 1, page * PER_PAGE do
        local x, y = cardPos(i)
        drawCard(i, x, y)
      end
    end
  end

  -- Cornice arancione della selezione (sulla pagina della carta scelta)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.setLineWidth(2)
  local ox, oy = (currentPage() - 1) * PAGE_DX, (currentPage() - 1) * PAGE_DY
  love.graphics.rectangle("line", ox + cursor.x - 3, oy + cursor.y - 3, CARD_W + 6, CARD_H + 6, 6)
  love.graphics.setLineWidth(1)
  love.graphics.pop()
  love.graphics.setScissor()

  -- Frecce ai lati (spente se da quella parte non c'è una pagina)
  if pageCount() > 1 and not TALL then
    local cy = GRID_Y + GRID_H / 2
    drawArrow(GRID_X - SIDE / 2 - 2, cy, -1, currentPage() > 1)
    drawArrow(GRID_X + GRID_W + SIDE / 2 + 2, cy, 1, currentPage() < pageCount())
  end
  if not catScreen() then drawPageDots(GRID_Y + GRID_H + 18) end

  Fonts.use(Screen.scale)
  love.graphics.pop()

  Ui.footer(
    { { selected / totalSlots(), "ink", "SLOT", string.format("%02d", selected) },
      { (currentPage() - 1) / math.max(1, pageCount() - 1), "mid", "PAGE",
        string.format("%d/%d", currentPage(), pageCount()) },
      { (Ui.time * 0.1) % 1, "white", "T", string.format("%03d", math.floor(Ui.time) % 1000) },
      Ui.volumeKnob() },
    cat and { { "ARROWS", "SELECT" }, { "PGUP/DN", "PAGE" }, { "ENTER", "PLAY" }, { "ESC", "BACK" } }
      or { { "ARROWS", "SELECT" }, { "PGUP/DN", "PAGE" }, { "ENTER", "OPEN" }, { "U", "UPDATES" }, { "ESC", "QUIT" } },
    { { "TAP", cat and "PLAY" or "OPEN" }, { "SWIPE", "PAGE" } })
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  local before = selected
  local page = currentPage()
  local first = (page - 1) * PER_PAGE          -- slot prima della pagina
  local k = selected - first - 1               -- posizione nella pagina, da 0
  local col, row = k % COLS, math.floor(k / COLS)

  if key == "left" or key == "a" then
    if col > 0 then
      selected = selected - 1
    else
      -- oltre il bordo: ultima colonna della pagina prima (o dell'ultima)
      local p = (page - 2) % pageCount() + 1
      selected = (p - 1) * PER_PAGE + row * COLS + COLS
    end
  elseif key == "right" or key == "d" then
    if col < COLS - 1 then
      selected = selected + 1
    else
      local p = page % pageCount() + 1
      selected = (p - 1) * PER_PAGE + row * COLS + 1
    end
  elseif key == "up" or key == "w" then
    selected = first + ((row - 1) % ROWS) * COLS + col + 1
  elseif key == "down" or key == "s" then
    selected = first + ((row + 1) % ROWS) * COLS + col + 1
  elseif key == "pageup" or key == "q" or key == "[" then
    turnPage(-1)
    return
  elseif key == "pagedown" or key == "e" or key == "]" then
    turnPage(1)
    return
  elseif key == "home" then
    selected = 1
  elseif key == "end" then
    selected = math.max(1, #items)
  elseif key == "return" or key == "kpenter" or key == "space" then
    open(selected)
  elseif tonumber(key) and tonumber(key) >= 1 and tonumber(key) <= PER_PAGE then
    -- 1-6: slot della pagina che stai guardando
    selected = first + tonumber(key)
    open(selected)
  elseif key == "u" or key == "tab" then
    openUpdates()
  elseif key == "g" then
    openGraphics()
  elseif key == "escape" or key == "backspace" then
    if not back() and key == "escape" then love.event.quit() end
    return
  end
  selected = math.max(1, math.min(selected, totalSlots()))   -- griglie non piene
  if selected ~= before then Sfx.play("move") end
end

function M.mousepressed(x, y, button, istouch)
  -- tasto destro (o "indietro" del mouse): dai giochi alle categorie
  if button == 2 or button == 4 then back() return end
  if button ~= 1 then return end
  -- La pillola UPDATES in alto apre la schermata degli aggiornamenti
  if Ui.chipAt(x, y) == 2 then openUpdates() return end
  if Ui.chipAt(x, y) == 3 then openGraphics() return end
  local d = arrowAt(x, y)
  if d and pageCount() > 1 then turnPage(d) return end
  -- La carta si apre quando si alza il dito (vedi update), così un
  -- trascinamento di lato può sfogliare le pagine
  press = { x = x, y = y, slot = cardAt(x, y), touch = istouch, was = selected }
end

function M.wheelmoved(dx, dy)
  if wheelWait > 0 then return end
  local d = (math.abs(dx) > math.abs(dy)) and dx or -dy
  if d == 0 then return end
  if turnPage(d > 0 and 1 or -1) then wheelWait = WHEEL_PAUSE end
end

return M
