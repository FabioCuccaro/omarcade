-- =========================================================
-- launcher/graphics.lua – la schermata GRAPHICS (impostazioni grafiche)
-- Dal launcher: tasto G, oppure clic sulla pillola GRAPHICS in alto.
--
-- Una lista come i menu dei giochi. Ogni riga ha un valore:
--   ENTER / ← → / clic / tocco  cambiano il valore
--   ESC o BACK                  tornano ai giochi
-- Le scelte vengono salvate subito (core/display.lua).
--
-- Dalla pausa di un gioco (OPTIONS, core/pause.lua) la stessa lista si
-- apre SOPRA la partita, che resta ferma sotto: M.openOver(). In cima ci
-- sono le opzioni del gioco, se la sua scheda ne ha:
--   options = function()
--     return { { tag = "ODDS", value = "ON", text = "...", change = function() ... end } }
--   end
--
-- In verticale (telefono dritto) il blocco prende la larghezza del
-- display: righe più alte da toccare, valore a destra, e la
-- spiegazione della riga scelta sotto la lista.
--
-- Sul telefono (drawPhone) ogni opzione è una scheda con due frecce
-- grandi, e c'è anche il VOLUME: lì non esiste la manopola VOL.
-- =========================================================

local Registry     = require("core.registry")
local StateManager = require("core.state_manager")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Display      = require("core.display")
local Platform     = require("core.platform")
local PhoneMenu    = require("core.phonemenu")

local M = {}
M.portrait = true

local BLOCK_W = 560
local items      -- definita più sotto

local function rowH()
  if Screen.portrait then return 48 end
  -- se la lista è lunga le righe si stringono per starci
  local _, _, _, fh = Screen.field()
  return math.min(34, math.floor((fh - (over and 88 or 136)) / #items()))
end

local selected = 1
local cursorY = nil
local lastMouse = { x = -1, y = -1 }

local mobile = Platform.mobile
local over = false        -- aperta sopra una partita?

-- Le righe: id, etichetta, valore attuale, spiegazione breve
function items()
  local V = Display.values
  local list = {}
  local game = over and Registry.current
  if game and game.options then
    for _, o in ipairs(game.options()) do
      list[#list + 1] = { id = "game", tag = o.tag, value = o.value, text = o.text, change = o.change }
    end
  end
  list[#list + 1] = { id = "theme", tag = "THEME", value = Display.label("theme"),
    text = "LIGHT, DARK or classic: PAPER, TABLE" }
  -- I quadrati dei giochi: durante una partita non c'entrano
  if not over then
    list[#list + 1] = { id = "tiles", tag = "TILES", value = Display.label("tiles"),
      text = "The games as PHOTO or ICON" }
  end
  -- Il verso dello schermo conta solo col dito (telefono, tablet)
  if Platform.touch then
    list[#list + 1] = { id = "orientation", tag = "ORIENTATION", value = Display.label("orientation"),
      text = "Follow the phone, or lock it" }
  end
  if mobile then
    list[#list + 1] = { id = "volume", tag = "VOLUME", value = string.format("%02d", Sfx.volume),
      text = "Sounds of the games", change = function(d) Sfx.setVolume(Sfx.volume + d) end }
  else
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
  list[#list + 1] = { id = "back", tag = "BACK", value = "", text = over and "Back to the pause" or "Back to the game collection" }
  return list
end

-- x, y e larghezza del blocco centrale
local function block()
  local fx, fy, fw, fh = Screen.field()
  if Screen.portrait then return fx + 16, fy + 24, fw - 32 end
  local bh = (over and 64 or 112) + #items() * rowH()
  return fx + (fw - BLOCK_W) / 2, fy + math.max(16, (fh - bh) / 2), BLOCK_W
end

local function listY()
  local _, by = block()
  return by + (over and (Screen.portrait and 80 or 64) or Screen.portrait and 150 or 112)
end

function M.enter()
  print("Entered state: graphics")
  over = false
  selected = 1
  cursorY = nil
  lastMouse.x, lastMouse.y = Screen.mouse()
end

-- Sopra la partita in pausa: riceve lei tasti e tocchi (state_manager.lua)
function M.openOver()
  M.enter()
  over = true
  StateManager.setOverlay(M)
  Sfx.play("select")
end

local function back()
  Sfx.play("select", 0.5)
  if over then
    over = false
    StateManager.setOverlay(nil)
    return
  end
  StateManager.switch(Registry.launcher)
end

-- d = 1 valore dopo, d = -1 valore prima
local function choose(index, d)
  local item = items()[index]
  if not item then return end
  if item.id == "back" then back() return end
  Sfx.play("select")
  if item.change then
    item.change(d or 1)
  elseif item.id == "display" then
    Screen.toggleFullscreen()
  elseif item.id == "reset" then
    for k, v in pairs(Display.DEFAULTS) do Display.values[k] = v end
    Display.save()
    Display.apply()
    Screen.update()
  elseif item.id == "fps" and Display.values.vsync then
    -- il limite conta solo senza vsync: lo spegniamo noi
    Display.cycle("vsync", 1)
  else
    Display.cycle(item.id, d or 1)
    -- il verso può cambiare la forma della tela subito
    if item.id == "orientation" then Screen.update() end
  end
end

local function rowAt(x, y)
  local bx, _, bw = block()
  if x < bx - 4 or x > bx + bw then return nil end
  local i = math.floor((y - listY() + 6) / rowH()) + 1
  return items()[i] and i or nil
end

function M.update(dt)
  local list = items()
  if selected > #list then selected = #list end
  local target = listY() + (selected - 1) * rowH()
  cursorY = cursorY and cursorY + (target - cursorY) * (1 - math.exp(-dt * 18)) or target

  if mobile then return end
  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = rowAt(mx, my)
    if i and i ~= selected then selected = i; Sfx.play("move") end
  end
end

-- ---------------------------------------------------------
-- Sul telefono: schede con le frecce, su due colonne (orizzontale)
-- o una (verticale). BACK è nella barra in alto.
-- ---------------------------------------------------------
local function drawPhone()
  PhoneMenu.clearZones()
  local list = items()
  list[#list] = nil                       -- la voce BACK: basta il pulsante in alto
  local fx, fy, fw, fh = Screen.field()
  local pad, gap = 14, 10
  local cols = Screen.portrait and 1 or 2
  local rows = math.ceil(#list / cols)
  local w = (fw - 2 * pad - (cols - 1) * gap) / cols
  local h = math.min(92, (fh - 2 * pad - (rows - 1) * gap) / rows)
  for i, item in ipairs(list) do
    local x = fx + pad + math.floor((i - 1) / rows) * (w + gap)
    local y = fy + pad + (i - 1) % rows * (h + gap)
    love.graphics.setColor(Ui.C.white)
    love.graphics.rectangle("fill", x, y, w, h, 10)
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 10)
    local wide = item.id == "reset"
    local vw = 206                        -- frecce e valore
    local tw = w - (wide and 28 or vw + 26)
    PhoneMenu.text(item.tag, x + 14, y + h / 2 - 22, 19, Ui.C.ink, { bold = true, max = tw })
    PhoneMenu.text(item.text, x + 14, y + h / 2 + 4, 13, Ui.C.mid, { max = tw })
    if wide then
      PhoneMenu.zone(x, y, w, h, function() choose(i, 1) end)
    else
      local vx, bw = x + w - vw - 6, 56
      for _, d in ipairs({ -1, 1 }) do
        local ax = d < 0 and vx or vx + vw - bw
        love.graphics.setColor(Ui.C.panel)
        love.graphics.rectangle("fill", ax, y + 6, bw, h - 12, 8)
        local cx, cy = ax + bw / 2, y + h / 2
        love.graphics.setColor(Ui.C.ink)
        love.graphics.polygon("fill", cx + d * 9, cy, cx - d * 7, cy - 10, cx - d * 7, cy + 10)
        -- metà del valore va con la sua freccia: la zona è larga il doppio
        PhoneMenu.zone(d < 0 and vx or vx + vw / 2, y, vw / 2, h, function() choose(i, d) end)
      end
      PhoneMenu.text(item.value, vx + bw, y + h / 2 - 11, 18, Ui.C.accent,
        { bold = true, align = "center", w = vw - 2 * bw, max = vw - 2 * bw - 6 })
    end
  end
end

function M.draw()
  local pw, ph = love.graphics.getPixelDimensions()
  local px = string.format("%dx%d PX", pw, ph)
  if over then
    love.graphics.clear(Ui.C.body)      -- copre la partita, barra e manopole comprese
    Ui.header(Registry.current and Registry.current.title or "OMARCADE", { { "OPTIONS", true } }, px, false)
  else
    Ui.header("OMARCADE", { { "GAMES", false }, { "UPDATES", false }, { "GRAPHICS", true } }, px, false)
  end
  Ui.panel()
  if mobile then
    drawPhone()
    Ui.footer({}, { { "ESC", "BACK" } })
    return
  end

  local bx, by, bw = block()
  local fps = string.format("FPS %d · DPI SCALE %.2g", love.timer.getFPS(), love.window.getDPIScale())
  if over then
    if Screen.portrait then Dot.drawCentered("OPTIONS", bx + bw / 2, by, 6, Ui.C.ink, Ui.C.ghost)
    else Dot.draw("OPTIONS", bx, by, 6, Ui.C.ink, Ui.C.ghost) end
  elseif Screen.portrait then
    Dot.drawCentered("GRAPHICS", bx + bw / 2, by, 6, Ui.C.ink, Ui.C.ghost)
    Ui.text("DRAWN AT THE REAL PIXELS OF YOUR SCREEN: SHARP AT ANY SIZE.",
      bx, by + 60, Ui.C.ink, Fonts.small, "center", bw)
    Ui.text(fps, bx, by + 106, Ui.C.mid, Fonts.small, "center", bw)
  else
    Dot.draw("GRAPHICS", bx, by, 6, Ui.C.ink, Ui.C.ghost)
    Ui.text("DRAWN AT THE REAL PIXELS OF YOUR SCREEN: SHARP AT ANY SIZE.", bx, by + 58, Ui.C.ink, Fonts.small)
    Ui.text(fps, bx, by + 80, Ui.C.mid, Fonts.small)
  end

  local list = items()
  local ly = listY()
  if Screen.portrait then
    -- Righe alte: etichetta a sinistra, valore a destra
    local rh = rowH()
    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", bx, (cursorY or ly) - 12, bw, rh - 4, 4)
    for i, item in ipairs(list) do
      local iy = ly + (i - 1) * rh
      local active = (i == selected)
      Ui.text(item.tag, bx + 12, iy, active and Ui.C.white or Ui.C.ink, Fonts.small)
      local value = item.value
      if active and item.id ~= "back" and item.id ~= "reset" then value = "< " .. value .. " >" end
      Ui.text(value, bx, iy, active and Ui.C.white or Ui.C.accent, Fonts.small, "right", bw - 12)
    end
    local item = list[selected]
    if item then
      Ui.text(item.text:upper(), bx, ly + #list * rh + 4, Ui.C.mid, Fonts.tiny, "center", bw)
    end
  else
    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", bx - 4, (cursorY or ly) - 6, BLOCK_W, rowH() - 6, 3)
    for i, item in ipairs(list) do
      local iy = ly + (i - 1) * rowH()
      local active = (i == selected)
      local main = active and Ui.C.white or Ui.C.ink
      local soft = active and Ui.C.white or Ui.C.mid
      Ui.text(string.format("%02d", i), bx + 8, iy, soft, Fonts.small)
      Ui.text(item.tag, bx + 52, iy, main, Fonts.small)
      Ui.text(item.value, bx + 176, iy, active and Ui.C.white or Ui.C.accent, Fonts.small)
      Ui.text(item.text, bx + 290, iy + 2, soft, Fonts.tiny)
    end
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
  elseif key == "escape" or key == "g" or key == "tab" or (over and key == "p") then
    back()
  end
end

function M.mousepressed(x, y, button, istouch)
  if button ~= 1 then return end
  local chip = Ui.chipAt(x, y)
  if chip == 1 then back() return end
  if chip == 2 and not over then Sfx.play("select"); StateManager.switch(require("launcher.updates")) return end
  if mobile then PhoneMenu.tap(x, y) return end
  local i = rowAt(x, y)
  if i then
    -- col dito: il primo tocco sceglie la riga, il secondo cambia il valore
    if Ui.firstTap(istouch, i, selected) then selected = i return end
    selected = i
    choose(i, 1)
  end
end

return M
