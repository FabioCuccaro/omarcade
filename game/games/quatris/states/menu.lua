-- =========================================================
-- Stato: MENU di Quatris
-- Scopo: partire (scegliendo il livello di partenza), guardare
-- la demo, vedere i record.
--   ↑/↓ + Invio  -> scegli (oppure 1-4, oppure clic)
--   ←/→          -> livello di partenza (sulla riga LEVEL)
-- Stesso schema dei menu degli altri giochi.
-- =========================================================

local Registry         = require("games.quatris.registry")
local PlatformRegistry = require("core.registry")   -- per tornare al launcher
local StateManager     = require("core.state_manager")
local L                = require("core.layout")
local Fonts            = require("core.fonts")
local Screen           = require("core.screen")
local Platform         = require("core.platform")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Dot              = require("core.dotfont")
local S                = require("games.quatris.settings")
local Logic            = require("games.quatris.logic")
local Tiles            = require("games.quatris.tiles")
local Scores           = require("games.quatris.scores")

local M = {}

local W, H = L.FIELD_W, L.FIELD_H

-- Livello di partenza: resta quello scelto finché il gioco è aperto
local startLevel = 1

local ITEMS = {
  { id = "play",  tag = "PLAY",  text = "Marathon · faster every 10 lines" },
  { id = "level", tag = "LEVEL", text = "" },     -- il testo lo scrive draw()
  { id = "demo",  tag = "DEMO",  text = "The computer plays by itself" },
  { id = "back",  tag = "BACK",  text = "Back to the game collection" },
}

local selected = 1
local cursorY = 0
local lastMouse = { x = -1, y = -1 }

local LIST_X = W / 2 - 230
local LIST_W = 460
local LIST_Y = 150
local ROW_H = 34

function M.enter(previousState, params)
  print("Entered state: quatris menu")
  cursorY = LIST_Y + (selected - 1) * ROW_H
  lastMouse.x, lastMouse.y = Screen.mouse()
end

local function changeLevel(d)
  startLevel = (startLevel - 1 + d) % S.MAX_START_LEVEL + 1
  Sfx.play("move")
end

local function choose(index)
  local item = ITEMS[index]
  if item.id == "back" then
    Sfx.play("select", 0.5)
    StateManager.switch(PlatformRegistry.launcher)
  elseif item.id == "level" then
    changeLevel(1)
  else
    Sfx.play("select")
    StateManager.switch(Registry.play, { mode = (item.id == "demo") and "demo" or "marathon", level = startLevel })
  end
end

-- Quale riga c'è sotto il mouse? (coordinate della tela)
local function rowAt(x, y)
  x, y = x - L.FIELD_X, y - L.FIELD_Y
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

-- Sotto il titolo i 7 pezzi in fila; a turno uno "salta" su
-- di un punto, come un led che scorre.
local ORDER = { "I", "O", "T", "S", "Z", "J", "L" }

local function drawPieces(cx, y)
  local size, slot = 8, 44
  local x0 = cx - (#ORDER * slot) / 2
  local hop = math.floor(Ui.time * 3) % #ORDER + 1
  for i, k in ipairs(ORDER) do
    local dy = (i == hop) and -3 or 0
    Tiles.piece(k, x0 + (i - 1) * slot, y + dy, slot, 16, size)
  end
end

function M.draw()
  Ui.header("QUATRIS", { { "MENU", true } }, "SELECT", false)
  Ui.panel()

  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)

  Dot.drawCentered("QUATRIS", W / 2, 26, 7, Ui.C.ink, Ui.C.ghost)
  drawPieces(W / 2, 84)

  Ui.text("MOVE · ROTATE · CLEAR LINES · FOUR AT ONCE IS A QUATRIS",
    0, 112, Ui.C.mid, Fonts.tiny, "center", W)

  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", LIST_X - 4, cursorY - 6, LIST_W, ROW_H - 6, 3)

  for i, item in ipairs(ITEMS) do
    local y = LIST_Y + (i - 1) * ROW_H
    local active = (i == selected)
    local main = active and Ui.C.white or Ui.C.ink
    local soft = active and Ui.C.white or Ui.C.mid
    local text = item.text
    if item.id == "level" then
      text = string.format(Platform.touch and "Start at level %02d · tap to change" or "Start at level %02d · ←/→ to change", startLevel)
    end
    Ui.text(string.format("%02d", i), LIST_X + 8, y, soft, Fonts.small)
    Ui.text(item.tag, LIST_X + 52, y, main, Fonts.small)
    Ui.text(text, LIST_X + 140, y, soft, Fonts.small)
  end

  -- Record sotto la lista
  local ry = LIST_Y + #ITEMS * ROW_H + 20
  Ui.text(string.format("BEST %06d", Scores.best), LIST_X, ry, Ui.C.ink, Fonts.small)
  Ui.text(string.format("LINES %03d", Scores.lines), LIST_X, ry, Ui.C.ink, Fonts.small, "center", LIST_W)
  Ui.text(string.format("LEVEL %02d", Scores.level), LIST_X, ry, Ui.C.ink, Fonts.small, "right", LIST_W)
  Ui.text("RECORDS", LIST_X, ry + 22, Ui.C.mid, Fonts.tiny, "center", LIST_W)

  love.graphics.pop()

  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { (startLevel - 1) / (S.MAX_START_LEVEL - 1), "mid", "START", string.format("%02d", startLevel) },
      { math.min(1, Scores.best / 100000), "white", "REC", string.format("%04d", math.min(9999, math.floor(Scores.best / 10))) },
      Ui.volumeKnob() },
    { { "↑/↓", "SELECT" }, { "←/→", "LEVEL" }, { "ENTER", "OK" }, { "ESC", "BACK" } },
    { { "TAP", "CHOOSE" } })
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  if key == "up" or key == "w" then
    selected = (selected - 2) % #ITEMS + 1
    Sfx.play("move")
  elseif key == "down" or key == "s" then
    selected = selected % #ITEMS + 1
    Sfx.play("move")
  elseif (key == "left" or key == "a") then
    selected = 2
    changeLevel(-1)
  elseif (key == "right" or key == "d") then
    selected = 2
    changeLevel(1)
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
  local i = rowAt(x, y)
  if button == 1 and i then
    -- col dito: il primo tocco sceglie la riga, il secondo conferma
    if Ui.firstTap(istouch, i, selected) then selected = i return end
    selected = i
    choose(i)
  end
end

return M
