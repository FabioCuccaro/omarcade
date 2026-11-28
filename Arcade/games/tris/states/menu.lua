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
local L                = require("core.layout")
local Fonts            = require("core.fonts")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Dot              = require("core.dotfont")
local S                = require("games.tris.settings")
local Marks            = require("games.tris.marks")

local M = {}

local W, H = L.FIELD_W, L.FIELD_H

local ITEMS = {
  { id = "cpu",  tag = "CPU",  text = "Tu (X) contro il computer (O)" },
  { id = "2p",   tag = "2P",   text = "Due giocatori, a turno" },
  { id = "demo", tag = "DEMO", text = "Il computer gioca da solo" },
  { id = "back", tag = "BACK", text = "Torna alla raccolta di giochi" },
}

local selected = 1
local level = S.DEFAULT_LEVEL
local cursorY = 0

local LIST_Y = 170
local ROW_H = 34

function M.enter(previousState, params)
  print("Entered state: tris menu")
  cursorY = LIST_Y + (selected - 1) * ROW_H
end

local function choose(index)
  local item = ITEMS[index]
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
end

function M.draw()
  Ui.header("TIC TAC TOE", { { "MENU", true } }, "SELEZIONA MODALITÀ", false)
  Ui.panel()

  love.graphics.push()
  love.graphics.translate(L.FIELD_X, L.FIELD_Y)

  -- Decorazione: una X e una O ai lati del titolo
  local titleW = Dot.width("TIC TAC TOE", 8)
  Marks.x(W / 2 - titleW / 2 - 60, 83, 20, 7, Ui.C.ink)
  Marks.o(W / 2 + titleW / 2 + 60, 83, 20, 7, Ui.C.accent, math.min(1, (Ui.time % 3) * 1.5))

  Dot.drawCentered("TIC TAC TOE", W / 2, 55, 8, Ui.C.ink, Ui.C.ghost)
  local wins = math.floor(S.ROUNDS / 2) + 1
  Ui.text(string.format("TRE IN FILA · CHI VINCE %d ROUND VINCE LA PARTITA", wins),
    0, 130, Ui.C.mid, Fonts.tiny, "center", W)

  local listX = W / 2 - 200
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", listX - 4, cursorY - 6, 400, ROW_H - 6, 3)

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
    x = x + Ui.chip(lv.name, x, 318, i == level) + 8
  end
  Ui.text("← →", x + 6, 320, Ui.C.mid, Fonts.tiny)

  love.graphics.pop()

  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { (level - 1) / (#S.LEVELS - 1), "mid", "LIV", S.LEVELS[level].name:sub(1, 3) },
      { (Ui.time * 0.1) % 1, "white", "T", string.format("%03d", math.floor(Ui.time) % 1000) },
      Ui.volumeKnob() },
    { { "↑/↓", "SCEGLI" }, { "←/→", "LIVELLO" }, { "INVIO", "OK" }, { "ESC", "INDIETRO" } })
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

return M
