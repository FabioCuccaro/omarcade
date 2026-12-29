-- =========================================================
-- Stato: MENU di Chess Puzzles
-- In alto i tre gruppi (MATE IN 1 / 2 / 3), sotto i problemi del
-- gruppo come piastrelle numerate: si accendono quando li risolvi.
--   ←/→/↑/↓      sceglie il problema       TAB o 1-3  cambia gruppo
--   ENTER        apre il problema          D          demo
--   R            le regole (core/rules.lua)
--   ESC          torna al launcher
-- Col dito: tocca un gruppo; sulle piastrelle il primo tocco sceglie,
-- il secondo apre. PLAY / DEMO in basso.
-- =========================================================

local Registry         = require("games.chesspuzzles.registry")
local PlatformRegistry = require("core.registry")
local StateManager     = require("core.state_manager")
local L                = require("core.layout")
local Fonts            = require("core.fonts")
local Screen           = require("core.screen")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Arrange          = require("core.arrange")
local Dot              = require("core.dotfont")
local S                = require("games.chesspuzzles.settings")
local Scores           = require("games.chesspuzzles.scores")
local Puzzles          = require("games.chesspuzzles.puzzles")
local Pieces           = require("core.chesspieces")
local Rules            = require("core.rules")
local PhoneMenu        = require("core.phonemenu")
local Platform         = require("core.platform")

local M = {}

M.portrait = true
local FRAME_W = 480
local W = L.FIELD_W

-- I problemi di ogni gruppo, nell'ordine del file
-- (e, per contare i risolti, la lista dei soli problemi)
local groups, plain = {}, {}
for g, grp in ipairs(S.GROUPS) do
  groups[g], plain[g] = {}, {}
  for i, p in ipairs(Puzzles) do
    if p.n == grp.n then
      groups[g][#groups[g] + 1] = { puzzle = p, index = i }
      plain[g][#plain[g] + 1] = p
    end
  end
end
M.groups = groups

local group, sel = 1, 1
local lastMouse = { x = -1, y = -1 }
local tabBoxes, buttonBoxes = {}, {}

local COLS = 8
local TILE_W, TILE_H, GAP = 46, 36, 6
local GRID_X = W / 2 - (COLS * (TILE_W + GAP) - GAP) / 2
local GRID_Y = 118
local TAB_Y = 86
local BTN_Y = 286

-- Il problema con questo indice in Puzzles: in che gruppo e posto sta?
function M.focus(index)
  for g, list in ipairs(groups) do
    for k, e in ipairs(list) do
      if e.index == index then group, sel = g, k end
    end
  end
end

local function tileAt(x, y)
  for k = 1, #groups[group] do
    local c, r = (k - 1) % COLS, math.floor((k - 1) / COLS)
    local tx, ty = GRID_X + c * (TILE_W + GAP), GRID_Y + r * (TILE_H + GAP)
    if x >= tx and x <= tx + TILE_W and y >= ty and y <= ty + TILE_H then return k end
  end
  return nil
end

function M.enter(previousState, params)
  print("Entered state: chesspuzzles menu")
  if params and params.focus then M.focus(params.focus) end
  lastMouse.x, lastMouse.y = Screen.mouse()
end

local function play()
  Sfx.play("select")
  StateManager.switch(Registry.play, { mode = "play", index = groups[group][sel].index })
end

local function demo()
  Sfx.play("select")
  StateManager.switch(Registry.play, { mode = "demo" })
end

local function back()
  Sfx.play("select", 0.5)
  StateManager.switch(PlatformRegistry.launcher)
end

local function setGroup(g)
  g = (g - 1) % #groups + 1
  if g ~= group then
    group = g
    sel = math.min(sel, #groups[group])
    Sfx.play("move")
  end
end

-- Il primo problema non ancora risolto del gruppo (per partire da lì)
local function firstOpen(g)
  for k, e in ipairs(groups[g]) do
    if Scores.get(e.puzzle.id) < Scores.HELPED then return k end
  end
  return 1
end

function M.update(dt)
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local k = tileAt(Arrange.toFrame(FRAME_W, mx, my))
    if k and k ~= sel then sel = k; Sfx.play("move") end
  end
end

-- Una piastrella: numero, e lo stato (pieno = risolto pulito,
-- bordo spesso = risolto con aiuto, tratteggio = soluzione vista)
local function drawTile(k, e, x, y, active)
  local st = Scores.get(e.puzzle.id)
  if st == Scores.CLEAN then
    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", x, y, TILE_W, TILE_H, 4)
  elseif st == Scores.HELPED then
    love.graphics.setColor(Ui.C.white)
    love.graphics.rectangle("fill", x, y, TILE_W, TILE_H, 4)
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + 1, y + 1, TILE_W - 2, TILE_H - 2, 4)
  else
    love.graphics.setColor(Ui.C.white)
    love.graphics.rectangle("fill", x, y, TILE_W, TILE_H, 4)
    love.graphics.setColor(Ui.C.line)
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, TILE_W - 1, TILE_H - 1, 4)
  end
  love.graphics.setLineWidth(1)
  local ink = st == Scores.CLEAN and Ui.C.white or (st == Scores.SEEN and Ui.C.mid or Ui.C.ink)
  Ui.text(string.format("%02d", k), x, y + TILE_H / 2 - 9, ink, Fonts.small, "center", TILE_W)
  if st == Scores.SEEN then
    -- vista la soluzione: una lineetta sotto il numero
    love.graphics.setColor(Ui.C.mid)
    love.graphics.rectangle("fill", x + TILE_W / 2 - 7, y + TILE_H - 8, 14, 2)
  end
  -- chi muove: un puntino scuro se tocca al Nero
  if e.puzzle.fen:match("^%S+ b") then
    love.graphics.setColor(st == Scores.CLEAN and Ui.C.white or Ui.C.ink)
    love.graphics.circle("fill", x + TILE_W - 7, y + 7, 2.5, 12)
  end
  if active then
    love.graphics.setColor(Ui.C.ink)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x - 3, y - 3, TILE_W + 6, TILE_H + 6, 6)
    love.graphics.setLineWidth(1)
  end
end

local function drawButtons()
  local labels = { { "PLAY", true }, { "DEMO", false }, { "RULES", false } }
  local widths, total = {}, 0
  for i, b in ipairs(labels) do
    widths[i] = Fonts.width(Fonts.tiny, b[1]) + 16
    total = total + widths[i] + 10
  end
  local x = W / 2 - (total - 10) / 2
  buttonBoxes = {}
  for i, b in ipairs(labels) do
    Ui.chip(b[1], x, BTN_Y, b[2], 24)
    buttonBoxes[i] = { x = x, w = widths[i], id = b[1] }
    x = x + widths[i] + 10
  end
end

function M.draw()
  local list = groups[group]
  local e = list[sel]
  local solved = Scores.solved(Puzzles)
  Ui.header("CHESS PUZZLES", { { "MENU", true } },
    string.format("SOLVED %02d / %02d", solved, #Puzzles), false)
  Ui.panel()

  Arrange.pushFrame(FRAME_W)

  local tw = Dot.width("CHESS PUZZLES", 5)
  Dot.drawCentered("CHESS PUZZLES", W / 2, 18, 5, Ui.C.ink, Ui.C.ghost)
  local bob = math.sin(Ui.time * 2) * 2
  Pieces.draw("K", W / 2 - tw / 2 - 34, 34 + bob, 38)
  Pieces.draw("k", W / 2 + tw / 2 + 34, 34 - bob, 38)
  Ui.text("FIND THE CHECKMATE · EVERY MOVE MUST FORCE IT",
    W / 2 - FRAME_W / 2, 58, Ui.C.mid, Fonts.tiny, "center", FRAME_W)

  -- I gruppi: pillole con quanti ne hai risolti
  local widths, total = {}, 0
  local texts = {}
  for g, grp in ipairs(S.GROUPS) do
    local n = Scores.solved(plain[g])
    texts[g] = string.format("%s  %d/%d", grp.name, n, #groups[g])
    widths[g] = Fonts.width(Fonts.tiny, texts[g]) + 16
    total = total + widths[g] + 8
  end
  local x = W / 2 - (total - 8) / 2
  tabBoxes = {}
  for g = 1, #S.GROUPS do
    Ui.chip(texts[g], x, TAB_Y, g == group, 22)
    tabBoxes[g] = { x = x, w = widths[g] }
    x = x + widths[g] + 8
  end

  for k, it in ipairs(list) do
    local c, r = (k - 1) % COLS, math.floor((k - 1) / COLS)
    drawTile(k, it, GRID_X + c * (TILE_W + GAP), GRID_Y + r * (TILE_H + GAP), k == sel)
  end

  -- Il problema scelto
  local p = e.puzzle
  local rows = math.ceil(#list / COLS)
  local iy = GRID_Y + rows * (TILE_H + GAP) + 10
  local side = p.fen:match("^%S+ b") and "BLACK" or "WHITE"
  Ui.text(p.name, 0, iy, Ui.C.ink, Fonts.bold, "center", W)
  local st = Scores.get(p.id)
  local what = ({ [0] = "NEW", "SOLUTION SEEN", "SOLVED WITH HELP", "SOLVED" })[st]
  Ui.text(string.format("%s TO MOVE · MATE IN %d · %s", side, p.n, what),
    0, iy + 24, st == Scores.CLEAN and Ui.C.accent or Ui.C.mid, Fonts.tiny, "center", W)

  drawButtons()
  Arrange.pop()

  Ui.footer(
    { { (group - 1) / (#S.GROUPS - 1), "ink", "MATE", "IN" .. S.GROUPS[group].n },
      { sel / #list, "mid", "NO.", string.format("%02d", sel) },
      { solved / #Puzzles, "white", "DONE", string.format("%02d", solved) },
      Ui.volumeKnob() },
    { { "ARROWS", "SELECT" }, { "TAB", "GROUP" }, { "ENTER", "PLAY" }, { "D", "DEMO" }, { "R", "RULES" }, { "ESC", "BACK" } },
    { { "TAP", "CHOOSE" } })
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  local n = #groups[group]
  if key == "left" then
    sel = (sel - 2) % n + 1; Sfx.play("move")
  elseif key == "right" then
    sel = sel % n + 1; Sfx.play("move")
  elseif key == "up" then
    if sel > COLS then sel = sel - COLS; Sfx.play("move") end
  elseif key == "down" then
    if sel + COLS <= n then sel = sel + COLS; Sfx.play("move") end
  elseif key == "tab" then
    setGroup(group + 1)
    sel = firstOpen(group)
  elseif key == "1" or key == "2" or key == "3" then
    setGroup(tonumber(key))
    sel = firstOpen(group)
  elseif key == "return" or key == "kpenter" or key == "space" then
    play()
  elseif key == "d" then
    demo()
  elseif key == "r" then
    Rules.open()
  elseif key == "escape" then
    back()
  end
end

function M.mousepressed(x, y, button, istouch)
  if button ~= 1 then return end
  local lx, ly = Arrange.toFrame(FRAME_W, x, y)
  if ly >= TAB_Y - 6 and ly <= TAB_Y + 28 then
    for g, b in ipairs(tabBoxes) do
      if lx >= b.x - 3 and lx <= b.x + b.w + 3 then
        setGroup(g)
        sel = firstOpen(group)
        return
      end
    end
  end
  if ly >= BTN_Y - 8 and ly <= BTN_Y + 32 then
    for _, b in ipairs(buttonBoxes) do
      if lx >= b.x - 4 and lx <= b.x + b.w + 4 then
        if b.id == "PLAY" then play()
        elseif b.id == "RULES" then Rules.open()
        else demo() end
        return
      end
    end
  end
  local k = tileAt(lx, ly)
  if k then
    if Ui.firstTap(istouch, k, sel) then sel = k; Sfx.play("move") return end
    sel = k
    play()
  end
end

-- =========================================================
-- Sul telefono: stessi pulsanti grandi degli altri giochi
-- (core/phonemenu.lua), più i gruppi e le piastrelle. Un tocco su una
-- piastrella apre il problema; PLAY apre il primo da risolvere.
-- =========================================================
if Platform.mobile then
  M.table = true
  local openedAt = 0
  local enter = M.enter
  function M.enter(...)
    enter(...)
    openedAt = love.timer.getTime()
  end
  function M.update() end

  local function phoneTile(k, e, x, y, w, h)
    local st = Scores.get(e.puzzle.id)
    local clean = st == Scores.CLEAN
    love.graphics.setColor(clean and Ui.C.accent or Ui.C.white)
    love.graphics.rectangle("fill", x, y, w, h, 10)
    if not clean then
      love.graphics.setColor(st == Scores.HELPED and Ui.C.accent or Ui.C.line)
      love.graphics.setLineWidth(2)
      love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 10)
      love.graphics.setLineWidth(1)
    end
    PhoneMenu.text(tostring(k), x, y + h / 2 - 17, 28,
      clean and Ui.C.white or st == Scores.SEEN and Ui.C.mid or Ui.C.ink, { bold = true, align = "center", w = w })
    if e.puzzle.fen:match("^%S+ b") then      -- puntino: muove il Nero
      love.graphics.setColor(clean and Ui.C.white or Ui.C.ink)
      love.graphics.circle("fill", x + w - 12, y + 12, 4, 24)
    end
    PhoneMenu.zone(x, y, w, h, function() sel = k; play() end)
  end

  local function grid(x, y, w, h, cols, rows)
    local gap = 10
    local tw, th = (w - gap * (cols - 1)) / cols, (h - gap * (rows - 1)) / rows
    for k, e in ipairs(groups[group]) do
      phoneTile(k, e, x + (k - 1) % cols * (tw + gap), y + math.floor((k - 1) / cols) * (th + gap), tw, th)
    end
  end

  local function tabs(x, y, w, h)
    local names = {}
    for i, grp in ipairs(S.GROUPS) do names[i] = grp.name end
    PhoneMenu.pills(names, group, x, y, w, h, function(i) setGroup(i); sel = firstOpen(group) end)
  end

  local function smalls(x, y, w, h)
    local list = { { "demo", "DEMO", demo }, { "rules", "RULES", function() Rules.open() end }, { "back", "BACK", back } }
    local bw = (w - 2 * PhoneMenu.GAP) / 3
    for i, b in ipairs(list) do
      PhoneMenu.small(b[1], b[2], x + (i - 1) * (bw + PhoneMenu.GAP), y, bw, h, b[3])
    end
  end

  local function playButton(x, y, w, h)
    local k = firstOpen(group)
    PhoneMenu.big("play", "PLAY", string.format("NO. %d · %s", k, groups[group][k].puzzle.name), x, y, w, h, true,
      function() sel = k; play() end)
  end

  local function solvedText()
    return string.format("SOLVED %d OF %d", Scores.solved(Puzzles), #Puzzles)
  end

  function M.draw()
    PhoneMenu.clearZones()
    Ui.header("CHESS PUZZLES", { { "MENU", true } }, nil, false)
    Ui.panel()
    local fx, fy, fw, fh = Screen.field()
    if Screen.portrait then
      local x, y, w, h = fx + 18, fy + 18, fw - 36, fh - 36
      PhoneMenu.title("CHESS PUZZLES", x + w / 2, y + 24, w - 10)
      PhoneMenu.text("FIND THE CHECKMATE", x, y + 80, 18, Ui.C.mid, { align = "center", w = w })
      PhoneMenu.text(solvedText(), x, y + 106, 22, Ui.C.ink, { bold = true, align = "center", w = w })
      local bottom = y + h - 88
      smalls(x, bottom, w, 88)
      playButton(x, bottom - 118, w, 104)
      tabs(x, y + 150, w, 64)
      grid(x, y + 228, w, bottom - 132 - y - 228, 4, 4)
    else
      local x, y, w, h = fx + 24, fy + 24, fw - 48, fh - 48
      local lw = w * 0.38
      local bob = math.sin(Ui.time * 2) * 2
      Pieces.draw("K", x + lw / 2 - 54, y + 56 + bob, 92)
      Pieces.draw("k", x + lw / 2 + 54, y + 56 - bob, 92)
      PhoneMenu.title("CHESS PUZZLES", x + lw / 2, y + 130, lw - 10)
      PhoneMenu.text("FIND THE CHECKMATE", x, y + 184, 18, Ui.C.mid, { align = "center", w = lw })
      PhoneMenu.text(solvedText(), x, y + 216, 24, Ui.C.ink, { bold = true, align = "center", w = lw })
      playButton(x, y + 270, lw, h - 270)
      local rx, rw = x + lw + 24, w - lw - 24
      tabs(rx, y, rw, 64)
      smalls(rx, y + h - 84, rw, 84)
      grid(rx, y + 78, rw, h - 78 - 98, 6, 3)
    end
  end

  function M.mousepressed(x, y, button)
    if button ~= 1 or love.timer.getTime() - openedAt < 0.3 then return end
    PhoneMenu.tap(x, y)
  end
end

return M
