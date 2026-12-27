-- =========================================================
-- Stato: MENU di Gambit Run
-- L'esploratore corre davanti al giaguaro mentre scegli; ogni tanto
-- cambia l'ora del giorno. RUSH e CALM sono due pulsanti grandi, con
-- il record; sotto: regole, demo, ritorno a OmArcade.
-- Alla prima apertura i disegni si preparano qui, un po' per volta.
-- =========================================================

local Registry     = require("games.gambit.registry")
local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local S            = require("games.gambit.settings")
local Run          = require("games.gambit.run")
local Scores       = require("games.gambit.scores")
local Kit          = require("games.gambit.art.kit")
local Style = require("games.gambit.art.style")
local Palette      = require("games.gambit.art.palette")
local Frame        = require("games.gambit.art.frame")
local Panel        = require("games.gambit.art.panel")
local Stage        = require("games.gambit.art.stage")
local Loader       = require("games.gambit.art.loader")
local Help         = require("games.gambit.art.help")
local g = love.graphics

local M = {}

M.portrait = true
M.table = true

local ITEMS = { "rush", "calm", "rules", "demo", "back" }
local stage, r, age, clock, area

function M.enter()
  print("Entered state: gambit menu")
  Loader.sync()
  -- una corsa finta, per lo sfondo: il giaguaro resta sempre dietro
  r = Run.new("calm", function(k) return love.math.random(k) end)
  r.phase, r.dist = "think", 0.62
  stage, age, clock, area = Stage.new(1), 0, 0, 1
  Panel.sel = nil
end

function M.leave()
  Kit.clip()
  Help.open = false
end

function M.update(dt)
  if not Loader.step() then return end
  age, clock = age + dt, clock + dt
  if clock > 11 then
    clock, area = 0, area % #Palette.HOURS + 1
    stage:setArea(area)
  end
  r.dist = 0.55 + 0.12 * math.sin(age * 0.6)
  stage:update(r, dt)
end

local function choose(id)
  if id == "rush" or id == "calm" then
    Sfx.play("select")
    StateManager.switch(Registry.play, { mode = id })
  elseif id == "demo" then
    Sfx.play("select")
    StateManager.switch(Registry.play, { mode = "rush", demo = true })
  elseif id == "rules" then
    Sfx.play("select")
    Help.open = true
  elseif id == "back" then
    Sfx.play("select", 0.5)
    StateManager.switch(require("core.registry").launcher)
  end
end

local function loading()
  local v = Kit.view()
  Kit.gradient(v.x, v.y, v.w, v.h, Kit.hex "1D3B40", Kit.hex "0A171C")
  local cx, cy = v.x + v.w / 2, v.y + v.h / 2
  Kit.text("Gambit Run", cx, cy - 20, "title", 52, Panel.CREAM, "center")
  Kit.set(Panel.CREAM, 0.14)
  g.rectangle("fill", cx - 110, cy + 32, 220, 6, 3)
  Kit.set(Panel.GOLD)
  g.rectangle("fill", cx - 110, cy + 32, 220 * Loader.progress(), 6, 3)
end

function M.draw()
  Ui.volumeRect, Ui.backRect, Ui.chipRects = nil, nil, {}
  if not Loader.ready then loading() return end
  local f = Frame.get()
  Panel.begin()
  local hour = stage:colors()
  local s, p = f.scene, f.panel
  stage:draw(r, s.x, s.y, s.w, s.h)
  Panel.back(hour, p.x, p.y, p.w, p.h, f.upright)

  -- il titolo, su due righe che si incastrano
  local cx = s.x + s.w / 2
  local size = math.min(74, s.w * 0.15)
  local ty = f.hud.y + size * 0.95
  Kit.glow(cx, ty + size * 0.3, size * 3.4, size * 1.6, Style.shade, 0.62)
  Kit.shadowText("Gambit", cx - size * 0.62, ty, "title", size, Panel.CREAM, "center")
  Kit.shadowText("Run", cx + size * 1.05, ty + size * 0.72, "title", size * 1.08, Panel.GOLD, "center")

  -- i pulsanti
  local b = f.board
  local x, w = f.cx - b.side / 2, b.side
  local top, bottom = p.y + 40, p.y + p.h - (f.view.y + f.view.h - f.view.sy - f.view.sh) - 24
  if not f.upright then top, bottom = f.view.sy + 34, f.view.sy + f.view.sh - 30 end
  local room = bottom - top
  local small = Kit.clamp(room * 0.13, 46, 62)
  local gap = Kit.clamp(room * 0.035, 10, 18)
  local big = Kit.clamp((room - 2 * small - 3 * gap) / 2, 74, 128)
  local y = top + (room - (2 * big + 2 * small + 3 * gap)) / 2
  for i, m in ipairs(S.MODES) do
    local st = Scores.stats[m.id]
    local name = m.name:sub(1, 1) .. m.name:sub(2):lower()
    Panel.button(m.id, x, y, w, big, name, { gold = i == 1, piece = i == 1 and "N" or "B", sub = m.text,
      size = math.min(34, big * 0.3), foot = st.played > 0 and string.format("Best %d  ·  %d dangers escaped", st.best, st.passed) or "Not played yet" })
    y = y + big + gap
  end
  local half = (w - gap) / 2
  Panel.button("rules", x, y, half, small, "How to play", { size = 22 })
  Panel.button("demo", x + half + gap, y, half, small, "Watch demo", { size = 22 })
  y = y + small + gap
  Panel.button("back", x, y, w, small, "Back to OmArcade", { size = 22 })
  if Help.open then Help.draw() end
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if Help.keypressed(key) then Sfx.play("move") return end
  if key == "escape" then choose("back") return end
  if not Loader.ready then return end
  local at = 0
  for i, id in ipairs(ITEMS) do if id == Panel.sel then at = i end end
  local d = ({ up = -1, w = -1, left = -1, a = -1, down = 1, s = 1, right = 1, d = 1 })[key]
  if d then
    Panel.sel = ITEMS[at == 0 and 1 or (at - 1 + d) % #ITEMS + 1]
    Sfx.play("move")
  elseif key == "return" or key == "kpenter" or key == "space" then
    choose(ITEMS[math.max(1, at)])
  end
end

function M.mousepressed(x, y, button)
  if button ~= 1 or not Loader.ready then return end
  if Help.mousepressed(x, y) then Sfx.play("move") return end
  local id = Panel.hit(x, y)
  if id then choose(id) end
end

return M
