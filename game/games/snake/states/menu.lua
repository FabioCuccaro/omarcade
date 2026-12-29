-- =========================================================
-- Stato: MENU di Snake
-- Scopo: scegliere la modalità (muri, wrap, demo) e vedere i record.
--   ↑/↓ + Invio  -> scegli (oppure 1-4, oppure clic)
-- Stesso schema dei menu degli altri giochi.
-- =========================================================

local Registry         = require("games.snake.registry")
local PlatformRegistry = require("core.registry")   -- per tornare al launcher
local StateManager     = require("core.state_manager")
local Rules            = require("core.rules")
local PhoneMenu        = require("core.phonemenu")
local L                = require("core.layout")
local Fonts            = require("core.fonts")
local Screen           = require("core.screen")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Arrange          = require("core.arrange")
local Dot              = require("core.dotfont")
local Scores           = require("games.snake.scores")

local M = {}
M.portrait = true
local FRAME_W = 480

local W, H = L.FIELD_W, L.FIELD_H

local ITEMS = {
  { id = "walls", tag = "WALLS", text = "Classic · the edges are walls" },
  { id = "wrap",  tag = "WRAP",  text = "Exit one side, enter the other" },
  { id = "demo",  tag = "DEMO",  text = "The computer plays by itself" },
  { id = "rules",  tag = "RULES",   text = "How to play · keys · scoring" },
  { id = "back",  tag = "BACK",  text = "Back to the game collection" },
}

local selected = 1
local cursorY = 0
local lastMouse = { x = -1, y = -1 }

local LIST_X = W / 2 - 230
local LIST_W = 460
local LIST_Y = 150
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più

function M.enter(previousState, params)
  print("Entered state: snake menu")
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
    StateManager.switch(Registry.play, { mode = item.id })
  end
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

-- Sotto il titolo un serpentino di punti scorre da sinistra a destra
-- e "mangia" il punto arancione, che poi ricompare più avanti.
local function drawCrawler(x0, y, width)
  local p = 8
  local cols = math.floor(width / p)
  local head = math.floor(Ui.time * 12) % (cols + 8)
  local food = (math.floor(head / 12) + 1) * 12
  for c = 0, cols - 1 do
    local x = x0 + c * p
    local inBody = c <= head and c > head - 6
    if inBody then
      love.graphics.setColor(Ui.alpha(Ui.C.ink, 1 - (head - c) * 0.12))
      love.graphics.rectangle("fill", x, y, p - 2, p - 2, 1)
    elseif c == food then
      love.graphics.setColor(Ui.C.accent)
      love.graphics.rectangle("fill", x, y, p - 2, p - 2, 1)
    else
      love.graphics.setColor(Ui.C.ghost)
      love.graphics.rectangle("fill", x + 2, y + 2, 2, 2)
    end
  end
end

function M.draw()
  Ui.header("SNAKE", { { "MENU", true } }, "SELECT", false)
  Ui.panel()

  Arrange.pushFrame(FRAME_W)

  Dot.drawCentered("SNAKE", W / 2, 30, 7, Ui.C.ink, Ui.C.ghost)
  local tw = Dot.width("SNAKE", 7)
  drawCrawler(W / 2 - tw / 2, 88, tw)

  Ui.text("EAT · GROW · DON'T BITE YOURSELF · FASTER EVERY 5 FOOD",
    Screen.portrait and (W / 2 - FRAME_W / 2) or 0, 110,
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

  -- Record delle due modalità sotto la lista
  local ry = LIST_Y + #ITEMS * ROW_H + 20
  Ui.text(string.format("WALLS %05d · LEN %03d", Scores.best.walls, Scores.len.walls),
    LIST_X, ry, Ui.C.ink, Fonts.small)
  Ui.text(string.format("WRAP %05d · LEN %03d", Scores.best.wrap, Scores.len.wrap),
    LIST_X, ry, Ui.C.ink, Fonts.small, "right", LIST_W)
  Ui.text("RECORDS", LIST_X, ry + 22, Ui.C.mid, Fonts.tiny, "center", LIST_W)

  Arrange.pop()

  local best = math.max(Scores.best.walls, Scores.best.wrap)
  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { math.min(1, best / 5000), "mid", "REC", string.format("%04d", math.min(9999, best)) },
      { (Ui.time * 0.1) % 1, "white", "T", string.format("%03d", math.floor(Ui.time) % 1000) },
      Ui.volumeKnob() },
    { { "↑/↓", "SELECT" }, { "ENTER", "OK" }, { "-/+", "VOL" }, { "ESC", "BACK" } },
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

-- Sul telefono: pulsanti grandi (core/phonemenu.lua)
PhoneMenu.attach(M, {
  title = "SNAKE",
  tagline = "EAT · GROW · DON'T BITE YOURSELF · FASTER EVERY 5 FOOD",
  items = ITEMS, choose = choose,
  cells = function()
    return { { "WALLS BEST", Scores.best.walls }, { "WRAP BEST", Scores.best.wrap },
      { "WALLS LENGTH", Scores.len.walls }, { "WRAP LENGTH", Scores.len.wrap } }
  end,
  artW = 200, artH = 24,
  art = function() drawCrawler(-96, -4, 192) end,
})

return M
