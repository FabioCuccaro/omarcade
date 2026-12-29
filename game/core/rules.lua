-- =========================================================
-- core/rules.lua
-- Scopo: la schermata RULES, uguale per tutti i giochi. Si apre
-- sopra quello che c'è (menu del gioco o pausa), copre il display
-- e mostra le regole a pagine; chiudendola si torna dove si era,
-- senza perdere la partita.
--
-- Ogni gioco scrive solo il testo, nella sua scheda (init.lua):
--   rules = {
--     { "GOAL",  "Clear every line ...", "..." },
--     { "KEYS",  "←/→ move · ↑ rotate", "..." },
--     { "TOUCH", "Swipe to move · tap to rotate" },
--     { "SCORE", "..." },
--   }
-- Ogni sezione: prima il titolo (in arancione), poi le righe.
-- Le righe non vanno a capo da sole: devono stare in TEXT_W pixel
-- (lo controlla tests/rules).
--
-- Come si apre:
--   Rules.open()        regole del gioco aperto (Registry.current)
--   Rules.open(game)    regole di una scheda precisa
-- Il menu di ogni gioco ha la riga RULES, la pausa comune
-- (core/pause.lua) il pulsante RULES. Mentre è aperta, la schermata
-- riceve tasti, clic e tocchi al posto dello stato sotto
-- (vedi StateManager.overlay).
--
-- Comandi: ←/→ (o A/D, ↑/↓) sfogliano, Invio/spazio va avanti e
-- sull'ultima pagina chiude, ESC/Backspace/R chiude.
-- Col dito: swipe a sinistra/destra, oppure i tasti ◀ ▶ e CLOSE.
-- In orizzontale le sezioni stanno su due colonne, in verticale su una.
-- =========================================================

local Registry     = require("core.registry")
local StateManager = require("core.state_manager")
local Screen       = require("core.screen")
local Fonts        = require("core.fonts")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Theme        = require("core.theme")
local Dot          = require("core.dotfont")
local L            = require("core.layout")

local M = {}

M.TEXT_W = 400        -- larghezza massima di una riga (tela, font small)
M.MAX_LINES = 8       -- righe al massimo per sezione (titolo escluso)

local LINE_H = 20     -- un rigo di testo
local HEAD_H = 22     -- il titolo di una sezione
local GAP = 12        -- spazio tra due sezioni
local TOP = 92        -- titolo + nome del gioco
local BAR_H = 44      -- in fondo: ◀  1/2  ▶   CLOSE
local SWIPE = 50      -- pixel per uno swipe

local game = nil      -- la scheda aperta
local page = 1
local pages = {}      -- pages[p] = { colonne = { {sezioni...}, ... } }
local layoutKey = ""  -- quando cambia (giro il telefono), si rifanno le pagine
local rects = {}
local press = nil     -- dove è sceso il dito (per lo swipe)

function M.isOpen() return game ~= nil end
function M.page() return page, #pages end

-- Altezza di una sezione sullo schermo
local function sectionH(sec)
  return HEAD_H + (#sec - 1) * LINE_H
end

-- ---------------------------------------------------------
-- Le pagine: le sezioni riempiono una colonna dopo l'altra
-- (2 colonne in orizzontale se c'è posto, 1 in verticale).
-- ---------------------------------------------------------
-- Sul telefono i tasti in fondo sono più alti
local function barH() return L.PHONE and 56 or BAR_H end

-- Telefono dritto: una colonna sola, quindi si ingrandisce tutto
-- finché il testo riempie la larghezza (zoom)
local function zoom()
  if not (L.PHONE and Screen.portrait) then return 1 end
  local _, _, fw = Screen.field()
  return math.max(1, (fw - 28) / (M.TEXT_W + 12))
end

local function geometry()
  local k = zoom()
  local fx, fy, fw, fh = Screen.field()
  fx, fy, fw, fh = fx / k, fy / k, fw / k, fh / k
  local cols = (fw >= 2 * M.TEXT_W + 72) and 2 or 1
  local colH = fh - TOP - barH() - 16
  return fx, fy, fw, fh, cols, colH
end

-- Altezza di una colonna di sezioni
local function columnH(list, from, to)
  local h = 0
  for i = from, to do h = h + sectionH(list[i]) + (i > from and GAP or 0) end
  return h
end

-- Due colonne della stessa pagina: le sezioni si dividono in modo che
-- le colonne siano alte più o meno uguali (non tutto a sinistra)
local function balance(p, colH)
  local all = {}
  for _, col in ipairs(p) do
    for _, sec in ipairs(col) do all[#all + 1] = sec end
  end
  local bestK, bestH
  for k = 1, #all - 1 do
    local a, b = columnH(all, 1, k), columnH(all, k + 1, #all)
    if a <= colH and b <= colH and (not bestH or math.max(a, b) < bestH) then
      bestK, bestH = k, math.max(a, b)
    end
  end
  if not bestK then return p end
  local left, right = {}, {}
  for i, sec in ipairs(all) do
    if i <= bestK then left[#left + 1] = sec else right[#right + 1] = sec end
  end
  return { left, right }
end

local function paginate()
  local _, _, fw, fh, cols, colH = geometry()
  local key = fw .. "x" .. fh
  if key == layoutKey and #pages > 0 then return end
  layoutKey = key
  pages = {}
  local column, used = {}, 0
  local columns = {}
  for _, sec in ipairs(game.rules or {}) do
    local h = sectionH(sec)
    if #column > 0 and used + GAP + h > colH then
      columns[#columns + 1] = column
      column, used = {}, 0
    end
    column[#column + 1] = sec
    used = used + (#column > 1 and GAP or 0) + h
  end
  if #column > 0 then columns[#columns + 1] = column end
  for i = 1, #columns, cols do
    local p = {}
    for c = 0, cols - 1 do p[#p + 1] = columns[i + c] end
    if #p == 2 then p = balance(p, colH) end
    pages[#pages + 1] = p
  end
  if #pages == 0 then pages[1] = { { { "RULES", "No rules yet." } } } end
  page = math.max(1, math.min(page, #pages))
end

-- Solo per i test: quante pagine servono con la tela di adesso
function M.pageCount(g)
  local before = game
  game, layoutKey, pages = g, "", {}
  paginate()
  local n = #pages
  game, layoutKey, pages = before, "", {}
  return n
end

function M.open(g)
  g = g or Registry.current
  if not g then return end
  game, page, layoutKey, pages, press = g, 1, "", {}, nil
  StateManager.setOverlay(M)
  Sfx.play("select")
end

function M.close()
  game, press = nil, nil
  if StateManager.overlay == M then StateManager.setOverlay(nil) end
  Sfx.play("select", 0.5)
end

local function turn(d)
  local p = math.max(1, math.min(#pages, page + d))
  if p ~= page then
    page = p
    Sfx.play("move")
  else
    Sfx.play("nope")
  end
end

-- ---------------------------------------------------------
-- Disegno (coordinate della tela, dopo lo stato sotto)
-- ---------------------------------------------------------
local function button(id, x, y, w, h, label, on)
  love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
  love.graphics.rectangle("fill", x, y, w, h, 5)
  if not on then
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 5)
  end
  rects[#rects + 1] = { id = id, x = x, y = y, w = w, h = h }
  return on and Ui.C.white or Ui.C.ink
end

local function arrow(id, x, y, w, h, dir, enabled)
  local ink = button(id, x, y, w, h)
  local cx, cy = x + w / 2, y + h / 2
  love.graphics.setColor(enabled and ink or Ui.C.line)
  love.graphics.polygon("fill", cx + 6 * dir, cy, cx - 5 * dir, cy - 7, cx - 5 * dir, cy + 7)
end

function M.draw()
  if not game then return end
  paginate()
  local fx, fy, fw, fh, cols = geometry()
  local k = zoom()
  love.graphics.push()
  love.graphics.scale(k)
  Fonts.use(Screen.scale * k)
  love.graphics.setColor(Ui.C.panel)
  love.graphics.rectangle("fill", fx, fy, fw, fh, 6)

  -- Titolo a punti e nome del gioco
  Dot.drawCentered("RULES", fx + fw / 2, fy + 18, 5, Ui.C.ink, Ui.C.ghost)
  Ui.text(game.title .. (game.info and (" · " .. game.info) or ""), fx, fy + 64,
    Ui.C.mid, Fonts.tiny, "center", fw)

  -- Le colonne, centrate
  local colW = M.TEXT_W
  local gapX = 40
  local totalW = cols * colW + (cols - 1) * gapX
  local x0 = fx + (fw - totalW) / 2
  for c, column in ipairs(pages[page]) do
    local x = x0 + (c - 1) * (colW + gapX)
    local y = fy + TOP
    for s, sec in ipairs(column) do
      if s > 1 then y = y + GAP end
      love.graphics.setColor(Ui.C.accent)
      love.graphics.rectangle("fill", x, y + 4, 4, 11)
      Ui.text(sec[1], x + 12, y, Ui.C.accent, Fonts.bold)
      y = y + HEAD_H
      for i = 2, #sec do
        Ui.text(Theme.words(sec[i]), x + 12, y, Ui.C.ink, Fonts.small)
        y = y + LINE_H
      end
    end
  end

  -- In fondo:  [◀]  1/2  [▶]          [CLOSE]
  rects = {}
  local by = fy + fh - barH() - 6
  local bh = barH() - 10
  local ty = by + bh / 2 - 9
  local n = #pages
  local mid = fx + fw / 2
  if n > 1 then
    local x = mid - 148
    arrow("prev", x - 20, by, 64, bh, -1, page > 1)
    Ui.text(string.format("%d / %d", page, n), x + 44, ty, Ui.C.ink, Fonts.small, "center", 72)
    arrow("next", x + 116, by, 64, bh, 1, page < n)
    local ink = button("close", x + 196, by, 120, bh, nil, true)
    Ui.text("CLOSE", x + 196, ty, ink, Fonts.small, "center", 120)
  else
    local ink = button("close", mid - 70, by, 140, bh, nil, true)
    Ui.text("CLOSE", mid - 70, ty, ink, Fonts.small, "center", 140)
  end
  love.graphics.pop()
  Fonts.use(Screen.scale)
end

-- ---------------------------------------------------------
-- Input (arriva qui al posto dello stato sotto)
-- ---------------------------------------------------------
function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "left" or key == "a" or key == "up" or key == "w" or key == "pageup" then
    turn(-1)
  elseif key == "right" or key == "d" or key == "down" or key == "s" or key == "pagedown" or key == "tab" then
    turn(1)
  elseif key == "return" or key == "kpenter" or key == "space" then
    if page < #pages then turn(1) else M.close() end
  elseif key == "escape" or key == "backspace" or key == "r" or key == "p" then
    M.close()
  end
end

local function hit(x, y)
  local k = zoom()
  x, y = x / k, y / k
  for _, r in ipairs(rects) do
    if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then return r.id end
  end
end

function M.mousepressed(x, y, button)
  local id = hit(x, y)
  if id == "prev" then turn(-1)
  elseif id == "next" then turn(1)
  elseif id == "close" then M.close()
  elseif button == 2 then M.close()
  elseif button == 1 then press = { x = x, y = y } end
end

function M.wheelmoved(dx, dy)
  if dy > 0 then turn(-1) elseif dy < 0 then turn(1) end
end

-- Swipe: quando il dito si alza, conta quanto si è spostato
function M.update(dt)
  if not press then return end
  if Screen.down() then return end
  local x = Screen.mouse()
  local dx = x - press.x
  press = nil
  if dx <= -SWIPE then turn(1) elseif dx >= SWIPE then turn(-1) end
end

return M
