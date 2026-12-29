-- =========================================================
-- Stato: MENU del Campo minato
-- Scopo: scegliere la difficoltà (o la demo) e vedere i record.
--   ↑/↓ + Invio  -> scegli (oppure 1-5, oppure clic)
-- Stesso schema dei menu di Pong e Tris.
-- =========================================================

local Registry         = require("games.mines.registry")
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
local S                = require("games.mines.settings")
local Scores           = require("games.mines.scores")
local Tiles            = require("games.mines.tiles")

local M = {}
M.portrait = true
local FRAME_W = 480

local W, H = L.FIELD_W, L.FIELD_H

-- Le prime tre voci sono le difficoltà (stesso ordine di S.LEVELS)
local ITEMS = {}
for i, lv in ipairs(S.LEVELS) do
  ITEMS[i] = { id = "play", level = i, tag = lv.name,
    text = string.format("%dx%d · %d MINES", lv.cols, lv.rows, lv.mines) }
end
ITEMS[#ITEMS + 1] = { id = "demo", tag = "DEMO", text = "The computer plays by itself" }
ITEMS[#ITEMS + 1] = { id = "rules", tag = "RULES", text = "How to play · keys · scoring" }
ITEMS[#ITEMS + 1] = { id = "back", tag = "BACK", text = "Back to the game collection" }

local selected = S.DEFAULT_LEVEL
local cursorY = 0
local lastMouse = { x = -1, y = -1 }

local LIST_X = W / 2 - 230
local LIST_W = 460
local LIST_Y = 150
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più

function M.enter(previousState, params)
  print("Entered state: mines menu")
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
    StateManager.switch(Registry.play, { mode = item.id, level = item.level or 1 })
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

-- Record in formato "042.3 S" oppure "---"
local function recordText(level)
  local best = Scores.best[S.LEVELS[level].id]
  return best and string.format("REC %5.1f S", best) or "REC  ---"
end

function M.draw()
  Ui.header("MINESWEEPER", { { "MENU", true } }, "CHOOSE A FIELD", false)
  Ui.panel()

  Arrange.pushFrame(FRAME_W)

  -- Titolo a punti, con una bandierina e una mina ai lati
  -- In verticale il titolo è più piccolo, per stare nella cornice
  local pitch = Screen.portrait and 5 or 7
  Dot.drawCentered("MINESWEEPER", W / 2, 44, pitch, Ui.C.ink, Ui.C.ghost)
  local titleW = Dot.width("MINESWEEPER", pitch)
  local s = Screen.portrait and 0 or 40
  local lx, rx = W / 2 - titleW / 2 - 40 - s, W / 2 + titleW / 2 + 40
  if s > 0 then
    Tiles.closed(lx, 48, s)
    Tiles.flag(lx, 48, s, math.min(1, (Ui.time % 3) * 2))
    Tiles.open(rx, 48, s, Ui.C.accent)
    Tiles.mine(rx, 48, s)
  end

  Ui.text("CLEAR EVERY CELL WITHOUT MINES · THE FIRST CLICK IS ALWAYS SAFE",
    Screen.portrait and (W / 2 - FRAME_W / 2) or 0, Screen.portrait and 96 or 116,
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
    local text = item.text
    local lv = S.LEVELS[item.level or 0]
    if lv and Screen.portrait and lv.cols > lv.rows then
      -- In verticale il campo largo si gira: 30x16 diventa 16x30
      text = string.format("%dx%d · %d MINES", lv.rows, lv.cols, lv.mines)
    end
    Ui.text(text, LIST_X + 140, y, soft, Fonts.small)
    if item.level then
      Ui.text(recordText(item.level), LIST_X, y, soft, Fonts.small, "right", LIST_W - 16)
    end
  end

  Arrange.pop()

  local lv = S.LEVELS[ITEMS[selected].level or 1]
  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { lv.mines / 99, "mid", "MINES", string.format("%02d", lv.mines) },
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
  title = "MINESWEEPER",
  tagline = "CLEAR EVERY CELL WITHOUT MINES · THE FIRST TAP IS ALWAYS SAFE",
  items = ITEMS, choose = choose,
  cells = function()
    local out = {}
    for i, lv in ipairs(S.LEVELS) do
      local best = Scores.best[lv.id]
      out[i] = { lv.name .. " BEST", best and string.format("%.1f S", best) or "--" }
    end
    return out
  end,
  artW = 140, artH = 44,
  art = function()
    Tiles.closed(-64, -20, 40)
    Tiles.flag(-64, -20, 40, math.min(1, (Ui.time % 3) * 2))
    Tiles.closed(-20, -20, 40)
    Tiles.open(24, -20, 40, Ui.C.accent)
    Tiles.mine(24, -20, 40)
  end,
})

return M
