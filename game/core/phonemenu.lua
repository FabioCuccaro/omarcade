-- =========================================================
-- core/phonemenu.lua – il MENU dei giochi sul TELEFONO
-- Sul PC i menu sono una lista di righe basse, comode con mouse e
-- frecce. Col dito servono pulsanti grandi, quindi sul telefono lo
-- stesso menu (stesse voci, stesse azioni) si disegna così:
--
--   orizzontale                          verticale
--   +-----------+--------------------+   +-----------------+
--   |  disegno  |                    |   |     disegno     |
--   |  TITOLO   |        PLAY        |   |     TITOLO      |
--   |  a cosa   |                    |   |     record      |
--   |  si gioca | (EASY)(MED)(HARD)  |   |      PLAY       |
--   |  record   | DEMO  RULES  BACK  |   | (EASY)(MED)...  |
--   +-----------+--------------------+   | DEMO RULES BACK |
--                                        +-----------------+
-- Un tocco solo basta. Su PC attach() non fa nulla.
--
-- Uso, in fondo a games/<id>/states/menu.lua (core/cardmenu.lua e
-- core/levelmenu.lua lo fanno già per i giochi che li usano):
--   PhoneMenu.attach(M, {
--     title = "SNAKE", tagline = "EAT · GROW",   -- o una funzione
--     items = ITEMS,          -- { id, tag, text } + facoltativi phoneTag
--                             -- e phoneText (testo diverso sul telefono)
--     choose = choose,        -- function(i): la voce i della lista
--     modes = { "EASY", "HARD" }, mode = function() return level end,
--     setMode = setLevel,     -- facoltativi, tutti e tre insieme
--     stepper = { name = f() -> testo, can = f(d) -> bool, step = f(d) },
--                             -- facoltativo: < LEVEL 07 >, d = -1 | 1
--     cells = function() return { { "BEST", "120" }, ... } end, -- max 4
--     art = function() ... end, artW = 180, artH = 64,
--                             -- disegno centrato in (0, 0)
--     saved = function() ... end, -- facoltativa: c'è una partita da
--                             -- riprendere? (voce con id "continue")
--   })
-- =========================================================

local StateManager = require("core.state_manager")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Fonts        = require("core.fonts")
local Theme        = require("core.theme")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")

local g = love.graphics
local M = {}

M.GAP = 14
local GAP = M.GAP
local PAD = 24
local SLOP = 5                  -- il dito può sbagliare di poco
local GUARD = 0.3               -- secondi: ignora il doppio tocco del launcher

-- Le voci che stanno nella riga in basso; tutte le altre sono grandi
local SMALL = { demo = true, rules = true, back = true }
local TAGS = { cpu = "1 PLAYER", ["2p"] = "2 PLAYERS" }

-- ---------------------------------------------------------
-- Testo a una misura qualsiasi (px della tela), nitido.
-- opt: bold, align, w (larghezza per align), max (se è più lungo di
-- così si rimpicciolisce), wrap (va a capo dentro w)
-- ---------------------------------------------------------
local function baseSize(bold)
  if bold then return Theme.classic and 19 or 18 end
  return Theme.classic and 16 or 15
end

function M.textWidth(s, px, bold)
  return Fonts.width(bold and Fonts.bold or Fonts.small, s) * px / baseSize(bold)
end

function M.text(s, x, y, px, color, opt)
  opt = opt or {}
  if opt.max and not opt.wrap then
    local w = M.textWidth(s, px, opt.bold)
    if w > opt.max then
      local small = px * opt.max / w
      y = y + (px - small) * 0.6        -- resta a metà altezza
      px = small
    end
  end
  local k = px / baseSize(opt.bold)
  g.push()
  g.translate(x, y)
  g.scale(k)
  Fonts.use(Screen.scale * k)
  local font, q = opt.bold and Fonts.bold or Fonts.small, Fonts.scale
  g.setFont(font)
  g.setColor(color)
  local lines = 1
  if opt.align then
    -- senza wrap un filo di larghezza in più: mai a capo per un pixel
    local w = opt.w / k * q
    local extra = opt.wrap and 0 or 20 * q
    if opt.wrap then lines = #select(2, font:getWrap(s, w)) end
    g.printf(s, -extra / q, 0, w + 2 * extra, opt.align, 0, 1 / q, 1 / q)
  else
    g.print(s, 0, 0, 0, 1 / q, 1 / q)
  end
  g.pop()
  Fonts.use(Screen.scale)
  return lines
end

-- ---------------------------------------------------------
-- Le zone da toccare dell'ultimo disegno
-- ---------------------------------------------------------
local rects = {}

function M.zone(x, y, w, h, action)
  rects[#rects + 1] = { x = x, y = y, w = w, h = h, action = action }
end

function M.clearZones()
  rects = {}
  -- niente fondo: via anche le zone della schermata di prima
  Ui.volumeRect, Ui.backRect = nil, nil
end

-- Il tocco va al pulsante sotto il dito; negli spazi tra due pulsanti
-- vale il più vicino, entro SLOP.
function M.tap(x, y)
  local best, dist
  for _, r in ipairs(rects) do
    local dx = math.max(r.x - x, 0, x - r.x - r.w)
    local dy = math.max(r.y - y, 0, y - r.y - r.h)
    local d = math.max(dx, dy)
    if d <= SLOP and (not dist or d < dist) then best, dist = r, d end
  end
  if best then best.action() end
  return best ~= nil
end

-- ---------------------------------------------------------
-- I pezzi: riquadro, icone, pulsanti, pillole, selettore
-- ---------------------------------------------------------
local function frame(x, y, w, h, r)
  g.setColor(Ui.C.white)
  g.rectangle("fill", x, y, w, h, r)
  g.setColor(Ui.C.line)
  g.setLineWidth(2)
  g.rectangle("line", x + 1, y + 1, w - 2, h - 2, r)
  g.setLineWidth(1)
end

function M.icon(kind, cx, cy, s, color)
  g.setColor(color)
  g.setLineWidth(s * 0.16)
  if kind == "demo" then
    g.rectangle("line", cx - s * 0.65, cy - s * 0.5, s * 1.3, s * 0.85, s * 0.12)
    g.line(cx - s * 0.35, cy + s * 0.6, cx + s * 0.35, cy + s * 0.6)
    g.polygon("fill", cx - s * 0.15, cy - s * 0.3, cx - s * 0.15, cy + s * 0.16, cx + s * 0.25, cy - s * 0.07)
  elseif kind == "rules" then
    g.circle("line", cx, cy, s * 0.62, 48)
    M.text("?", cx - s, cy - s * 0.52, s * 0.85, color, { bold = true, align = "center", w = 2 * s })
  elseif kind == "back" then
    g.line(cx + s * 0.3, cy - s * 0.55, cx - s * 0.3, cy, cx + s * 0.3, cy + s * 0.55)
  elseif kind == "two" then
    g.circle("fill", cx - s * 0.35, cy, s * 0.32, 40)
    g.circle("line", cx + s * 0.4, cy, s * 0.27, 40)
  else
    g.polygon("fill", cx - s * 0.4, cy - s * 0.55, cx - s * 0.4, cy + s * 0.55, cx + s * 0.6, cy)
  end
  g.setLineWidth(1)
end

-- Pulsante grande: icona, nome e una riga di spiegazione. on = pieno
function M.big(kind, name, sub, x, y, w, h, on, action)
  if on then
    g.setColor(Ui.C.accent)
    g.rectangle("fill", x, y, w, h, 12)
  else
    frame(x, y, w, h, 12)
  end
  local ink = on and Ui.C.white or Ui.C.ink
  local px = math.max(24, math.min(46, h * 0.31))
  local spx = h > 130 and 18 or 16
  local left = math.min(h * 0.8, 150)
  M.icon(kind, x + left * 0.52, y + h / 2, math.min(h * 0.34, 62), ink)
  -- pulsante basso (menu con tante voci): resta solo il nome
  if sub and h < px * 1.25 + spx * 1.3 then sub = nil end
  local ty = y + (h - (sub and px * 1.25 + spx * 1.3 or px * 1.25)) / 2
  M.text(name, x + left, ty, px, ink, { bold = true, max = w - left - 16 })
  if sub then
    M.text(sub, x + left, ty + px * 1.27, spx, on and Ui.C.white or Ui.C.mid, { max = w - left - 16 })
  end
  M.zone(x, y, w, h, action)
end

-- Pulsante piccolo: icona e nome al centro
function M.small(kind, name, x, y, w, h, action)
  frame(x, y, w, h, 12)
  local px = math.min(24, w * 0.13)
  local tw = M.textWidth(name, px, true)
  local x0 = x + (w - (px + 10 + tw)) / 2
  M.icon(kind, x0 + px * 0.45, y + h / 2, px * 0.72, Ui.C.ink)
  M.text(name, x0 + px + 10, y + h / 2 - px * 0.62, px, Ui.C.ink, { bold = true })
  M.zone(x, y, w, h, action)
end

-- Pillole in fila: una scelta, le altre vuote
function M.pills(names, current, x, y, w, h, pick)
  local gap = 10
  local bw = (w - gap * (#names - 1)) / #names
  for i, name in ipairs(names) do
    local bx, on = x + (i - 1) * (bw + gap), i == current
    if on then
      g.setColor(Ui.C.ink)
      g.rectangle("fill", bx, y, bw, h, h / 2)
    else
      frame(bx, y, bw, h, h / 2 - 1)
    end
    M.text(name, bx, y + h / 2 - 14, 22, on and Ui.C.panel or Ui.C.mid,
      { bold = true, align = "center", w = bw, max = bw - 28 })
    M.zone(bx, y, bw, h, function() pick(i) end)
  end
end

-- Selettore:  [<]  07 STORAGE  [>]
function M.stepper(s, x, y, w, h)
  local bw = 96
  for _, d in ipairs({ -1, 1 }) do
    local bx = d < 0 and x or x + w - bw
    frame(bx, y, bw, h, 12)
    local cx, cy, a = bx + bw / 2, y + h / 2, h * 0.17
    g.setColor(s.can(d) and Ui.C.ink or Ui.C.line)
    g.polygon("fill", cx + d * a, cy, cx - d * a * 0.8, cy - a * 1.1, cx - d * a * 0.8, cy + a * 1.1)
    M.zone(bx, y, bw, h, function() s.step(d) end)
  end
  local mid = w - 2 * bw
  M.text(s.name(), x + bw, y + h / 2 - 16, 26, Ui.C.ink,
    { bold = true, align = "center", w = mid, max = mid - 24 })
end

-- Titolo a punti, grande quanto permette la larghezza. Restituisce l'altezza
function M.title(text, cx, y, maxW, maxPitch)
  local pitch = math.min(maxPitch or 7, math.floor(maxW / (#text * 6 - 1) * 2) / 2)
  Dot.drawCentered(text, cx, y, pitch, Ui.C.ink, Ui.C.ghost)
  return Dot.height(pitch)
end

-- I record: nome piccolo sopra, valore grande sotto
local CELL_H = 60
local function drawCells(cells, x, y, w, cols)
  local cw = w / cols
  for i, c in ipairs(cells) do
    local cx = x + (i - 1) % cols * cw
    -- una casella sola nell'ultima riga sta al centro
    if i == #cells and i % cols == 1 and cols > 1 then cx = x + (w - cw) / 2 end
    local cy = y + math.floor((i - 1) / cols) * CELL_H
    M.text(c[1], cx, cy, 15, Ui.C.mid, { align = "center", w = cw, max = cw - 8 })
    M.text(tostring(c[2]), cx, cy + 18, 26, Ui.C.ink, { bold = true, align = "center", w = cw, max = cw - 8 })
  end
end

-- Il disegno del gioco, centrato in (cx, cy) dentro maxW x maxH
local function drawArt(spec, cx, cy, maxW, maxH)
  if not spec.art then return end
  local k = math.min(maxW / (spec.artW or 180), maxH / (spec.artH or 64), 2.2)
  g.push()
  g.translate(cx, cy)
  g.scale(k)
  Fonts.use(Screen.scale * k)
  spec.art()
  g.pop()
  g.setLineWidth(1)
  Fonts.use(Screen.scale)
end

-- I nomi di una lista di livelli: { { name = "EASY" }, ... }
function M.names(list)
  local out = {}
  for i, l in ipairs(list) do out[i] = l.name end
  return out
end

-- ---------------------------------------------------------
-- Aggiunge il disegno da telefono al menu "state".
-- ---------------------------------------------------------
function M.attach(state, spec)
  if not Platform.mobile then return end
  state.table = true          -- in orizzontale: tutto lo schermo

  local openedAt = 0
  local function tagline()
    return type(spec.tagline) == "function" and spec.tagline() or spec.tagline
  end
  local enter = state.enter
  function state.enter(...)
    if enter then enter(...) end
    openedAt = love.timer.getTime()
  end

  -- La lista del PC non si vede: niente cursore da animare
  function state.update() end

  -- Voci grandi e voci piccole, con il loro posto nella lista
  local function split()
    local bigs, smalls = {}, {}
    for i, item in ipairs(spec.items) do
      if SMALL[item.id] then
        smalls[#smalls + 1] = i
      elseif item.id == "continue" then
        -- la partita lasciata a metà è la prima cosa da proporre;
        -- se non c'è, la voce non serve
        if spec.saved() then table.insert(bigs, 1, i) end
      elseif item.id ~= "level" then
        bigs[#bigs + 1] = i
      end
    end
    return bigs, smalls
  end

  local function drawBig(i, first, x, y, w, h)
    local item = spec.items[i]
    M.big((item.id == "2p" or item.id == "two") and "two" or "play",
      item.phoneTag or TAGS[item.id] or item.tag, item.phoneText or item.text,
      x, y, w, h, first, function() spec.choose(i) end)
  end

  local function drawSmalls(smalls, x, y, w, h)
    local bw = (w - GAP * (#smalls - 1)) / #smalls
    for k, i in ipairs(smalls) do
      local item = spec.items[i]
      M.small(item.id, item.tag, x + (k - 1) * (bw + GAP), y, bw, h, function() spec.choose(i) end)
    end
  end

  local function drawOption(x, y, w, h)
    if spec.modes then
      M.pills(spec.modes, spec.mode(), x, y, w, h, spec.setMode)
    else
      M.stepper(spec.stepper, x, y, w, h)
    end
  end

  -- Orizzontale: a sinistra il gioco, a destra i pulsanti
  local function drawWide(x, y, w, h)
    local lw = w * 0.42
    drawArt(spec, x + lw / 2, y + 66, lw - 20, 116)
    local ty = y + 142
    ty = ty + M.title(spec.title, x + lw / 2, ty, lw - 10) + 16
    M.text(tagline(), x, ty, 17, Ui.C.mid, { align = "center", w = lw, wrap = true })
    local cells = spec.cells()
    local cols = #cells == 3 and 3 or 2
    local rows = math.ceil(#cells / cols)
    drawCells(cells, x + 10, y + h - rows * CELL_H + 6, lw - 20, cols)

    local bigs, smalls = split()
    local rx, rw = x + lw + PAD, w - lw - PAD
    local bottom = y + h - 96
    drawSmalls(smalls, rx, bottom, rw, 96)
    if spec.modes or spec.stepper then
      bottom = bottom - GAP - 74
      drawOption(rx, bottom, rw, 74)
    end
    local bh = (bottom - y - GAP * #bigs) / #bigs
    for k, i in ipairs(bigs) do drawBig(i, k == 1, rx, y + (k - 1) * (bh + GAP), rw, bh) end
  end

  -- Verticale: i pulsanti in basso, vicino al pollice
  local function drawTall(x, y, w, h)
    local bigs, smalls = split()
    local bottom = y + h - 88
    drawSmalls(smalls, x, bottom, w, 88)
    if spec.modes or spec.stepper then
      bottom = bottom - GAP - 68
      drawOption(x, bottom, w, 68)
    end
    local bh = #bigs == 1 and 150 or (#bigs == 2 and 112 or 92)
    for k = #bigs, 1, -1 do
      bottom = bottom - GAP - bh
      drawBig(bigs[k], k == 1, x, bottom, w, bh)
    end
    -- sopra, quattro pezzi con lo stesso spazio in mezzo
    local cells = spec.cells()
    local cols = #cells == 3 and 3 or 2
    local rows = math.ceil(#cells / cols)
    local artH, titleH, tagH, cellH = 130, 49, 44, rows * CELL_H - 8
    local free = math.max(8, math.min(56, (bottom - y - artH - titleH - tagH - cellH) / 5))
    local ty = y + (bottom - y - artH - titleH - tagH - cellH - 3 * free) / 2
    drawArt(spec, x + w / 2, ty + artH / 2, w - 40, artH)
    ty = ty + artH + free
    M.title(spec.title, x + w / 2, ty, w - 10)
    ty = ty + titleH + free * 0.6
    M.text(tagline(), x, ty, 17, Ui.C.mid, { align = "center", w = w, wrap = true })
    drawCells(cells, x, ty + tagH + free, w, cols)
  end

  function state.draw()
    M.clearZones()
    Ui.header(spec.title, { { "MENU", true } }, nil, false)
    Ui.panel()
    local fx, fy, fw, fh = Screen.field()
    if Screen.portrait then
      drawTall(fx + 18, fy + 18, fw - 36, fh - 36)
    else
      drawWide(fx + PAD, fy + PAD, fw - 2 * PAD, fh - 2 * PAD)
    end
  end

  function state.mousepressed(x, y, button)
    if button ~= 1 or love.timer.getTime() - openedAt < GUARD then return end
    M.tap(x, y)
  end
end

return M
