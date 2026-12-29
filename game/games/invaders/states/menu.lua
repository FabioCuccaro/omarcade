-- =========================================================
-- Stato: MENU di Invaders
-- Scopo: scegliere la modalità e la velocità degli alieni.
--   ↑/↓ + Invio  -> modalità (oppure 1-3), anche col mouse/dito
--   ←/→          -> velocità (o un tocco sulle pillole)
-- Sotto: i record a quella velocità.
-- =========================================================

local Registry         = require("games.invaders.registry")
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
local S                = require("games.invaders.settings")
local Scores           = require("games.invaders.scores")
local Sprites          = require("games.invaders.sprites")

local M = {}

-- Anche in verticale: il blocco centrale si sposta e si ingrandisce
-- nel display stretto (core/arrange.lua, pushFrame)
M.portrait = true
local FRAME_W = 480

local W, H = L.FIELD_W, L.FIELD_H

local ITEMS = {
  { id = "play", tag = "PLAY", text = "Three cannons, endless waves" },
  { id = "demo", tag = "DEMO", text = "The computer plays by itself" },
  { id = "rules", tag = "RULES",  text = "How to play · keys · scoring" },
  { id = "back", tag = "BACK", text = "Back to the game collection" },
}

local selected = 1
local level = S.DEFAULT_SPEED      -- (qui il "livello" è la velocità degli alieni)
local cursorY = 0
local lastMouse = { x = -1, y = -1 }
local chipBoxes = {}

local LIST_X = W / 2 - 220
local LIST_W = 440
local LIST_Y = 124
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più
local CHIP_Y = 270

function M.enter(previousState, params)
  print("Entered state: invaders menu")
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
    StateManager.switch(Registry.play, { mode = item.id, speed = level })
  end
end

local function setLevel(l)
  l = math.max(1, math.min(#S.SPEEDS, l))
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

-- Ai lati del titolo due alieni che marciano sul posto
local function drawDecor(titleW)
  local frame = math.floor(Ui.time / 0.5) % 2 + 1
  for side = -1, 1, 2 do
    local x = W / 2 + side * (titleW / 2 + 44) - 12
    Sprites.draw(Sprites.ALIENS[side < 0 and 3 or 2][frame], x, 30, Ui.C.ink, 3)
    Sprites.draw(Sprites.ALIENS[1][3 - frame], x, 54, Ui.C.ink, 3)
  end
end

function M.draw()
  Ui.header("INVADERS", { { "MENU", true } }, "SELECT MODE", false)
  Ui.panel()

  Arrange.pushFrame(FRAME_W)

  local titleW = Dot.width("INVADERS", 7)
  Dot.drawCentered("INVADERS", W / 2, 24, 7, Ui.C.ink, Ui.C.ghost)
  drawDecor(titleW)
  Ui.text("STOP EVERY WAVE BEFORE IT LANDS · HIDE BEHIND THE SHIELDS · HIT THE SAUCER",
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
  for i, lv in ipairs(S.SPEEDS) do
    widths[i] = Fonts.width(Fonts.tiny, lv.name) + 16
    total = total + widths[i] + 8
  end
  local x = W / 2 - total / 2
  Ui.text("ALIENS", x - 56, CHIP_Y + 2, Ui.C.mid, Fonts.tiny)
  chipBoxes = {}
  for i, lv in ipairs(S.SPEEDS) do
    Ui.chip(lv.name, x, CHIP_Y, i == level)
    chipBoxes[i] = { x = x, w = widths[i] }
    x = x + widths[i] + 8
  end
  if not Platform.touch then Ui.text("← →", x + 6, CHIP_Y + 2, Ui.C.mid, Fonts.tiny) end

  -- I record a questa velocità
  local st = Scores.stats[S.SPEEDS[level].id]
  Ui.text(string.format("BEST %06d   TOP WAVE %s   PLAYED %02d",
      st.best, st.stage > 0 and string.format("%02d", st.stage) or "--", st.played),
    0, 302, Ui.C.ink, Fonts.small, "center", W)
  Ui.text(st.played > 0 and ("YOUR RECORD AT " .. S.SPEEDS[level].name .. " SPEED")
      or ("NO GAMES AT " .. S.SPEEDS[level].name .. " SPEED YET"),
    0, 324, Ui.C.mid, Fonts.tiny, "center", W)

  Arrange.pop()

  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { (level - 1) / (#S.SPEEDS - 1), "mid", "SPEED", S.SPEEDS[level].name:sub(1, 3) },
      { math.min(1, st.stage / 10), "white", "WAVE",
        st.stage > 0 and string.format("%02d", st.stage) or "--" },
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
  title = "INVADERS",
  tagline = "STOP EVERY WAVE BEFORE IT LANDS · HIDE BEHIND THE SHIELDS · HIT THE SAUCER",
  items = ITEMS, choose = choose,
  modes = PhoneMenu.names(S.SPEEDS), mode = function() return level end, setMode = setLevel,
  cells = function()
    local st = Scores.stats[S.SPEEDS[level].id]
    return { { "BEST", st.best }, { "TOP WAVE", st.stage > 0 and st.stage or "--" }, { "PLAYED", st.played } }
  end,
  artW = 100, artH = 56,
  art = function()
    love.graphics.translate(-W / 2 - 4, -52)
    drawDecor(-42)
  end,
})

return M
