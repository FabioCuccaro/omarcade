-- =========================================================
-- Stato: MENU di Mill (il Mulino)
-- Scopo: scegliere la modalità e la difficoltà del computer.
--   ↑/↓ + Invio  -> modalità (oppure 1-4), anche col mouse/dito
--   ←/→          -> difficoltà (o un tocco sulle pillole)
-- Sotto: le statistiche contro il livello scelto.
-- =========================================================

local Registry         = require("games.mill.registry")
local PlatformRegistry = require("core.registry")   -- per tornare al launcher
local StateManager     = require("core.state_manager")
local Rules            = require("core.rules")
local PhoneMenu        = require("core.phonemenu")
local L                = require("core.layout")
local Fonts            = require("core.fonts")
local Screen           = require("core.screen")
local Platform         = require("core.platform")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Arrange = require("core.arrange")
local Dot              = require("core.dotfont")
local S                = require("games.mill.settings")
local Scores           = require("games.mill.scores")
local Discs            = require("games.reversi.discs")

local M = {}

-- Anche in verticale: il blocco centrale si sposta e si ingrandisce
-- nel display stretto (core/arrange.lua, pushFrame)
M.portrait = true
local FRAME_W = 480

local W, H = L.FIELD_W, L.FIELD_H

local ITEMS = {
  { id = "cpu",  tag = "CPU",  text = "You (dark, first) vs the computer" },
  { id = "2p",   tag = "2P",   text = "Two players, taking turns" },
  { id = "demo", tag = "DEMO", text = "The computer plays by itself" },
  { id = "rules", tag = "RULES",  text = "How to play · keys · scoring" },
  { id = "back", tag = "BACK", text = "Back to the game collection" },
}

local selected = 1
local level = S.DEFAULT_LEVEL
local cursorY = 0
local lastMouse = { x = -1, y = -1 }
local chipBoxes = {}

local LIST_X = W / 2 - 220
local LIST_W = 440
local LIST_Y = 124
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più
local CHIP_Y = 270

function M.enter(previousState, params)
  print("Entered state: mill menu")
  cursorY = LIST_Y + (selected - 1) * ROW_H
  lastMouse.x, lastMouse.y = Screen.mouse()
end

local function choose(index)
  local item = ITEMS[index]
  if item.id == "rules" then
    Rules.open()
    return
  end
  if item.id == "back" then
    Sfx.play("select", 0.5)
    StateManager.switch(PlatformRegistry.launcher)
  else
    Sfx.play("select")
    StateManager.switch(Registry.play, { mode = item.id, level = level })
  end
end

local function setLevel(l)
  l = math.max(1, math.min(#S.LEVELS, l))
  if l ~= level then level = l; Sfx.play("move") end
end

-- Quale riga c'è sotto il mouse? (coordinate della tela)
local function rowAt(x, y)
  x, y = Arrange.toFrame(FRAME_W, x, y)
  if x < LIST_X - 4 or x > LIST_X + LIST_W then return nil end
  local i = math.floor((y - LIST_Y + 6) / ROW_H) + 1
  return ITEMS[i] and i or nil
end

function M.update(dt)
  local target = LIST_Y + (selected - 1) * ROW_H
  cursorY = cursorY + (target - cursorY) * (1 - math.exp(-dt * 18))

  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = rowAt(mx, my)
    if i and i ~= selected then selected = i; Sfx.play("move") end
  end
end

-- Ai lati del titolo un mulino per parte: tre pedine che arrivano
-- una dopo l'altra, poi la linea si accende in arancio
local function drawDecor(titleW)
  local t = Ui.time % 3
  for _, side in ipairs({ 1, -1 }) do
    local x0 = side > 0 and (W / 2 - titleW / 2 - 110) or (W / 2 + titleW / 2 + 30)
    local t0 = side > 0 and 0 or 1.2
    local n = math.max(0, math.min(3, math.floor((t - t0) / 0.3) + 1))
    if t < t0 then n = 0 end
    love.graphics.setColor(n == 3 and Ui.C.accent or Ui.C.square)
    love.graphics.setLineWidth(3)
    love.graphics.line(x0, 48, x0 + 80, 48)
    love.graphics.setLineWidth(1)
    for k = 1, 3 do
      local x = x0 + (k - 1) * 40
      if k <= n then Discs.draw(side, x, 48, 11, 1)
      else love.graphics.setColor(Ui.C.square); love.graphics.circle("fill", x, 48, 4, 12) end
    end
  end
end

function M.draw()
  Ui.header("MILL", { { "MENU", true } }, "SELECT MODE", false)
  Ui.panel()

  Arrange.pushFrame(FRAME_W)

  local titleW = Dot.width("MILL", 7)
  Dot.drawCentered("MILL", W / 2, 24, 7, Ui.C.ink, Ui.C.ghost)
  drawDecor(titleW)
  Ui.text("PLACE 9 MEN, THEN MOVE · 3 IN A ROW TAKES A MAN · LEAVE THEM WITH 2 OR STUCK",
    -- (in verticale va a capo dentro il blocco centrale)
    Screen.portrait and (W / 2 - FRAME_W / 2) or 0, Screen.portrait and 84 or 90,
    Ui.C.mid, Fonts.tiny, "center", Screen.portrait and FRAME_W or W)

  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", LIST_X - 4, cursorY - 4, LIST_W, ROW_H - 6, 3)
  for i, item in ipairs(ITEMS) do
    local y = LIST_Y + (i - 1) * ROW_H
    local active = (i == selected)
    local main = active and Ui.C.white or Ui.C.ink
    local soft = active and Ui.C.white or Ui.C.mid
    Ui.text(string.format("%02d", i), LIST_X + 8, y, soft, Fonts.small)
    Ui.text(item.tag, LIST_X + 52, y, main, Fonts.small)
    Ui.text(item.text, LIST_X + 120, y, soft, Fonts.small)
  end

  -- Difficoltà: tre pillole (si toccano anche col mouse)
  local widths, total = {}, 0
  for i, lv in ipairs(S.LEVELS) do
    widths[i] = Fonts.width(Fonts.tiny, lv.name) + 16
    total = total + widths[i] + 8
  end
  local x = W / 2 - total / 2
  Ui.text("CPU", x - 44, CHIP_Y + 2, Ui.C.mid, Fonts.tiny)
  chipBoxes = {}
  for i, lv in ipairs(S.LEVELS) do
    Ui.chip(lv.name, x, CHIP_Y, i == level)
    chipBoxes[i] = { x = x, w = widths[i] }
    x = x + widths[i] + 8
  end
  if not Platform.touch then Ui.text("← →", x + 6, CHIP_Y + 2, Ui.C.mid, Fonts.tiny) end

  -- Statistiche contro il livello scelto
  local st = Scores.stats[S.LEVELS[level].id]
  local played = st.wins + st.losses + st.draws
  Ui.text(string.format("WON %02d   LOST %02d   DRAWN %02d   BEST WIN %s",
      st.wins, st.losses, st.draws, st.best > 0 and string.format("+%d MEN", st.best) or "--"),
    0, 302, Ui.C.ink, Fonts.small, "center", W)
  Ui.text(played > 0 and ("YOUR RECORD VS " .. S.LEVELS[level].name) or ("NO GAMES VS " .. S.LEVELS[level].name .. " YET"),
    0, 324, Ui.C.mid, Fonts.tiny, "center", W)

  Arrange.pop()

  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { (level - 1) / (#S.LEVELS - 1), "mid", "LVL", S.LEVELS[level].name:sub(1, 3) },
      { played > 0 and st.wins / played or 0, "white", "WIN%",
        played > 0 and string.format("%03d", math.floor(st.wins * 100 / played)) or "---" },
      Ui.volumeKnob() },
    { { "↑/↓", "SELECT" }, { "←/→", "LEVEL" }, { "ENTER", "OK" }, { "ESC", "BACK" } },
    { { "TAP", "MODE" }, { "TAP PILL", "LEVEL" } })
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  if key == "up" or key == "w" then
    selected = (selected - 2) % #ITEMS + 1
    Sfx.play("move")
  elseif key == "down" or key == "s" then
    selected = selected % #ITEMS + 1
    Sfx.play("move")
  elseif key == "left" or key == "a" then
    setLevel(level - 1)
  elseif key == "right" or key == "d" then
    setLevel(level + 1)
  elseif key == "return" or key == "kpenter" or key == "space" then
    choose(selected)
  elseif tonumber(key) and ITEMS[tonumber(key)] then
    selected = tonumber(key)
    choose(selected)
  elseif key == "escape" then
    choose(#ITEMS)
  end
end

function M.mousepressed(x, y, button, istouch)
  if button ~= 1 then return end
  local lx, ly = Arrange.toFrame(FRAME_W, x, y)
  if ly >= CHIP_Y - 6 and ly <= CHIP_Y + 24 then
    for i, b in ipairs(chipBoxes) do
      if lx >= b.x - 3 and lx <= b.x + b.w + 3 then setLevel(i) return end
    end
  end
  local i = rowAt(x, y)
  if i then
    -- col dito: il primo tocco sceglie la riga, il secondo conferma
    if Ui.firstTap(istouch, i, selected) then selected = i return end
    selected = i
    choose(i)
  end
end

-- Sul telefono: pulsanti grandi (core/phonemenu.lua)
PhoneMenu.attach(M, {
  title = "MILL",
  tagline = "PLACE 9 MEN, THEN MOVE · 3 IN A ROW TAKES A MAN · LEAVE THEM WITH 2 OR STUCK",
  items = ITEMS, choose = choose,
  modes = PhoneMenu.names(S.LEVELS), mode = function() return level end, setMode = setLevel,
  cells = function()
    local st = Scores.stats[S.LEVELS[level].id]
    return { { "WON", st.wins }, { "LOST", st.losses }, { "DRAWN", st.draws }, { "BEST WIN", st.best > 0 and "+" .. st.best .. " MEN" or "--" } }
  end,
  artW = 236, artH = 40,
  art = function()
    love.graphics.translate(-W / 2, -48)
    drawDecor(-16)
  end,
})

return M
