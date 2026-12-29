-- =========================================================
-- Stato: MENU di Codebreaker
-- Scopo: scegliere PLAY o DEMO e il livello, e vedere i record.
--   ↑/↓ + Invio  -> modalità (oppure 1-3), anche col mouse/dito
--   ←/→          -> livello (o un tocco sulle pillole)
-- Stesso schema del menu di Simon (anche in verticale).
-- =========================================================

local Registry         = require("games.codebreaker.registry")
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
local Theme = require("core.theme")
local Arrange          = require("core.arrange")
local Dot              = require("core.dotfont")
local S                = require("games.codebreaker.settings")
local Scores           = require("games.codebreaker.scores")

local M = {}

M.portrait = true
local FRAME_W = 480

local W = L.FIELD_W

local ITEMS = {
  { id = "play", tag = "PLAY", text = "Crack the secret code in ten tries" },
  { id = "demo", tag = "DEMO", text = "The computer plays by itself" },
  { id = "rules", tag = "RULES",  text = "How to play · keys · scoring" },
  { id = "back", tag = "BACK", text = "Back to the game collection" },
}

local selected = 1
local level = S.DEFAULT_LEVEL
local cursorY = 0
local lastMouse = { x = -1, y = -1 }
local chipBoxes = {}

local LIST_X = W / 2 - 230
local LIST_W = 460
local LIST_Y = 140
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più
local CHIP_Y = 254

function M.enter()
  print("Entered state: codebreaker menu")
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

local function setLevel(s)
  s = math.max(1, math.min(#S.LEVELS, s))
  if s ~= level then level = s; Sfx.play("move") end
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
  local Pegs = require("games.codebreaker.pegs")
  Ui.header("CODEBREAKER", { { "MENU", true } }, "SELECT MODE", false)
  Ui.panel()
  Arrange.pushFrame(FRAME_W)

  Dot.drawCentered("CODE", W / 2, 24, 7, Ui.C.ink, Ui.C.ghost)
  -- sotto il titolo una riga di pioli che cambia piano, e la sua risposta
  local t = math.floor(Ui.time / 0.8)
  for i = 1, 4 do
    Pegs.draw((t + i * 2) % 6 + 1, W / 2 - 66 + (i - 1) * 30, 92, 22)
  end
  for k = 1, 4 do
    Pegs.mark(k <= (t % 5) and (k % 2 == 1 and "exact" or "near") or nil,
      W / 2 + 60 + ((k - 1) % 2) * 12, 86 + math.floor((k - 1) / 2) * 12, 4)
  end

  Ui.text(Theme.words("{ACCENT} MARK = RIGHT SYMBOL, RIGHT PLACE · RING = RIGHT SYMBOL, WRONG PLACE"),
    Screen.portrait and (W / 2 - FRAME_W / 2) or 0, 112,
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
  for i, sp in ipairs(S.LEVELS) do
    widths[i] = Fonts.width(Fonts.tiny, sp.name) + 16
    total = total + widths[i] + 8
  end
  local x = W / 2 - total / 2
  Ui.text("LEVEL", x - 56, CHIP_Y + 2, Ui.C.mid, Fonts.tiny)
  chipBoxes = {}
  for i, sp in ipairs(S.LEVELS) do
    Ui.chip(sp.name, x, CHIP_Y, i == level)
    chipBoxes[i] = { x = x, w = widths[i] }
    x = x + widths[i] + 8
  end
  if not Platform.touch then Ui.text("← →", x + 6, CHIP_Y + 2, Ui.C.mid, Fonts.tiny) end

  local lv = S.LEVELS[level]
  local st = Scores.stats[lv.id]
  Ui.text(string.format("%d PEGS · %d SYMBOLS · %s · %d TRIES", lv.pegs, lv.symbols,
    lv.repeats and "REPEATS ALLOWED" or "NO REPEATS", lv.tries), 0, 290, Ui.C.ink, Fonts.small, "center", W)
  Ui.text(st.played > 0 and string.format("CRACKED %d OF %d · BEST %s", st.won, st.played,
      st.best > 0 and (st.best .. " TRIES") or "--")
      or ("NO GAMES AT " .. lv.name .. " YET"),
    0, 314, Ui.C.mid, Fonts.tiny, "center", W)

  Arrange.pop()

  Ui.footer(
    { { selected / #ITEMS, "ink", "SEL", string.format("%02d", selected) },
      { (level - 1) / (#S.LEVELS - 1), "mid", "LVL", S.LEVELS[level].name:sub(1, 3) },
      { st.played > 0 and st.won / st.played or 0, "white", "WON", string.format("%02d", st.won) },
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
    if Ui.firstTap(istouch, i, selected) then selected = i return end
    selected = i
    choose(i)
  end
end

-- Sul telefono: pulsanti grandi (core/phonemenu.lua)
PhoneMenu.attach(M, {
  title = "CODEBREAKER",
  tagline = function() return Theme.words("{ACCENT} MARK = RIGHT SYMBOL, RIGHT PLACE · RING = RIGHT SYMBOL, WRONG PLACE") end,
  items = ITEMS, choose = choose,
  modes = PhoneMenu.names(S.LEVELS), mode = function() return level end, setMode = setLevel,
  cells = function()
    local lv = S.LEVELS[level]
    local st = Scores.stats[lv.id]
    return { { "CODE", lv.pegs .. " OF " .. lv.symbols }, { "REPEATS", lv.repeats and "YES" or "NO" },
      { "CRACKED", st.won .. " / " .. st.played }, { "FEWEST TRIES", st.best > 0 and st.best or "--" } }
  end,
  artW = 170, artH = 44,
  art = function()
    local Pegs = require("games.codebreaker.pegs")
    local t = math.floor(Ui.time / 0.8)
    for i = 1, 4 do Pegs.draw((t + i * 2) % 6 + 1, -66 + (i - 1) * 30, 0, 22) end
    for k = 1, 4 do
      Pegs.mark(k <= (t % 5) and (k % 2 == 1 and "exact" or "near") or nil,
        60 + ((k - 1) % 2) * 12, -6 + math.floor((k - 1) / 2) * 12, 4)
    end
  end,
})

return M
