-- =========================================================
-- Stato: MENU del Tris
-- Scopo: scegliere la modalità e la difficoltà del computer.
--   ↑/↓ + Invio  -> modalità (oppure 1-4)
--   ←/→          -> difficoltà (la manopola "LIV")
-- È lo stesso schema del menu di Pong: chi conosce uno conosce l'altro.
-- =========================================================

local Registry         = require("games.tris.registry")
local PlatformRegistry = require("core.registry")   -- per tornare al launcher
local StateManager     = require("core.state_manager")
local Rules            = require("core.rules")
local PhoneMenu        = require("core.phonemenu")
local L                = require("core.layout")
local Fonts            = require("core.fonts")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Arrange = require("core.arrange")
local Dot              = require("core.dotfont")
local S                = require("games.tris.settings")
local Marks            = require("games.tris.marks")
local Screen           = require("core.screen")
local Platform         = require("core.platform")

local M = {}

-- Anche in verticale: il blocco centrale si sposta e si ingrandisce
-- nel display stretto (core/arrange.lua, pushFrame)
M.portrait = true
local FRAME_W = 480

local W, H = L.FIELD_W, L.FIELD_H

local ITEMS = {
  { id = "cpu",  tag = "CPU",  text = "You (X) vs the computer (O)" },
  { id = "2p",   tag = "2P",   text = "Two players, taking turns" },
  { id = "demo", tag = "DEMO", text = "The computer plays by itself" },
  { id = "rules", tag = "RULES",  text = "How to play · keys · scoring" },
  { id = "back", tag = "BACK", text = "Back to the game collection" },
}

local selected = 1
local level = S.DEFAULT_LEVEL
local cursorY = 0

local LIST_Y = 170
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più
local levelRects = {}  -- le pillole della difficoltà (coordinate del display), per il tocco
local lastMouse = { x = -1, y = -1 }

-- Quale riga c'è sotto il mouse / il dito? (coordinate della tela)
local function rowAt(x, y)
  x, y = Arrange.toFrame(FRAME_W, x, y)
  if x < W / 2 - 204 or x > W / 2 + 200 then return nil end
  local i = math.floor((y - LIST_Y + 6) / ROW_H) + 1
  return ITEMS[i] and i or nil
end

local function levelAt(x, y)
  x, y = Arrange.toFrame(FRAME_W, x, y)
  for i, r in ipairs(levelRects) do
    if x >= r.x - 4 and x < r.x + r.w + 4 and y >= r.y - 8 and y < r.y + r.h + 8 then return i end
  end
  return nil
end

function M.enter(previousState, params)
  print("Entered state: tris menu")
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

function M.update(dt)
  local target = LIST_Y + (selected - 1) * ROW_H
  cursorY = cursorY + (target - cursorY) * (1 - math.exp(-dt * 18))

  -- Il mouse seleziona la riga solo quando si muove
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = rowAt(mx, my)
    if i and i ~= selected then selected = i; Sfx.play("move") end
  end
end

function M.draw()
  Ui.header("TIC TAC TOE", { { "MENU", true } }, "SELECT MODE", false)
  Ui.panel()

  Arrange.pushFrame(FRAME_W)

  -- Decorazione: una X e una O ai lati del titolo
  -- (in verticale titolo più piccolo, così ci sta nel display stretto)
  local pitch = Screen.portrait and 5 or 8
  local gap = Screen.portrait and 34 or 60
  local titleW = Dot.width("TIC TAC TOE", pitch)
  Marks.x(W / 2 - titleW / 2 - gap, 83, 20, 7, Ui.C.ink)
  Marks.o(W / 2 + titleW / 2 + gap, 83, 20, 7, Ui.C.accent, math.min(1, (Ui.time % 3) * 1.5))

  Dot.drawCentered("TIC TAC TOE", W / 2, Screen.portrait and 66 or 55, pitch, Ui.C.ink, Ui.C.ghost)
  local wins = math.floor(S.ROUNDS / 2) + 1
  Ui.text(string.format("THREE IN A ROW · WIN %d ROUNDS TO WIN THE MATCH", wins),
    0, 130, Ui.C.mid, Fonts.tiny, "center", W)

  local listX = W / 2 - 200
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", listX - 4, cursorY - 4, 400, ROW_H - 6, 3)

  for i, item in ipairs(ITEMS) do
    local y = LIST_Y + (i - 1) * ROW_H
    local active = (i == selected)
    local main = active and Ui.C.white or Ui.C.ink
    local soft = active and Ui.C.white or Ui.C.mid
    Ui.text(string.format("%02d", i), listX + 8, y, soft, Fonts.small)
    Ui.text(item.tag, listX + 52, y, main, Fonts.small)
    Ui.text(item.text, listX + 120, y, soft, Fonts.small)
  end

  -- Difficoltà: tre "pillole", quella attiva arancione
  local x = W / 2 - 110
  Ui.text("CPU", x - 44, 320, Ui.C.mid, Fonts.tiny)
  for i, lv in ipairs(S.LEVELS) do
    local w = Ui.chip(lv.name, x, 318, i == level)
    levelRects[i] = { x = x, y = 318, w = w, h = 18 }
    x = x + w + 8
  end
  if not Platform.touch then Ui.text("← →", x + 6, 320, Ui.C.mid, Fonts.tiny) end

  Arrange.pop()

  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { (level - 1) / (#S.LEVELS - 1), "mid", "LVL", S.LEVELS[level].name:sub(1, 3) },
      { (Ui.time * 0.1) % 1, "white", "T", string.format("%03d", math.floor(Ui.time) % 1000) },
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
    level = math.max(1, level - 1)
    Sfx.play("move")
  elseif key == "right" or key == "d" then
    level = math.min(#S.LEVELS, level + 1)
    Sfx.play("move")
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
  local lv = levelAt(x, y)
  if lv then
    if lv ~= level then level = lv; Sfx.play("move") end
    return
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
  title = "TIC TAC TOE",
  tagline = "THREE IN A ROW WINS THE ROUND",
  items = ITEMS, choose = choose,
  modes = PhoneMenu.names(S.LEVELS), mode = function() return level end,
  setMode = function(i)
    if i ~= level then level = i; Sfx.play("move") end
  end,
  cells = function() return { { "ROUNDS TO WIN", math.floor(S.ROUNDS / 2) + 1 } } end,
  artW = 110, artH = 50,
  art = function()
    Marks.x(-28, 0, 20, 7, Ui.C.ink)
    Marks.o(28, 0, 20, 7, Ui.C.accent, math.min(1, (Ui.time % 3) * 1.5))
  end,
})

return M
