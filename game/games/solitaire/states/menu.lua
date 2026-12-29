-- =========================================================
-- Stato: MENU del solitario
-- Scopo: scegliere DRAW 1 / DRAW 3 e cominciare.
--   ↑/↓ + Invio  -> riga (oppure 1-3), anche col mouse
--   ←/→          -> DRAW 1 / DRAW 3 (o un clic sulle pillole)
-- Sotto: i record della modalità scelta.
-- =========================================================

local Registry         = require("games.solitaire.registry")
local PlatformRegistry = require("core.registry")   -- per tornare al launcher
local StateManager     = require("core.state_manager")
local Rules            = require("core.rules")
local PhoneMenu        = require("core.phonemenu")
local L                = require("core.layout")
local Fonts            = require("core.fonts")
local Screen           = require("core.screen")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Theme = require("core.theme")
local Arrange          = require("core.arrange")
local Dot              = require("core.dotfont")
local S                = require("games.solitaire.settings")
local Scores           = require("games.solitaire.scores")
local Cards            = require("core.cards")
local Platform         = require("core.platform")

local M = {}

-- Sul telefono solo in orizzontale (main.lua gira il telefono di lato)
M.landscape = true

local FRAME_W = 480
local W = L.FIELD_W

local ITEMS = {
  { id = "play", tag = "PLAY", text = "A new deal, Klondike rules" },
  { id = "demo", tag = "DEMO", text = "The computer plays by itself" },
  { id = "rules", tag = "RULES",  text = "How to play · keys · scoring" },
  { id = "back", tag = "BACK", text = "Back to the game collection" },
}

local selected = 1
local draw = S.DEFAULT_DRAW
local cursorY = 0
local lastMouse = { x = -1, y = -1 }
local chipBoxes = {}

local LIST_X = W / 2 - 220
local LIST_W = 440
local LIST_Y = 124
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più
local CHIP_Y = 240

function M.enter()
  print("Entered state: solitaire menu")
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
    StateManager.switch(Registry.play, { mode = item.id, draw = draw })
  end
end

local function setDraw(d)
  d = math.max(1, math.min(#S.DRAWS, d))
  if d ~= draw then draw = d; Sfx.play("move") end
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

-- Ai lati del titolo due ventagli di carte
local DECOR = {
  { { r = 13, s = 3 }, { r = 12, s = 1 } },
  { { r = 1, s = 2 }, { r = 11, s = 4 } },
}

local function drawDecor(titleW)
  for side = 1, 2 do
    local cx = W / 2 + (side == 1 and -1 or 1) * (titleW / 2 + 66)
    for i, c in ipairs(DECOR[side]) do
      love.graphics.push()
      love.graphics.translate(cx + (i - 1.5) * 16, 56)
      love.graphics.rotate((i - 1.5) * 0.3)
      Cards.face(c, -20, -29, 40, 58)
      love.graphics.pop()
    end
  end
end

function M.draw()
  Ui.header("SOLITAIRE", { { "MENU", true } }, "SELECT MODE", false)
  Ui.panel()
  Arrange.pushFrame(FRAME_W)

  local titleW = Dot.width("SOLITAIRE", 6)
  Dot.drawCentered("SOLITAIRE", W / 2, 28, 6, Ui.C.ink, Ui.C.ghost)
  drawDecor(titleW)
  Ui.text(Theme.words("BUILD FOUR PILES FROM ACE TO KING · {CARD} AND BLACK TAKE TURNS DOWN THE COLUMNS"),
    0, 90, Ui.C.mid, Fonts.tiny, "center", W)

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

  -- DRAW 1 / DRAW 3: due pillole
  local widths, total = {}, 0
  for i, d in ipairs(S.DRAWS) do
    widths[i] = Fonts.width(Fonts.tiny, d.name) + 16
    total = total + widths[i] + 8
  end
  local x = W / 2 - total / 2
  Ui.text("MODE", x - 44, CHIP_Y + 2, Ui.C.mid, Fonts.tiny)
  chipBoxes = {}
  for i, d in ipairs(S.DRAWS) do
    Ui.chip(d.name, x, CHIP_Y, i == draw)
    chipBoxes[i] = { x = x, w = widths[i] }
    x = x + widths[i] + 8
  end
  if not Platform.touch then Ui.text("← →", x + 6, CHIP_Y + 2, Ui.C.mid, Fonts.tiny) end

  -- I record di questa modalità
  local st = Scores.stats[S.DRAWS[draw].id]
  Ui.text(string.format("WON %d / %d   STREAK %d (BEST %d)", st.won, st.played, st.streak, st.bestStreak),
    0, 276, Ui.C.ink, Fonts.small, "center", W)
  if st.won > 0 then
    Ui.text(string.format("BEST SCORE %04d   BEST TIME %s   FEWEST MOVES %d", st.score, Scores.clock(st.time), st.moves),
      0, 300, Ui.C.mid, Fonts.tiny, "center", W)
  else
    Ui.text(st.played > 0 and "NO WINS AT " .. S.DRAWS[draw].name .. " YET" or "NO GAMES AT " .. S.DRAWS[draw].name .. " YET",
      0, 300, Ui.C.mid, Fonts.tiny, "center", W)
  end

  Arrange.pop()

  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { (draw - 1) / (#S.DRAWS - 1), "mid", "DRAW", tostring(S.DRAWS[draw].n) },
      { st.played > 0 and st.won / st.played or 0, "white", "WON",
        st.played > 0 and string.format("%d%%", math.floor(100 * st.won / st.played + 0.5)) or "--" },
      Ui.volumeKnob() },
    { { "↑/↓", "SELECT" }, { "←/→", "MODE" }, { "ENTER", "OK" }, { "ESC", "BACK" } },
    { { "TAP", "SELECT" }, { "TAP PILL", "MODE" } })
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
    setDraw(draw - 1)
  elseif key == "right" or key == "d" then
    setDraw(draw + 1)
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
      if lx >= b.x - 3 and lx <= b.x + b.w + 3 then setDraw(i) return end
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
  title = "SOLITAIRE",
  tagline = function() return Theme.words("BUILD FOUR PILES FROM ACE TO KING · {CARD} AND BLACK TAKE TURNS DOWN THE COLUMNS") end,
  items = ITEMS, choose = choose,
  modes = PhoneMenu.names(S.DRAWS), mode = function() return draw end, setMode = setDraw,
  cells = function()
    local st = Scores.stats[S.DRAWS[draw].id]
    return { { "WON", st.won .. " / " .. st.played }, { "STREAK", st.streak },
      { "BEST TIME", st.won > 0 and Scores.clock(st.time) or "--" }, { "FEWEST MOVES", st.won > 0 and st.moves or "--" } }
  end,
  artW = 160, artH = 72,
  art = function() Cards.fan({ DECOR[1][1], DECOR[1][2], DECOR[2][1], DECOR[2][2] }) end,
})

return M
