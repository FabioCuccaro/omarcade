-- =========================================================
-- Stato: MENU
-- Scopo: schermata iniziale, scelta della modalità.
-- Si naviga con le frecce + Invio (come sui pulsanti di un synth),
-- oppure direttamente con i numeri 1-4.
-- Dietro al menu una pallina rimbalza da sola: piccolo "attract mode".
-- =========================================================

local Registry     = require("games.pong.registry")
local PlatformRegistry = require("core.registry")   -- per tornare al launcher
local StateManager = require("core.state_manager")
local Rules            = require("core.rules")
local PhoneMenu        = require("core.phonemenu")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local S            = require("games.pong.settings")
local Screen       = require("core.screen")
local Arrange      = require("core.arrange")

local M = {}
-- Anche in verticale: la lista si ingrandisce nel display stretto
-- (vedi core/arrange.lua, pushFrame)
M.portrait = true
local FRAME_W = 460

local W, H = L.FIELD_W, L.FIELD_H

local ITEMS = {
  { id = "cpu",  tag = "CPU",  text = "Play against the computer" },
  { id = "2p",   tag = "2P",   text = "Two players, one keyboard or screen",
    phoneText = "Two players, one phone" },
  { id = "demo", tag = "DEMO", text = "The computer plays by itself" },
  { id = "rules", tag = "RULES",  text = "How to play · keys · scoring" },
  { id = "back", tag = "BACK", text = "Back to the game collection" },
}

local selected = 1
local cursorY = 0      -- posizione animata del cursore arancione
local bob = { x = 120, y = 80, vx = 90, vy = 70 }  -- pallina di sfondo

local LIST_Y = 170
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più
local lastMouse = { x = -1, y = -1 }

-- Quale riga c'è sotto il mouse / il dito? (coordinate della tela)
local function rowAt(x, y)
  x, y = Arrange.toFrame(FRAME_W, x, y)
  if x < W / 2 - 204 or x > W / 2 + 200 then return nil end
  local i = math.floor((y - LIST_Y + 6) / ROW_H) + 1
  return ITEMS[i] and i or nil
end

function M.enter(previousState, params)
  print("Entered state: menu")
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

function M.update(dt)
  -- Il cursore "scivola" verso la riga scelta (interpolazione esponenziale:
  -- ogni frame copre una parte fissa della distanza che manca)
  local target = LIST_Y + (selected - 1) * ROW_H
  cursorY = cursorY + (target - cursorY) * (1 - math.exp(-dt * 18))

  -- Pallina di sfondo che rimbalza sui bordi (in verticale solo
  -- nella parte centrale, quella che si vede nel display stretto)
  local x0, x1 = 0, W - 8
  if Screen.portrait then x0, x1 = W / 2 - FRAME_W / 2, W / 2 + FRAME_W / 2 - 8 end
  bob.x = bob.x + bob.vx * dt
  bob.y = bob.y + bob.vy * dt
  if bob.x < x0 or bob.x > x1 then bob.vx = -bob.vx end
  if bob.y < 0 or bob.y > H - 8 then bob.vy = -bob.vy end
  bob.x = math.max(x0, math.min(x1, bob.x))
  bob.y = math.max(0, math.min(H - 8, bob.y))

  -- Il mouse seleziona la riga solo quando si muove
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = rowAt(mx, my)
    if i and i ~= selected then selected = i; Sfx.play("move") end
  end
end

function M.draw()
  Ui.header("PONG", { { "MENU", true } }, "SELECT MODE", false)
  Ui.panel()

  Arrange.pushFrame(FRAME_W)

  love.graphics.setColor(Ui.alpha(Ui.C.accent, 0.35))
  love.graphics.rectangle("fill", bob.x, bob.y, 8, 8, 2)

  -- Titolo a punti
  Dot.drawCentered("PONG", W / 2, 48, 10, Ui.C.ink, Ui.C.ghost)
  Ui.text("FIRST TO " .. S.WIN_SCORE .. " POINTS WINS", 0, 130, Ui.C.mid, Fonts.tiny, "center", W)

  -- Lista: numero, etichetta, descrizione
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

  Arrange.pop()

  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { S.WIN_SCORE / 10, "mid", "PTS", string.format("%02d", S.WIN_SCORE) },
      { (Ui.time * 0.1) % 1, "white", "T", string.format("%03d", math.floor(Ui.time) % 1000) },
      Ui.volumeKnob() },
    { { "↑/↓", "SELECT" }, { "ENTER", "OK" }, { "-/+", "VOL" }, { "ESC", "BACK" } },
    { { "TAP", "CHOOSE" } })
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end

  if key == "up" or key == "w" then
    selected = (selected - 2) % #ITEMS + 1   -- giro: dalla prima si va all'ultima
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
    choose(#ITEMS)   -- l'ultima voce: torna al launcher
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
  title = "PONG",
  tagline = "FIRST TO " .. S.WIN_SCORE .. " POINTS WINS",
  items = ITEMS, choose = choose,
  cells = function() return { { "POINTS TO WIN", S.WIN_SCORE } } end,
  artW = 180, artH = 64,
  art = function()
    -- due racchette e la pallina che va avanti e indietro
    local t = Ui.time / 1.1
    local k = math.abs((t % 2) - 1)
    local y = math.sin(t * 2.1) * 20
    love.graphics.setColor(Ui.C.ink)
    love.graphics.rectangle("fill", -84, math.max(-32, math.min(4, y - 14)), 8, 28, 2)
    love.graphics.rectangle("fill", 76, math.max(-32, math.min(4, y - 14)), 8, 28, 2)
    love.graphics.setColor(Ui.C.line)
    for i = -3, 3 do love.graphics.rectangle("fill", -1, i * 9 - 2, 2, 5) end
    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", -75 + k * 142, y - 4, 8, 8, 2)
  end,
})

return M
