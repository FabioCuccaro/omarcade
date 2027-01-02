-- =========================================================
-- core/cardmenu.lua – il MENU comune dei giochi di carte
-- (FreeCell, Blackjack, Scopa: stesso aspetto del menu di Solitaire)
-- Con un disegno proprio al posto delle carte (art) va bene anche per
-- altri giochi: Battleship e Sudoku lo usano così.
--   titolo a punti con due ventagli di carte ai lati, una riga di
--   spiegazione, la lista (PLAY, DEMO, RULES, BACK...), le pillole
--   della modalità (facoltative) e due righe di record.
--
-- Uso (in games/<id>/states/menu.lua):
--   return CardMenu.new({
--     title = "FREECELL", tagline = "...",
--     items = { { id = "play", tag = "PLAY", text = "..." }, ... },
--         -- "rules" e "back" li gestisce il menu da solo
--     modes = { "EASY", "HARD" }, mode = 1,   -- facoltativo
--     decor = { { c, c }, { c, c } },          -- carte { r, s } ai lati
--     art = function(cx, cy, side) ... end,    -- al posto di decor: disegno
--                                              -- libero, 80x60, side = 1 | 2
--     enter = function() ... end,              -- facoltativa, a ogni ingresso
--     stats = function(mode) return riga1, riga2 end,
--     knob  = function(mode) return { valore, "white", "WON", "50%" } end,
--     choose = function(id, mode) ... end,     -- PLAY, DEMO...
--     portrait = true,                         -- disegno anche verticale
--     cells = function(mode) return { { "WON", 3 }, ... } end, -- i record
--                                              -- per il menu da telefono (max 4)
--     saved = function() ... end,              -- c'è una partita da riprendere?
--   })
-- Tastiera: ↑/↓ + Invio (o 1-9), ←/→ modalità, Esc indietro.
-- =========================================================

local PlatformRegistry = require("core.registry")
local StateManager     = require("core.state_manager")
local Rules            = require("core.rules")
local Fonts            = require("core.fonts")
local Screen           = require("core.screen")
local Sfx              = require("core.sfx")
local Ui               = require("core.ui")
local Arrange          = require("core.arrange")
local Dot              = require("core.dotfont")
local Cards            = require("core.cards")
local Platform         = require("core.platform")
local PhoneMenu        = require("core.phonemenu")

local M = {}

local FRAME_W = 480
local LIST_W = 440
local LIST_Y = 124
local ROW_H = 28

function M.new(cfg)
  local S = { portrait = cfg.portrait, landscape = cfg.landscape }
  local items = cfg.items
  -- con tante voci le righe si stringono, così i record restano dentro
  local ROW_H = #items > 6 and 24 or ROW_H
  local selected, cursorY = 1, 0
  local lastMouse = { x = -1, y = -1 }
  local chipBoxes = {}
  cfg.mode = cfg.mode or 1
  -- larghezza del disegno: sempre quella orizzontale (880); in
  -- verticale Arrange.pushFrame lo sposta e lo ingrandisce
  local W = 880
  local listX = W / 2 - LIST_W / 2
  local chipY = LIST_Y + #items * ROW_H + 10

  local function choose(i)
    local id = items[i].id
    if id == "rules" then Rules.open() return end
    if id == "back" then
      Sfx.play("select", 0.5)
      StateManager.switch(PlatformRegistry.launcher)
      return
    end
    Sfx.play("select")
    cfg.choose(id, cfg.mode)
  end

  local function setMode(d)
    if not cfg.modes then return end
    d = math.max(1, math.min(#cfg.modes, d))
    if d ~= cfg.mode then cfg.mode = d; Sfx.play("move") end
  end

  local function rowAt(x, y)
    x, y = Arrange.toFrame(FRAME_W, x, y)
    if x < listX - 4 or x > listX + LIST_W then return nil end
    local i = math.floor((y - LIST_Y + 6) / ROW_H) + 1
    return items[i] and i or nil
  end

  function S.enter()
    if cfg.enter then cfg.enter() end
    cursorY = LIST_Y + (selected - 1) * ROW_H
    lastMouse.x, lastMouse.y = Screen.mouse()
  end

  function S.update(dt)
    local target = LIST_Y + (selected - 1) * ROW_H
    cursorY = cursorY + (target - cursorY) * (1 - math.exp(-dt * 18))
    local mx, my = Screen.mouse()
    if mx ~= lastMouse.x or my ~= lastMouse.y then
      lastMouse.x, lastMouse.y = mx, my
      local i = rowAt(mx, my)
      if i and i ~= selected then selected = i; Sfx.play("move") end
    end
  end

  local function drawDecor(titleW)
    for side = 1, 2 do
      local cx = W / 2 + (side == 1 and -1 or 1) * (titleW / 2 + 66)
      if cfg.art then cfg.art(cx, 56, side) end
      for i, c in ipairs(cfg.decor and cfg.decor[side] or {}) do
        love.graphics.push()
        love.graphics.translate(cx + (i - 1.5) * 16, 56)
        love.graphics.rotate((i - 1.5) * 0.3)
        Cards.face(c, -20, -29, 40, 58)
        love.graphics.pop()
      end
    end
  end

  function S.draw()
    Ui.header(cfg.title, { { "MENU", true } }, "SELECT", false)
    Ui.panel()
    Arrange.pushFrame(FRAME_W)
    local tall = Screen.portrait
    local pitch = tall and 5 or 6
    local titleW = Dot.width(cfg.title, pitch)
    Dot.drawCentered(cfg.title, W / 2, 28, pitch, Ui.C.ink, Ui.C.ghost)
    if not tall then drawDecor(titleW) end
    Ui.text(cfg.tagline, tall and (W / 2 - FRAME_W / 2) or 0, tall and 76 or 90, Ui.C.mid, Fonts.tiny,
      "center", tall and FRAME_W or W)

    love.graphics.setColor(Ui.C.accent)
    love.graphics.rectangle("fill", listX - 4, cursorY - 4, LIST_W, math.max(22, ROW_H - 6), 3)
    for i, item in ipairs(items) do
      local y = LIST_Y + (i - 1) * ROW_H
      local active = (i == selected)
      local main = active and Ui.C.white or Ui.C.ink
      local soft = active and Ui.C.white or Ui.C.mid
      Ui.text(string.format("%02d", i), listX + 8, y, soft, Fonts.small)
      Ui.text(item.tag, listX + 52, y, main, Fonts.small)
      Ui.text(item.text, listX + 120, y, soft, Fonts.small)
    end

    local y = chipY
    if cfg.modes then
      local widths, total = {}, 0
      for i, name in ipairs(cfg.modes) do
        widths[i] = Fonts.width(Fonts.tiny, name) + 16
        total = total + widths[i] + 8
      end
      local x = W / 2 - total / 2
      Ui.text(cfg.modeLabel or "MODE", x - 48, y + 2, Ui.C.mid, Fonts.tiny, "right", 44)
      chipBoxes = {}
      for i, name in ipairs(cfg.modes) do
        Ui.chip(name, x, y, i == cfg.mode)
        chipBoxes[i] = { x = x, w = widths[i] }
        x = x + widths[i] + 8
      end
      if not Platform.touch then Ui.text("← →", x + 6, y + 2, Ui.C.mid, Fonts.tiny) end
      y = y + 36
    end
    local a, b = cfg.stats(cfg.mode)
    Ui.text(a, 0, y, Ui.C.ink, Fonts.small, "center", W)
    if b then Ui.text(b, 0, y + 24, Ui.C.mid, Fonts.tiny, "center", W) end
    Arrange.pop()

    local knobs = { { selected / #items, "ink", "SEL", string.format("%02d", selected) } }
    if cfg.modes then
      knobs[#knobs + 1] = { (cfg.mode - 1) / math.max(1, #cfg.modes - 1), "mid", cfg.modeLabel or "MODE",
        cfg.modes[cfg.mode]:sub(1, 4) }
    end
    knobs[#knobs + 1] = cfg.knob(cfg.mode)
    knobs[#knobs + 1] = Ui.volumeKnob()
    local keys = { { "↑/↓", "SELECT" } }
    if cfg.modes then keys[#keys + 1] = { "←/→", cfg.modeLabel or "MODE" } end
    keys[#keys + 1] = { "ENTER", "OK" }
    keys[#keys + 1] = { "ESC", "BACK" }
    Ui.footer(knobs, keys, cfg.modes and { { "TAP", "SELECT" }, { "TAP PILL", "MODE" } } or { { "TAP", "SELECT" } })
  end

  function S.keypressed(key)
    if Ui.volumeKey(key) then return end
    if key == "up" or key == "w" then
      selected = (selected - 2) % #items + 1
      Sfx.play("move")
    elseif key == "down" or key == "s" then
      selected = selected % #items + 1
      Sfx.play("move")
    elseif key == "left" or key == "a" then
      setMode(cfg.mode - 1)
    elseif key == "right" or key == "d" then
      setMode(cfg.mode + 1)
    elseif key == "return" or key == "kpenter" or key == "space" then
      choose(selected)
    elseif tonumber(key) and items[tonumber(key)] then
      selected = tonumber(key)
      choose(selected)
    elseif key == "escape" then
      choose(#items)
    end
  end

  function S.mousepressed(x, y, button, istouch)
    if button ~= 1 then return end
    local lx, ly = Arrange.toFrame(FRAME_W, x, y)
    if cfg.modes and ly >= chipY - 6 and ly <= chipY + 24 then
      for i, b in ipairs(chipBoxes) do
        if lx >= b.x - 3 and lx <= b.x + b.w + 3 then setMode(i) return end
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
  PhoneMenu.attach(S, {
    title = cfg.title, tagline = cfg.tagline, items = items, choose = choose,
    modes = cfg.modes, mode = function() return cfg.mode end, setMode = setMode,
    cells = function() return cfg.cells(cfg.mode) end,
    saved = cfg.saved,
    artW = 180, artH = 72,
    art = function()
      if cfg.art then
        cfg.art(-48, 0, 1)
        cfg.art(48, 0, 2)
        return
      end
      -- le quattro carte dei due lati, in un ventaglio solo
      local hand = {}
      for side = 1, 2 do
        for _, c in ipairs(cfg.decor[side]) do hand[#hand + 1] = c end
      end
      Cards.fan(hand)
    end,
  })

  return S
end

return M
