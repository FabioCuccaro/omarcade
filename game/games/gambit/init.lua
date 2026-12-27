-- =========================================================
-- games/gambit/init.lua – la "scheda" di Gambit Run
-- Sopra un esploratore scappa nella giungla, sotto c'è un problema di
-- scacchi: la mossa giusta lo salva.
--
-- È un gioco a sé: grafica, font e pulsanti suoi (art/), a tutto
-- schermo, con i colori del tema scelto (art/style.lua). Dal kit di
-- OmArcade usa solo schermo, tema, suoni, salvataggi e stati, così si
-- può spostare.
-- =========================================================

local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.gambit.registry")
local Scores       = require("games.gambit.scores")

local Game = {
  id    = "gambit",
  title = "GAMBIT RUN",
  info  = "RUN + CHESS · 1P",
  category = "arcade",
  rules = {
    { "GOAL",
      "Run! Each danger behind you is a small",
      "chess problem. One move is right.",
      "Play it before the danger gets you.",
    },
    { "DANGERS",
      "Jaguar: capture the piece that no",
      "other piece protects.",
      "Boulder: go to the only safe square.",
      "Gate, every 5th: checkmate in one.",
    },
    { "MODES",
      "Rush: the fuse is your time.",
      "A wrong move burns part of it.",
      "Calm: no fuse, but a wrong move",
      "costs one of your 3 lives.",
    },
    { "CONTROLS",
      "Tap a piece, then a square, or drag it",
      "Keys: arrows + ENTER · P pause",
    },
    { "SCORE",
      "10 a danger · 30 a gate",
      "Swift answer +5",
      "Streak: up to x5 without a mistake",
    },
  },
}

function Game.load()
  Registry.menu = require("games.gambit.states.menu")
  Registry.play = require("games.gambit.states.play")
  Scores.load()

  -- Suoni (prefisso gr_)
  Sfx.define("gr_pick",   Sfx.pluck(587, 0.09, Sfx.tri, 0.3),             587, "tri")
  Sfx.define("gr_stone",  Sfx.pluck(196, 0.13, Sfx.tri, 1.6),             196, "tri")
  Sfx.define("gr_good",   Sfx.arp({ 587, 740, 880 }, 0.06, Sfx.tri),      740, "tri")
  Sfx.define("gr_mate",   Sfx.arp({ 440, 587, 740, 880, 1175 }, 0.08, Sfx.tri), 880, "tri")
  Sfx.define("gr_bad",    Sfx.pluck(139, 0.3, Sfx.square, 0.6),           139, "square")
  Sfx.define("gr_hit",    Sfx.pluck(65, 0.6, Sfx.tri, 2.4),               65,  "tri")
  Sfx.define("gr_leaves", Sfx.click(0.5),                                 900, "noise")
  Sfx.define("gr_jump",   Sfx.pluck(330, 0.28, Sfx.sine, -0.5),           330, "sine")
  Sfx.define("gr_gate",   Sfx.pluck(82, 0.5, Sfx.tri, 0.5),               82,  "tri")
  Sfx.define("gr_area",   Sfx.bell(440, 1.2),                             440, "fm")
  Sfx.define("gr_step",   Sfx.pluck(110, 0.045, Sfx.sine, 0.8),           110, "sine")
end

-- opts dai test: { demo = true } | { screen = "take" | "flee" | "mate" |
-- "dash" | "jump" | "gate" | "wrong" | "crash" | "night" | "pause" | "gameover" }
function Game.start(opts)
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "rush", demo = true })
  elseif opts.screen and opts.screen ~= "menu" then
    StateManager.switch(Registry.play, { mode = "rush", preview = opts.screen == "play" and "take" or opts.screen })
  else
    StateManager.switch(Registry.menu)
  end
end

-- Icona: un cavallo che salta sopra due file di scacchiera (nei colori
-- del tema, come tutte le cartucce)
local HORSE = { 19, -18, 20, -30, 19, -44, 15, -58, 8, -69, 3, -74, 1, -84, -5, -76, -11, -72, -17, -63, -23, -52, -29, -43, -30, -37,
  -26, -32, -20, -32, -15, -36, -9, -39, -3, -40, -6, -34, -13, -27, -18, -18 }
local triangles

function Game.icon(x, y, w, h)
  local g = love.graphics
  local k = math.min(w, h) / 80
  local t = Ui.time
  triangles = triangles or love.math.triangulate(HORSE)
  g.push()
  g.translate(x + w / 2 - 40 * k, y + h / 2 - 40 * k)
  g.scale(k)
  -- la scacchiera scorre
  local s, off = 12, (t * 16) % 24
  for row = 0, 1 do
    for col = -1, 7 do
      local cx = col * s - off + (row % 2) * s
      local a, b = math.max(2, cx), math.min(78, cx + s)
      if col % 2 == 0 and b > a then
        g.setColor(Ui.C.ink)
        g.rectangle("fill", a, 52 + row * s, b - a, s)
      end
    end
    for col = 7, 9 do
      local cx = col * s - off + (row % 2) * s
      local a, b = math.max(2, cx), math.min(78, cx + s)
      if col % 2 == 0 and b > a then g.rectangle("fill", a, 52 + row * s, b - a, s) end
    end
  end
  g.setColor(Ui.C.line)
  g.rectangle("line", 2, 52, 76, 24)
  for i = 0, 2 do g.rectangle("fill", (i * 31 - t * 42) % 60 + 2, 14 + i * 11, 13, 2) end
  local hop = math.abs(math.sin(t * 5))
  g.translate(43, 52 - hop * 6)
  g.rotate(0.12 - hop * 0.16)
  g.scale(-0.56, 0.56)
  g.setColor(Ui.C.accent)
  for _, tri in ipairs(triangles) do g.polygon("fill", tri) end
  g.rectangle("fill", -22, -17, 44, 8, 2)
  g.rectangle("fill", -28, -8, 56, 8, 2)
  g.setColor(Ui.C.panel)
  g.circle("fill", -9, -57, 3)
  g.pop()
end

return Game
