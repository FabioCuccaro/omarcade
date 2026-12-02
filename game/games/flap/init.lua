-- =========================================================
-- games/flap/init.lua – la "scheda" di Flap
-- Un solo tasto (o un tocco): il punto batte le ali e passa
-- in mezzo alle porte. Stessi campi di ogni gioco:
--   id, title, info, load(), start(opts), icon(x, y, w, h)
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.flap.registry")
local Scores       = require("games.flap.scores")
local S            = require("games.flap.settings")

local Game = {
  id    = "flap",
  title = "FLAP",
  info  = "ONE BUTTON · 1P",
  category = "arcade",
  -- Le regole (schermata RULES, vedi core/rules.lua)
  rules = {
    { "GOAL",
      "Fly through the gaps between pillars.",
      "Touching a pillar or the floor ends it.",
    },
    { "KEYS",
      "SPACE, ↑ or ENTER flap · P pause",
      "R new game · ESC menu",
    },
    { "TOUCH",
      "Tap anywhere on the display to flap",
    },
    { "SCORE",
      "One point per pillar passed.",
      "It gets faster as the score grows.",
    },
  },
}

function Game.load()
  Registry.menu = require("games.flap.states.menu")
  Registry.play = require("games.flap.states.play")
  Scores.load()

  -- Suoni (prefisso f_, i nomi di Sfx sono comuni a tutti i giochi)
  --   f_flap   battito: una sinusoide corta che "sale"
  --   f_score  porta passata: il gioco alza il pitch sulla pentatonica
  --   f_hit    urto: una quadra grave;  f_ground  a terra: un tonfo
  Sfx.define("f_flap",   Sfx.pluck(660, 0.06, Sfx.sine, -0.6),   660, "sine")
  Sfx.define("f_score",  Sfx.pluck(784, 0.12, Sfx.tri, 0.1),     784, "tri")
  Sfx.define("f_hit",    Sfx.pluck(110, 0.35, Sfx.square, 1.2),  110, "square")
  Sfx.define("f_ground", Sfx.click(0.08),                        200, "noise")
  Sfx.define("f_record", Sfx.bell(1047, 0.8),                    1047, "fm")
end

-- ---------------------------------------------------------
-- opts dai test automatici:
--   { demo = true } | { screen = "play" | "pause" | "gameover" }
-- ---------------------------------------------------------
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "play" or opts.screen == "pause" or opts.screen == "gameover" then
    StateManager.switch(Registry.play, { mode = "play", speed = S.DEFAULT_SPEED, preview = opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- ---------------------------------------------------------
-- Disegno del punto che vola, comune a icona, menu e partita:
-- un quadratino arancione che si inclina con la velocità, e un
-- occhio scuro. (x, y) = centro, r = mezzo lato
-- ---------------------------------------------------------
function Game.drawBird(x, y, r, tilt)
  love.graphics.push()
  love.graphics.translate(x, y)
  love.graphics.rotate(tilt or 0)
  love.graphics.setColor(Ui.C.accent)
  love.graphics.rectangle("fill", -r, -r, 2 * r, 2 * r, math.max(1, r * 0.35))
  love.graphics.setColor(Ui.C.ink)
  local e = math.max(1.5, r * 0.32)
  love.graphics.rectangle("fill", r * 0.25, -r * 0.55, e, e)
  love.graphics.pop()
end

-- Una colonna di porta: grigia, a punti, con il bordo scuro sul varco
--   x, y, w, h = rettangolo; lipTop = true se il bordo è in alto
function Game.drawPillar(x, y, w, h, lipTop)
  if h <= 0 then return end
  love.graphics.setColor(Ui.C.square)
  love.graphics.rectangle("fill", x, y, w, h)
  love.graphics.setColor(Ui.C.squareDot)
  local x0 = x + 4 + ((-x) % 6)
  local y0 = lipTop and y + 8 or y + 3
  local y1 = lipTop and y + h - 3 or y + h - 8
  for py = y0, y1, 6 do
    for px = x + 4, x + w - 4, 6 do love.graphics.rectangle("fill", px, py, 2, 2) end
  end
  local _ = x0
  love.graphics.setColor(Ui.C.ink)
  local lip = math.min(5, h)
  love.graphics.rectangle("fill", x - 2, lipTop and y or (y + h - lip), w + 4, lip)
end

-- ---------------------------------------------------------
-- Icona: una porta che scorre e il punto che la passa saltellando
-- ---------------------------------------------------------
function Game.icon(x, y, w, h)
  local s = math.min(w, h) / 100
  local cx, cy = x + w / 2, y + h / 2
  local t = Ui.time % 2.2
  local gx = cx + 40 * s - (t / 2.2) * 90 * s
  local gw, gap = 16 * s, 40 * s
  local top, bottom = cy - 42 * s, cy + 42 * s
  Game.drawPillar(gx, top, gw, (cy - gap / 2) - top, false)
  Game.drawPillar(gx, cy + gap / 2, gw, bottom - (cy + gap / 2), true)
  -- il punto: una piccola parabola ogni 0.55 s
  local p = (Ui.time % 0.55) / 0.55
  local by = cy + 6 * s - math.sin(p * math.pi) * 14 * s
  Game.drawBird(cx - 18 * s, by, 6 * s, (p - 0.5) * 0.8)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("fill", cx - 45 * s, bottom + 2, 90 * s, 1)
end

return Game
