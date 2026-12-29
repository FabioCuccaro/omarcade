-- =========================================================
-- Stato: MENU di Flap
-- Scopo: scegliere PLAY o DEMO e la velocità, e vedere i record.
--   ↑/↓ + Invio  -> modalità (oppure 1-3), anche col mouse/dito
--   ←/→          -> velocità (o un tocco sulle pillole)
-- Stesso schema del menu di Simon (anche in verticale).
-- =========================================================

local Registry         = require("games.flap.registry")
local PlatformRegistry = require("core.registry")
local StateManager     = require("core.state_manager")
local Rules            = require("core.rules")
local PhoneMenu        = require("core.phonemenu")
local L                = require("core.layout")
local Fonts            = require("core.fonts")
local Screen           = require("core.screen")
local Platform         = require("core.platform")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Arrange          = require("core.arrange")
local Dot              = require("core.dotfont")
local S                = require("games.flap.settings")
local Scores           = require("games.flap.scores")

local M = {}

M.portrait = true
local FRAME_W = 480

local W = L.FIELD_W

local ITEMS = {
  { id = "play", tag = "PLAY", text = "One button · fly through the gates" },
  { id = "demo", tag = "DEMO", text = "The computer plays by itself" },
  { id = "rules", tag = "RULES",  text = "How to play · keys · scoring" },
  { id = "back", tag = "BACK", text = "Back to the game collection" },
}

local selected = 1
local speed = S.DEFAULT_SPEED
local cursorY = 0
local lastMouse = { x = -1, y = -1 }
local chipBoxes = {}

local LIST_X = W / 2 - 230
local LIST_W = 460
local LIST_Y = 136
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più
local CHIP_Y = 254

function M.enter()
  print("Entered state: flap menu")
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
    StateManager.switch(Registry.play, { mode = item.id, speed = speed })
  end
end

local function setSpeed(s)
  s = math.max(1, math.min(#S.SPEEDS, s))
  if s ~= speed then speed = s; Sfx.play("move") end
end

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

function M.draw()
  local Game = require("games.flap")
  Ui.header("FLAP", { { "MENU", true } }, "SELECT MODE", false)
  Ui.panel()
  Arrange.pushFrame(FRAME_W)

  local titleW = Dot.width("FLAP", 7)
  Dot.drawCentered("FLAP", W / 2, 24, 7, Ui.C.ink, Ui.C.ghost)
  -- ai lati del titolo il punto che saltella
  local p = (Ui.time % 0.6) / 0.6
  Game.drawBird(W / 2 - titleW / 2 - 50, 52 - math.sin(p * math.pi) * 14, 9, (p - 0.5) * 0.8)
  Game.drawPillar(W / 2 + titleW / 2 + 36, 20, 22, 20, false)
  Game.drawPillar(W / 2 + titleW / 2 + 36, 66, 22, 20, true)

  Ui.text("TAP OR PRESS SPACE TO FLAP · PASS THROUGH THE GATES · DON'T TOUCH ANYTHING",
    Screen.portrait and (W / 2 - FRAME_W / 2) or 0, Screen.portrait and 96 or 102,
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
    Ui.text(item.text, LIST_X + 140, y, soft, Fonts.small)
  end

  local widths, total = {}, 0
  for i, sp in ipairs(S.SPEEDS) do
    widths[i] = Fonts.width(Fonts.tiny, sp.name) + 16
    total = total + widths[i] + 8
  end
  local x = W / 2 - total / 2
  Ui.text("SPEED", x - 56, CHIP_Y + 2, Ui.C.mid, Fonts.tiny)
  chipBoxes = {}
  for i, sp in ipairs(S.SPEEDS) do
    Ui.chip(sp.name, x, CHIP_Y, i == speed)
    chipBoxes[i] = { x = x, w = widths[i] }
    x = x + widths[i] + 8
  end
  if not Platform.touch then Ui.text("← →", x + 6, CHIP_Y + 2, Ui.C.mid, Fonts.tiny) end

  local parts = {}
  for _, sp in ipairs(S.SPEEDS) do
    parts[#parts + 1] = string.format("%s %02d", sp.name, Scores.best[sp.id])
  end
  Ui.text("BEST GATES  " .. table.concat(parts, "   "), 0, 292, Ui.C.ink, Fonts.small, "center", W)
  local id = S.SPEEDS[speed].id
  Ui.text(Scores.played[id] > 0 and string.format("%d GAMES AT %s", Scores.played[id], S.SPEEDS[speed].name)
      or ("NO GAMES AT " .. S.SPEEDS[speed].name .. " YET"),
    0, 314, Ui.C.mid, Fonts.tiny, "center", W)

  Arrange.pop()

  local best = Scores.best[id]
  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { (speed - 1) / (#S.SPEEDS - 1), "mid", "SPD", S.SPEEDS[speed].name:sub(1, 3) },
      { math.min(1, best / 50), "white", "BEST", string.format("%02d", best) },
      Ui.volumeKnob() },
    { { "↑/↓", "SELECT" }, { "←/→", "SPEED" }, { "ENTER", "OK" }, { "ESC", "BACK" } },
    { { "TAP", "MODE" }, { "TAP PILL", "SPEED" } })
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
    setSpeed(speed - 1)
  elseif key == "right" or key == "d" then
    setSpeed(speed + 1)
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
      if lx >= b.x - 3 and lx <= b.x + b.w + 3 then setSpeed(i) return end
    end
  end
  local i = rowAt(x, y)
  if i then
    if Ui.firstTap(istouch, i, selected) then selected = i return end
    selected = i
    choose(i)
  end
end

-- Sul telefono: pulsanti grandi (core/phonemenu.lua)
PhoneMenu.attach(M, {
  title = "FLAP",
  tagline = "TAP TO FLAP · PASS THROUGH THE GATES · DON'T TOUCH ANYTHING",
  items = ITEMS, choose = choose,
  modes = PhoneMenu.names(S.SPEEDS), mode = function() return speed end, setMode = setSpeed,
  cells = function()
    local id = S.SPEEDS[speed].id
    return { { "BEST GATES", Scores.best[id] }, { "PLAYED", Scores.played[id] } }
  end,
  artW = 130, artH = 70,
  art = function()
    local Game = require("games.flap")
    local p = (Ui.time % 0.6) / 0.6
    Game.drawBird(-30, 8 - math.sin(p * math.pi) * 14, 9, (p - 0.5) * 0.8)
    Game.drawPillar(24, -33, 22, 20, false)
    Game.drawPillar(24, 13, 22, 20, true)
  end,
})

return M
