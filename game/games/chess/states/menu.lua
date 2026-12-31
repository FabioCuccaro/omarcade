-- =========================================================
-- Stato: MENU di Chess (il menu comune, core/cardmenu.lua)
-- GO ON riprende la partita lasciata a metà; le pillole VIEW dicono
-- come si guarda la scacchiera in due (settings.lua, S.VIEWS).
-- =========================================================
local Registry     = require("games.chess.registry")
local StateManager = require("core.state_manager")
local CardMenu     = require("core.cardmenu")
local Pieces       = require("core.chesspieces")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Scores       = require("games.chess.scores")
local S            = require("games.chess.settings")

local names = {}
for i, v in ipairs(S.VIEWS) do names[i] = v.name end

local saved
local items = {
  { id = "2p",       tag = "2P",    text = "A new game for two, taking turns" },
  { id = "continue", tag = "GO ON", text = "" },
  { id = "demo",     tag = "DEMO",  text = "Four famous games, move by move" },
  { id = "rules",    tag = "RULES", text = "How to play · draws · keys" },
  { id = "back",     tag = "BACK",  text = "Back to the game collection" },
}

local cfg
cfg = {
  title = "CHESS",
  tagline = "TWO PLAYERS, ONE BOARD · CHECKMATE THE KING",
  portrait = true,
  items = items,
  modes = names, mode = 1, modeLabel = "VIEW",
  enter = function()
    cfg.mode = Scores.best.view
    saved = Scores.loadRun()
    items[2].text = saved and string.format("Move %d, %s to play", math.floor(#saved.list / 2) + 1,
      saved.pos.turn == "w" and "White" or "Black") or "No game in progress"
  end,
  -- (due pezzi per lato: i Bianchi a sinistra, i Neri a destra)
  art = function(cx, cy, side)
    Pieces.draw(side == 1 and "Q" or "k", cx - 19, cy, 46)
    Pieces.draw(side == 1 and "K" or "q", cx + 19, cy, 46)
  end,
  stats = function(mode)
    local b = Scores.best
    return string.format("WHITE WON %02d   BLACK WON %02d   DRAWN %02d", b.white, b.black, b.draws), S.VIEWS[mode].toast
  end,
  cells = function()
    local b = Scores.best
    return { { "WHITE WON", b.white }, { "BLACK WON", b.black }, { "DRAWN", b.draws } }
  end,
  saved = function() return saved end,
  knob = function()
    local b = Scores.best
    local n = b.white + b.black + b.draws
    return { math.min(1, n / 50), "white", "GAMES", string.format("%02d", n) }
  end,
  choose = function(id, mode)
    if id == "continue" and not saved then
      Sfx.play("ch_nope")
      Ui.toast("NO GAME IN PROGRESS")
      return
    end
    if id ~= "demo" and mode ~= Scores.best.view then Scores.set("view", mode) end
    if id == "continue" then
      StateManager.switch(Registry.play, { mode = "2p", saved = saved })
    else
      StateManager.switch(Registry.play, { mode = id })
    end
  end,
}

return CardMenu.new(cfg)
