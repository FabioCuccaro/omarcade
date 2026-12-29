-- =========================================================
-- core/levelmenu.lua
-- Scopo: il menu dei giochi "a livelli" (CRATES, LIGHTS, SLIDE),
-- uguale per tutti: titolo a punti con un disegnino, PLAY / DEMO /
-- BACK e sotto un selettore  ◀ 07 STORAGE ▶  (livello o misura).
-- Stesso schema del menu di Codebreaker, anche in verticale.
--
--   local Menu = require("core.levelmenu").new({
--     title  = "CRATES",          -- barra in alto e titolo a punti
--     dot    = "CRATES",          -- (facoltativo) titolo a punti diverso
--     hint   = "PUSH EVERY CRATE ONTO A TARGET",
--     items  = { { id = "play", tag = "PLAY", text = "..." }, ... },
--     label  = "LEVEL",
--     count  = function() return 14 end,      -- quante scelte
--     open   = function(i) return true end,   -- scelta sbloccata?
--     name   = function(i) return "07 STORAGE" end,
--     info   = function(i) return riga1, riga2 end,
--     cells  = function(i) return { { "PAR", 12 }, ... } end, -- record sul telefono
--     knobs  = function(i) return { manopole... } end,
--     art    = function(cx, y) ... end,       -- disegnino sotto il titolo
--     choose = function(id, i) ... end,       -- PLAY / DEMO scelti
--   })
--   Menu.selection = 3   -- (facoltativo) la scelta di partenza
-- La voce con id "back" torna sempre al launcher, "rules" apre le
-- regole del gioco (core/rules.lua).
-- =========================================================

local PlatformRegistry = require("core.registry")
local StateManager     = require("core.state_manager")
local L                = require("core.layout")
local Fonts            = require("core.fonts")
local Screen           = require("core.screen")
local Platform         = require("core.platform")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Arrange          = require("core.arrange")
local Dot              = require("core.dotfont")
local Rules            = require("core.rules")
local PhoneMenu        = require("core.phonemenu")

local F = {}

local FRAME_W = 480
local W = L.FIELD_W
local LIST_X = W / 2 - 230
local LIST_W = 460
local LIST_Y = 140
local ROW_H = 28   -- 28 e non 34: c'è la riga RULES in più
local SEL_Y = 254

function F.new(cfg)
  local M = { portrait = true, selection = 1 }
  local selected = 1
  local cursorY = 0
  local lastMouse = { x = -1, y = -1 }
  local arrows = {}

  local function clamp(i)
    local n = cfg.count()
    i = math.max(1, math.min(n, i))
    -- non oltre l'ultima scelta sbloccata
    while i > 1 and not cfg.open(i) do i = i - 1 end
    return i
  end

  function M.enter()
    print("Entered state: " .. cfg.title:lower() .. " menu")
    M.selection = clamp(M.selection)
    cursorY = LIST_Y + (selected - 1) * ROW_H
    lastMouse.x, lastMouse.y = Screen.mouse()
  end

  local function choose(index)
    local item = cfg.items[index]
    if item.id == "rules" then
      Rules.open()
      return
    end
    if item.id == "back" then
      Sfx.play("select", 0.5)
      StateManager.switch(PlatformRegistry.launcher)
    else
      Sfx.play("select")
      cfg.choose(item.id, M.selection)
    end
  end

  local function setSel(i)
    local before = M.selection
    if i == before + 1 and i <= cfg.count() and not cfg.open(i) then
      Ui.toast("FINISH LEVEL " .. string.format("%02d", before) .. " FIRST", 1.4)
      Sfx.play("nope")
      return
    end
    M.selection = clamp(i)
    if M.selection ~= before then Sfx.play("move") end
  end

  local function rowAt(x, y)
    x, y = Arrange.toFrame(FRAME_W, x, y)
    if x < LIST_X - 4 or x > LIST_X + LIST_W then return nil end
    local i = math.floor((y - LIST_Y + 6) / ROW_H) + 1
    return cfg.items[i] and i or nil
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
    Ui.header(cfg.title, { { "MENU", true } }, "SELECT MODE", false)
    Ui.panel()
    Arrange.pushFrame(FRAME_W)

    Dot.drawCentered(cfg.dot or cfg.title, W / 2, 20, 6, Ui.C.ink, Ui.C.ghost)
    if cfg.art then cfg.art(W / 2, 70) end
    Ui.text(cfg.hint, Screen.portrait and (W / 2 - FRAME_W / 2) or 0, 112,
      Ui.C.mid, Fonts.tiny, "center", Screen.portrait and FRAME_W or W)

    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", LIST_X - 4, cursorY - 4, LIST_W, ROW_H - 6, 3)
    for i, item in ipairs(cfg.items) do
      local y = LIST_Y + (i - 1) * ROW_H
      local active = (i == selected)
      local main = active and Ui.C.white or Ui.C.ink
      local soft = active and Ui.C.white or Ui.C.mid
      Ui.text(string.format("%02d", i), LIST_X + 8, y, soft, Fonts.small)
      Ui.text(item.tag, LIST_X + 52, y, main, Fonts.small)
      Ui.text(item.text, LIST_X + 140, y, soft, Fonts.small)
    end

    -- Il selettore:  LEVEL  [◀]  07 STORAGE  [▶]
    local name = cfg.name(M.selection)
    local nameW = math.max(150, Fonts.width(Fonts.small, name) + 24)
    local bw = 30
    local x0 = W / 2 - (nameW + 2 * bw + 12) / 2
    Ui.text(cfg.label, x0 - 64, SEL_Y + 3, Ui.C.mid, Fonts.tiny)
    arrows = { left = { x = x0, w = bw }, right = { x = x0 + bw + nameW + 12, w = bw } }
    local canL = M.selection > 1
    local canR = M.selection < cfg.count() and cfg.open(M.selection + 1)
    for side, a in pairs(arrows) do
      local on = (side == "left") and canL or canR
      love.graphics.setColor(Ui.C.white)
      love.graphics.rectangle("fill", a.x, SEL_Y - 2, a.w, 24, 4)
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", a.x + 0.5, SEL_Y - 1.5, a.w - 1, 23, 4)
      local cx, cy = a.x + a.w / 2, SEL_Y + 10
      love.graphics.setColor(on and Ui.C.ink or Ui.C.line)
      local d = side == "left" and -1 or 1
      love.graphics.polygon("fill", cx + 5 * d, cy, cx - 4 * d, cy - 6, cx - 4 * d, cy + 6)
    end
    Ui.text(name, x0 + bw + 6, SEL_Y + 1, Ui.C.ink, Fonts.small, "center", nameW)

    local a, b = cfg.info(M.selection)
    Ui.text(a or "", 0, 290, Ui.C.ink, Fonts.small, "center", W)
    Ui.text(b or "", 0, 314, Ui.C.mid, Fonts.tiny, "center", W)

    Arrange.pop()

    local knobs = cfg.knobs(M.selection)
    table.insert(knobs, 1, { selected / #cfg.items, "ink", "SEL", string.format("%02d", selected) })
    knobs[#knobs + 1] = Ui.volumeKnob()
    Ui.footer(knobs,
      { { "↑/↓", "SELECT" }, { "←/→", cfg.label }, { "ENTER", "OK" }, { "ESC", "BACK" } },
      { { "TAP", "MODE" }, { "TAP ◀ ▶", cfg.label } })
  end

  function M.keypressed(key)
    if Ui.volumeKey(key) then return end
    if key == "up" or key == "w" then
      selected = (selected - 2) % #cfg.items + 1
      Sfx.play("move")
    elseif key == "down" or key == "s" then
      selected = selected % #cfg.items + 1
      Sfx.play("move")
    elseif key == "left" or key == "a" then
      setSel(M.selection - 1)
    elseif key == "right" or key == "d" then
      setSel(M.selection + 1)
    elseif key == "pageup" then
      setSel(M.selection - 10)
    elseif key == "pagedown" then
      setSel(M.selection + 10)
    elseif key == "return" or key == "kpenter" or key == "space" then
      choose(selected)
    elseif tonumber(key) and cfg.items[tonumber(key)] then
      selected = tonumber(key)
      choose(selected)
    elseif key == "escape" then
      choose(#cfg.items)
    end
  end

  function M.mousepressed(x, y, button, istouch)
    if button ~= 1 then return end
    local lx, ly = Arrange.toFrame(FRAME_W, x, y)
    if ly >= SEL_Y - 10 and ly <= SEL_Y + 30 then
      for side, a in pairs(arrows) do
        if lx >= a.x - 8 and lx <= a.x + a.w + 8 then
          setSel(M.selection + (side == "left" and -1 or 1))
          return
        end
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
    title = cfg.title, tagline = cfg.hint, items = cfg.items, choose = choose,
    stepper = {
      name = function() return cfg.name(M.selection) end,
      can = function(d)
        local i = M.selection + d
        return i >= 1 and i <= cfg.count() and cfg.open(i)
      end,
      step = function(d) setSel(M.selection + d) end,
    },
    cells = function() return cfg.cells(M.selection) end,
    art = function() cfg.art(0, -20) end, artW = 130, artH = 50,
  })

  return M
end

return F
