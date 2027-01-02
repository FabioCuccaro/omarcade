-- =========================================================
-- launcher/launcher.lua – la prima schermata della piattaforma
-- Scopo: mostrare i giochi in una griglia di quadrati (anteprima e
-- titolo sotto) e aprirli. Si naviga con le frecce, col mouse o col
-- dito, e si apre con Invio, un clic o un tocco.
--
-- Le CATEGORIE (ARCADE, LOGIC, CARDS, BOARD: vedi
-- launcher/categories.lua) sono sempre in vista: in fila sopra la
-- griglia in verticale, in colonna a sinistra in orizzontale.
--
-- I giochi stanno in PAGINE, messe in fila come su un nastro: prima
-- quelle di ARCADE, poi LOGIC e così via. Sfogliando oltre l'ultima
-- pagina di una categoria si passa alla prossima. Quanti quadrati per
-- pagina dipende dalla forma del display (vedi relayout):
--   PC               5 x 3 = 15
--   telefono dritto  3 x 5 = 15
--   telefono girato  6 x 2 = 12 (con tre righe sarebbero minuscoli)
--   finestra quadrata 4 x 3 = 12
--
-- Il launcher NON conosce i giochi uno per uno: legge la lista
-- Registry.games e per ognuno usa solo i campi comuni
-- (id, title, icon, start, category). Aggiungere un gioco = una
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
local Theme        = require("core.theme")
local Update       = require("core.update")
local Categories   = require("launcher.categories")
local Tiles        = require("launcher.tiles")

local M = {}

-- Questa schermata ha anche il disegno verticale (vedi core/screen.lua)
M.portrait = true

local GAP = 10            -- spazio tra i quadrati
local PAD = 12            -- margine della griglia dentro il display
local TITLE_H = 24        -- la riga del titolo sotto ogni quadrato
local DOTS_H = 22         -- la riga dei punti delle pagine, in basso
local RAIL_W = 132        -- la colonna delle categorie, in orizzontale
local TAB_H = 46          -- le categorie in verticale
local LONGEST = 13        -- lettere del titolo più lungo (CHESS PUZZLES)
local SWIPE = 48          -- px di trascinamento per cambiare pagina
local STILL = 10          -- px: sotto, il tocco è un tocco e non un trascinamento
local WHEEL_PAUSE = 0.25  -- s tra due pagine con la rotella (i touchpad mandano raffiche)

-- Le misure, decise da relayout() in coordinate della tela
local cols, rows = 5, 3
local size = 100                          -- lato di un quadrato
local area = { x = 0, y = 0, w = 0, h = 0 }   -- dove scorre la griglia
local gridX, gridY = 0, 0                 -- primo quadrato di una pagina ferma
local tabs = {}                           -- i pulsanti delle categorie: x, y, w, h

local cats = {}           -- le categorie (Categories.list)
local pages = {}          -- il nastro: { cat = indice, first = bool, games = {...} }
local page, slot = 1, 1   -- pagina e quadrato scelti
local scroll = 1          -- pagina mostrata, animata (1.0 = prima pagina ferma)
local lastMouse = { x = -1, y = -1 }
local press               -- clic/tocco in corso: { x, y, slot, scroll }
local wheelWait = 0

local function chosen() return pages[page] and pages[page].games[slot] end

-- ---------------------------------------------------------
-- Divide i giochi in pagine da cols x rows. Il gioco scelto resta
-- scelto anche se la pagina ora ne contiene di più o di meno
-- (telefono girato, finestra cambiata).
-- ---------------------------------------------------------
local function paginate()
  local keep = chosen()
  pages = {}
  local per = cols * rows
  for c, cat in ipairs(cats) do
    for i = 1, #cat.games, per do
      local games = {}
      for k = i, math.min(i + per - 1, #cat.games) do
        games[#games + 1] = cat.games[k]
        if cat.games[k] == keep then page, slot = #pages + 1, #games end
      end
      pages[#pages + 1] = { cat = c, first = (i == 1), games = games }
    end
  end
  page = math.max(1, math.min(page, #pages))
  slot = math.max(1, math.min(slot, pages[page] and #pages[page].games or 1))
  scroll = page
  press = nil
end

-- ---------------------------------------------------------
-- Sceglie colonne e righe, e il quadrato più grande che ci sta
-- ---------------------------------------------------------
local function relayout()
  local fx, fy, fw, fh = Screen.field()
  local c, r
  tabs = {}
  if Screen.portrait then
    c, r = 3, 5
    local w = (fw - 2 * PAD - (#cats - 1) * 8) / #cats
    for i = 1, #cats do
      tabs[i] = { x = fx + PAD + (i - 1) * (w + 8), y = fy + PAD, w = w, h = TAB_H }
    end
    area.x, area.w = fx, fw
    area.y = fy + PAD + TAB_H + 12
  else
    if fw < fh * 1.35 then c, r = 4, 3
    elseif L.PHONE then c, r = 6, 2
    else c, r = 5, 3 end
    local h = math.min(72, (fh - 2 * PAD - (#cats - 1) * 8) / #cats)
    local top = fy + (fh - #cats * h - (#cats - 1) * 8) / 2
    for i = 1, #cats do
      tabs[i] = { x = fx + PAD, y = top + (i - 1) * (h + 8), w = RAIL_W, h = h }
    end
    area.x = fx + PAD + RAIL_W + 4
    area.w = fx + fw - area.x
    area.y = fy + PAD
  end
  area.h = fy + fh - DOTS_H - area.y

  size = math.floor(math.min((area.w - 2 * PAD - (c - 1) * GAP) / c,
                             (area.h - (r - 1) * GAP) / r - TITLE_H))
  -- Una pagina piena è centrata; le altre partono dallo stesso angolo
  gridX = area.x + (area.w - c * size - (c - 1) * GAP) / 2
  gridY = area.y + math.max(0, (area.h - r * (size + TITLE_H) - (r - 1) * GAP) / 2)

  if c ~= cols or r ~= rows or #pages == 0 then
    cols, rows = c, r
    paginate()
  end
end

-- Angolo del quadrato k di una pagina ferma
local function slotPos(k)
  local col, row = (k - 1) % cols, math.floor((k - 1) / cols)
  return gridX + col * (size + GAP), gridY + row * (size + TITLE_H + GAP)
end

local function inArea(x, y)
  return x >= area.x and x < area.x + area.w and y >= area.y - 6 and y < area.y + area.h + DOTS_H
end

-- Quale quadrato (con il suo titolo) c'è sotto il punto (x, y)?
local function slotAt(x, y)
  if not pages[page] or not inArea(x, y) then return nil end
  for k = 1, #pages[page].games do
    local sx, sy = slotPos(k)
    if x >= sx - GAP / 2 and x < sx + size + GAP / 2 and y >= sy and y < sy + size + TITLE_H then return k end
  end
  return nil
end

local function tabAt(x, y)
  for i, t in ipairs(tabs) do
    if x >= t.x - 4 and x < t.x + t.w + 4 and y >= t.y - 4 and y < t.y + t.h + 4 then return i end
  end
  return nil
end

local function open(game)
  if not game then return end
  Sfx.play("select")
  print("Launcher: apro " .. game.title)
  WinTitle.game(game)         -- titolo della finestra: "OMARCADE · NOME"
  Registry.current = game     -- per la schermata RULES
  game.start()
end

-- Va alla pagina n (se esiste); k = il quadrato da scegliere, di
-- solito lo stesso. Restituisce false se il nastro è finito.
local function goTo(n, k)
  if not pages[n] then
    Sfx.play("select", 0.5)
    return false
  end
  Sfx.play("move", n > page and 1.2 or 0.9)
  page = n
  slot = math.max(1, math.min(k or slot, #pages[n].games))
  return true
end

-- Alla prima pagina della categoria c
local function goCategory(c)
  for n, p in ipairs(pages) do
    if p.cat == c and p.first then goTo(n, 1) return end
  end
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

local function rebuild()
  cats = Categories.list()
  relayout()
  paginate()
end

-- Per gli screenshot: love game --category logic
function M.showCategory(id)
  rebuild()
  for n, p in ipairs(pages) do
    if p.first and cats[p.cat].id == id then page, slot, scroll = n, 1, n end
  end
end

-- Per gli screenshot: love game --page 2 (sul nastro intero)
function M.showPage(n)
  rebuild()
  page = math.max(1, math.min(#pages, n))
  slot, scroll = 1, page
end

function M.enter(previousState, params)
  print("Entered state: launcher")
  WinTitle.reset()
  rebuild()                   -- tornando da un gioco si ritrova la sua pagina
  -- Il mouse seleziona solo quando SI MUOVE (non appena si entra)
  lastMouse.x, lastMouse.y = Screen.mouse()
end

function M.update(dt)
  relayout()
  wheelWait = math.max(0, wheelWait - dt)
  local mx, my = Screen.mouse()

  if press then
    local dx, dy = mx - press.x, my - press.y
    if math.abs(dx) > STILL and math.abs(dx) > math.abs(dy) then press.drag = true end
    if Screen.down() then
      -- la pagina segue il dito; ai due capi del nastro fa resistenza
      if press.drag then
        scroll = press.scroll - dx / area.w
        if scroll < 1 then scroll = 1 - (1 - scroll) * 0.3 end
        if scroll > #pages then scroll = #pages + (scroll - #pages) * 0.3 end
      end
    else
      if press.drag then
        if math.abs(dx) >= SWIPE then goTo(page + (dx < 0 and 1 or -1)) end
      elseif press.slot and slotAt(mx, my) == press.slot then
        slot = press.slot
        press = nil
        open(chosen())
        return
      end
      press = nil
    end
  end

  -- La pagina "scivola" verso la sua posizione (come il cursore di Pong)
  if not (press and press.drag) then
    scroll = scroll + (page - scroll) * (1 - math.exp(-dt * 14))
    if math.abs(page - scroll) < 0.001 then scroll = page end
  end

  -- Mouse: se si muove sopra un quadrato, lo sceglie
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local k = slotAt(mx, my)
    if k and k ~= slot and not press then
      slot = k
      Sfx.play("move")
    end
  end

  -- Le anteprime delle pagine accanto si caricano una per frame
  for _, n in ipairs({ page, page + 1, page - 1 }) do
    if pages[n] and Tiles.preload(pages[n].games) then break end
  end
end

-- ---------------------------------------------------------
-- I pulsanti delle categorie: arancione quella della pagina scelta.
-- In colonna hanno anche il numero dei giochi.
-- ---------------------------------------------------------
local function drawTabs()
  local current = pages[page] and pages[page].cat
  for i, t in ipairs(tabs) do
    local on = (i == current)
    love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
    love.graphics.rectangle("fill", t.x, t.y, t.w, t.h, 6)
    if not on then
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", t.x + 0.5, t.y + 0.5, t.w - 1, t.h - 1, 6)
    end
    local font = Fonts.label(16)
    local y = t.y + t.h / 2 - Fonts.height(font) / 2
    if Screen.portrait then
      Ui.text(cats[i].title, t.x, y, on and Ui.C.white or Ui.C.ink, font, "center", t.w)
    else
      Ui.text(cats[i].title, t.x + 12, y, on and Ui.C.white or Ui.C.ink, font)
      Ui.text(tostring(#cats[i].games), t.x, y, on and Ui.C.white or Ui.C.mid, font, "right", t.w - 12)
    end
  end
end

-- Una pagina del nastro, spostata di dx
local function drawPage(n, dx)
  -- Il titolo più lungo deve stare nel quadrato, più un filo di spazio
  local em = Theme.classic and 0.69 or 0.6
  local font = Fonts.label(math.max(9, math.min(17, (size + GAP * 0.6) / (LONGEST * em))))
  local ty = (TITLE_H - Fonts.height(font)) / 2 + 1
  for k, game in ipairs(pages[n].games) do
    local x, y = slotPos(k)
    x = x + dx
    Tiles.draw(game, x, y, size)
    local on = (n == page and k == slot)
    -- Sul telefono si tocca: la cornice c'è solo sotto il dito
    if Platform.mobile then on = on and press and press.slot == k and not press.drag end
    if on then
      love.graphics.setColor(Ui.C.accent)
      love.graphics.setLineWidth(3)
      Tiles.frame(x, y, size, 2)
      love.graphics.setLineWidth(1)
    end
    Ui.text(game.title, x - GAP / 2, y + size + ty, on and Ui.C.accent or Ui.C.ink, font, "center", size + GAP)
  end
end

-- Indicatore delle pagine della categoria: un punto per pagina, quella
-- attuale è una "pillola" arancione. Una pagina sola: niente punti.
local function drawPageDots()
  local first, last
  for n, p in ipairs(pages) do
    if p.cat == pages[page].cat then first, last = first or n, n end
  end
  if first == last then return end
  local w = (last - first) * 14 + 20
  local x, y = area.x + (area.w - w) / 2, area.y + area.h + DOTS_H / 2 - 3
  for n = first, last do
    local on = (n == page)
    love.graphics.setColor(on and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", x, y, on and 20 or 6, 6, 3)
    x = x + (on and 20 or 6) + 8
  end
end

function M.draw()
  relayout()
  -- Se un controllo ha trovato una versione nuova, lo diciamo anche qui
  local status = string.format("%02d GAMES", #Registry.games)
  if Update.status == "available" then status = "UPDATE AVAILABLE · PRESS U" end
  Ui.header("OMARCADE", { { "GAMES", true }, { "UPDATES", Update.status == "available" }, { "GRAPHICS", false } }, status, true)
  Ui.panel()
  drawTabs()

  -- Il nastro delle pagine, ritagliato sulla sua parte di display
  local s = Screen.scale
  love.graphics.setScissor(Screen.ox + area.x * s, Screen.oy + (area.y - 6) * s, area.w * s, (area.h + 6) * s)
  for n = 1, #pages do
    if math.abs(n - scroll) < 1 then drawPage(n, (n - scroll) * area.w) end
  end
  love.graphics.setScissor()
  if pages[page] then drawPageDots() end

  Ui.footer(
    { { slot / math.max(1, cols * rows), "ink", "SLOT", string.format("%02d", slot) },
      { (page - 1) / math.max(1, #pages - 1), "mid", "PAGE", string.format("%d/%d", page, #pages) },
      { (Ui.time * 0.1) % 1, "white", "T", string.format("%03d", math.floor(Ui.time) % 1000) },
      Ui.volumeKnob() },
    { { "ARROWS", "SELECT" }, { "TAB", "CATEGORY" }, { "ENTER", "PLAY" },
      { "ESC", (page > 1 and not Platform.touch) and "START" or "QUIT" } },
    { { "TAP", "PLAY" }, { "SWIPE", "PAGE" } })
end

-- ---------------------------------------------------------
-- Tasti
-- ---------------------------------------------------------
-- Oltre il bordo si passa alla pagina accanto, sulla stessa riga
local function moveSide(d)
  local col, row = (slot - 1) % cols, math.floor((slot - 1) / cols)
  local inside = d < 0 and col > 0 or d > 0 and col < cols - 1 and slot < #pages[page].games
  if inside then
    slot = slot + d
    Sfx.play("move")
  else
    goTo(page + d, row * cols + (d > 0 and 1 or cols))
  end
end

local function moveRow(d)
  local n = #pages[page].games
  local last = math.floor((n - 1) / cols)
  local row = (math.floor((slot - 1) / cols) + d) % (last + 1)
  local to = math.min(n, row * cols + (slot - 1) % cols + 1)
  if to ~= slot then slot = to; Sfx.play("move") end
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "u" then openUpdates() return end
  if key == "g" then openGraphics() return end
  if key == "escape" then
    -- Da una pagina più avanti si torna prima all'inizio: così un
    -- "indietro" di troppo sul telefono non chiude l'app
    if page > 1 then goTo(1, 1) else love.event.quit() end
    return
  end
  if not pages[page] then return end

  if key == "left" or key == "a" then moveSide(-1)
  elseif key == "right" or key == "d" then moveSide(1)
  elseif key == "up" or key == "w" then moveRow(-1)
  elseif key == "down" or key == "s" then moveRow(1)
  elseif key == "pageup" or key == "q" or key == "[" then goTo(page - 1)
  elseif key == "pagedown" or key == "e" or key == "]" then goTo(page + 1)
  elseif key == "tab" then
    local back = love.keyboard.isDown("lshift", "rshift")
    goCategory((pages[page].cat - 1 + (back and -1 or 1)) % #cats + 1)
  elseif key == "home" then goTo(1, 1)
  elseif key == "end" then goTo(#pages, cols * rows)
  elseif key == "return" or key == "kpenter" or key == "space" then open(chosen())
  elseif tonumber(key) and pages[page].games[tonumber(key)] then
    slot = tonumber(key)          -- 1-9: i primi quadrati della pagina
    open(chosen())
  end
end

function M.mousepressed(x, y, button)
  if button ~= 1 then return end
  -- Le pillole in alto aprono aggiornamenti e impostazioni
  local chip = Ui.chipAt(x, y)
  if chip == 2 then openUpdates() return end
  if chip == 3 then openGraphics() return end
  local c = tabAt(x, y)
  if c then goCategory(c) return end
  if not inArea(x, y) then return end
  -- Un quadrato si apre quando si alza il dito (vedi update), così un
  -- trascinamento può sfogliare le pagine
  press = { x = x, y = y, slot = slotAt(x, y), scroll = scroll }
  if press.slot then slot = press.slot end
end

function M.wheelmoved(dx, dy)
  if wheelWait > 0 then return end
  local d = (math.abs(dx) > math.abs(dy)) and dx or -dy
  if d == 0 then return end
  if goTo(page + (d > 0 and 1 or -1)) then wheelWait = WHEEL_PAUSE end
end

return M
