-- =========================================================
-- launcher/graphics.lua – la schermata GRAPHICS (impostazioni grafiche)
-- Dal launcher: tasto G, oppure clic sulla pillola GRAPHICS in alto.
--
-- Una lista come i menu dei giochi. Ogni riga ha un valore:
--   ENTER / ← → / clic / tocco  cambiano il valore
--   ESC o BACK                  tornano ai giochi
-- Le scelte vengono salvate subito (core/display.lua).
-- =========================================================

local Registry     = require("core.registry")
local StateManager = require("core.state_manager")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Display      = require("core.display")

local M = {}

local BLOCK_W = 560
local ROW_H = 34

local selected = 1
local cursorY = nil
local lastMouse = { x = -1, y = -1 }

local mobile = love.system.getOS() == "Android" or love.system.getOS() == "iOS"

-- Le righe: id, etichetta, valore attuale, spiegazione breve
local function items()
  local V = Display.values
  local list = {}
  if not mobile then
    list[#list + 1] = { id = "display", tag = "DISPLAY",
      value = love.window.getFullscreen() and "FULLSCREEN" or "WINDOW",
      text = "F11 also works everywhere" }
  end
  list[#list + 1] = { id = "vsync", tag = "VSYNC", value = Display.label("vsync"),
    text = "Wait for the screen: no tearing" }
  list[#list + 1] = { id = "fps", tag = "FPS LIMIT", value = V.vsync and "VSYNC" or Display.label("fps"),
    text = V.vsync and "Set by the screen while VSYNC is ON" or "Frames per second, at most" }
  list[#list + 1] = { id = "antialias", tag = "ANTIALIAS", value = Display.label("antialias"),
    text = "Smooth edges. Lower = faster on 4K" }
  list[#list + 1] = { id = "reset", tag = "DEFAULTS", value = "", text = "Back to the recommended values" }
  list[#list + 1] = { id = "back", tag = "BACK", value = "", text = "Back to the game collection" }
  return list
end

local function block()
  local fx, fy, fw, fh = Screen.field()
  local bh = 330
  return fx + (fw - BLOCK_W) / 2, fy + math.max(16, (fh - bh) / 2)
end

local function listY()
  local _, by = block()
  return by + 112
end

function M.enter()
  print("Entered state: graphics")
  selected = 1
  cursorY = nil
  lastMouse.x, lastMouse.y = Screen.mouse()
end

local function back()
  Sfx.play("select", 0.5)
  StateManager.switch(Registry.launcher)
end

-- d = 1 valore dopo, d = -1 valore prima
local function choose(index, d)
  local item = items()[index]
  if not item then return end
  if item.id == "back" then back() return end
  Sfx.play("select")
  if item.id == "display" then
    Screen.toggleFullscreen()
  elseif item.id == "reset" then
    for k, v in pairs(Display.DEFAULTS) do Display.values[k] = v end
    Display.save()
    Display.apply()
  elseif item.id == "fps" and Display.values.vsync then
    -- il limite conta solo senza vsync: lo spegniamo noi
    Display.cycle("vsync", 1)
  else
    Display.cycle(item.id, d or 1)
  end
end

local function rowAt(x, y)
  local bx = block()
  if x < bx - 4 or x > bx + BLOCK_W then return nil end
  local i = math.floor((y - listY() + 6) / ROW_H) + 1
  return items()[i] and i or nil
end

function M.update(dt)
  local list = items()
  if selected > #list then selected = #list end
  local target = listY() + (selected - 1) * ROW_H
  cursorY = cursorY and cursorY + (target - cursorY) * (1 - math.exp(-dt * 18)) or target

  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = rowAt(mx, my)
    if i and i ~= selected then selected = i; Sfx.play("move") end
  end
end

function M.draw()
  local pw, ph = love.graphics.getPixelDimensions()
  Ui.header("OMARCADE", { { "GAMES", false }, { "UPDATES", false }, { "GRAPHICS", true } },
    string.format("%dx%d PX", pw, ph), false)
  Ui.panel()

  local bx, by = block()
  Dot.draw("GRAPHICS", bx, by, 6, Ui.C.ink, Ui.C.ghost)
  Ui.text("DRAWN AT THE REAL PIXELS OF YOUR SCREEN: SHARP AT ANY SIZE.", bx, by + 58, Ui.C.ink, Fonts.small)
  Ui.text(string.format("FPS %d · DPI SCALE %.2g", love.timer.getFPS(), love.window.getDPIScale()),
    bx, by + 80, Ui.C.mid, Fonts.small)

  local list = items()
  local ly = listY()
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", bx - 4, (cursorY or ly) - 6, BLOCK_W, ROW_H - 6, 3)
  for i, item in ipairs(list) do
    local iy = ly + (i - 1) * ROW_H
    local active = (i == selected)
    local main = active and Ui.C.white or Ui.C.ink
    local soft = active and Ui.C.white or Ui.C.mid
    Ui.text(string.format("%02d", i), bx + 8, iy, soft, Fonts.small)
    Ui.text(item.tag, bx + 52, iy, main, Fonts.small)
    Ui.text(item.value, bx + 160, iy, active and Ui.C.white or Ui.C.accent, Fonts.small)
    Ui.text(item.text, bx + 270, iy + 2, soft, Fonts.tiny)
  end

  Ui.footer(
    { { selected / #list, "ink", "SEL", string.format("%02d", selected) },
      { love.timer.getFPS() / 240, "accent", "FPS", string.format("%03d", love.timer.getFPS()) },
      { (Ui.time * 0.1) % 1, "white", "T", string.format("%03d", math.floor(Ui.time) % 1000) },
      Ui.volumeKnob() },
    { { "↑/↓", "SELECT" }, { "←/→", "CHANGE" }, { "ENTER", "OK" }, { "ESC", "BACK" } },
    { { "TAP", "CHOOSE" } })
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  local n = #items()
  if key == "up" or key == "w" then
    selected = (selected - 2) % n + 1
    Sfx.play("move")
  elseif key == "down" or key == "s" then
    selected = selected % n + 1
    Sfx.play("move")
  elseif key == "left" or key == "a" then
    local id = items()[selected].id
    if id ~= "back" and id ~= "reset" then choose(selected, -1) end
  elseif key == "right" or key == "d" then
    local id = items()[selected].id
    if id ~= "back" and id ~= "reset" then choose(selected, 1) end
  elseif key == "return" or key == "kpenter" or key == "space" then
    choose(selected, 1)
  elseif tonumber(key) and items()[tonumber(key)] then
    selected = tonumber(key)
    choose(selected, 1)
  elseif key == "escape" or key == "g" or key == "tab" then
    back()
  end
end

function M.mousepressed(x, y, button, istouch)
  if button ~= 1 then return end
  local chip = Ui.chipAt(x, y)
  if chip == 1 then back() return end
  if chip == 2 then Sfx.play("select"); StateManager.switch(require("launcher.updates")) return end
  local i = rowAt(x, y)
  if i then
    -- col dito: il primo tocco sceglie la riga, il secondo cambia il valore
    if Ui.firstTap(istouch, i, selected) then selected = i return end
    selected = i
    choose(i, 1)
  end
end

return M
