-- =========================================================
-- Stato: MENU di 2048
-- Scopo: scegliere tra partita e demo, e vedere il record.
--   ↑/↓ + Invio  -> scegli (oppure 1-3, oppure clic)
-- Stesso schema dei menu degli altri giochi.
-- =========================================================

local Registry         = require("games.2048.registry")
local PlatformRegistry = require("core.registry")   -- per tornare al launcher
local StateManager     = require("core.state_manager")
local Rules            = require("core.rules")
local PhoneMenu        = require("core.phonemenu")
local L                = require("core.layout")
local Fonts            = require("core.fonts")
local Screen           = require("core.screen")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Arrange = require("core.arrange")
local Dot              = require("core.dotfont")
local Scores           = require("games.2048.scores")
local Tiles            = require("games.2048.tiles")

local M = {}

-- Anche in verticale: il blocco centrale si sposta e si ingrandisce
-- nel display stretto (core/arrange.lua, pushFrame)
M.portrait = true
local FRAME_W = 480

local W, H = L.FIELD_W, L.FIELD_H

local ITEMS = {
  { id = "play", tag = "PLAY", text = "4x4 grid · reach 2048" },
  { id = "demo", tag = "DEMO",  text = "The computer plays by itself" },
  { id = "rules", tag = "RULES",  text = "How to play · keys · scoring" },
  { id = "back", tag = "BACK",  text = "Back to the game collection" },
}

local selected = 1
local cursorY = 0
local lastMouse = { x = -1, y = -1 }

local LIST_X = W / 2 - 230
local LIST_W = 460
local LIST_Y = 170
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più

function M.enter(previousState, params)
  print("Entered state: 2048 menu")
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

function M.draw()
  Ui.header("2048", { { "MENU", true } }, "SELECT", false)
  Ui.panel()

  Arrange.pushFrame(FRAME_W)

  -- Titolo: quattro tessere 2 0 4 8, con i colori di alcune tessere
  local TITLE_VALUES = { 64, 8, 64, 32 }    -- nero, grigio, nero, arancione
  local s, gap = 56, 8
  local x0 = W / 2 - (4 * s + 3 * gap) / 2
  for i, ch in ipairs({ "2", "0", "4", "8" }) do
    local x = x0 + (i - 1) * (s + gap)
    -- Una piccola onda: ogni tessera si alza un po' a turno
    local lift = math.max(0, math.sin(Ui.time * 3 - i * 0.7)) * 4
    local body, ink = Tiles.colors(TITLE_VALUES[i])
    love.graphics.setColor(0, 0, 0, 0.10)
    love.graphics.rectangle("fill", x, 38 + 2, s, s, 3)
    love.graphics.setColor(body)
    love.graphics.rectangle("fill", x, 38 - lift, s, s, 3)
    Dot.drawCentered(ch, x + s / 2, 38 - lift + (s - Dot.height(5)) / 2, 5, ink)
  end

  Ui.text("MERGE EQUAL TILES · EACH MERGE DOUBLES · REACH 2048",
    0, 118, Ui.C.mid, Fonts.tiny, "center", W)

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

  -- Record sotto la lista, con la tessera più grande mai fatta
  local ry = LIST_Y + #ITEMS * ROW_H + 24
  Ui.text(string.format("RECORD %06d", Scores.best), LIST_X, ry, Ui.C.ink, Fonts.small)
  Ui.text("BEST TILE", LIST_X, ry, Ui.C.mid, Fonts.small, "right", LIST_W - 52)
  if Scores.tile > 0 then
    Tiles.tile(LIST_X + LIST_W - 40, ry - 10, 36, Scores.tile)
  else
    Tiles.empty(LIST_X + LIST_W - 40, ry - 10, 36)
  end

  Arrange.pop()

  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { math.min(1, Scores.best / 20000), "mid", "REC", string.format("%03d", math.floor(Scores.best / 1000)) .. "K" },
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
  title = "2048",
  tagline = "MERGE EQUAL TILES · EACH MERGE DOUBLES · REACH 2048",
  items = ITEMS, choose = choose,
  cells = function()
    return { { "RECORD", Scores.best }, { "BEST TILE", Scores.tile > 0 and Scores.tile or "--" } }
  end,
  artW = 190, artH = 48,
  art = function()
    for i, v in ipairs({ 2, 8, 64, 32 }) do Tiles.tile(-94 + (i - 1) * 48, -22, 44, v) end
  end,
})

return M
