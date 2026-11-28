-- =========================================================
-- Stato: GAMEOVER del Tris
-- Riceve in params: mode, level, winsX, winsO, draws.
-- =========================================================

local Registry     = require("games.tris.registry")
local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Arrange = require("core.arrange")
local Screen  = require("core.screen")
local Dot          = require("core.dotfont")
local S            = require("games.tris.settings")

local M = {}

-- Anche in verticale: il blocco centrale si sposta e si ingrandisce
-- nel display stretto (core/arrange.lua, pushFrame)
M.portrait = true
local FRAME_W = 480

local W, H = L.FIELD_W, L.FIELD_H

local result = nil
local timer = 0

-- Chi ha vinto la partita? "X", "O" oppure nil (pari)
local function winner()
  if result.winsX > result.winsO then return "X" end
  if result.winsO > result.winsX then return "O" end
  return nil
end

function M.enter(previousState, params)
  result = params
  timer = 0
  print(string.format("Tic Tac Toe finito: X %d - O %d (pari %d)", params.winsX, params.winsO, params.draws))
  if params.mode == "cpu" and winner() ~= "X" then
    Sfx.play("lose")
  else
    Sfx.play("win")
  end
end

function M.update(dt)
  timer = timer + dt
  if result.mode == "demo" and timer > 2.5 then
    StateManager.switch(Registry.play, { mode = "demo", level = result.level })
  end
end

function M.draw()
  local w = winner()
  local title
  if not w then
    title = "DRAW"
  elseif result.mode == "cpu" then
    title = (w == "X") and "YOU WIN!" or "CPU WINS"
  elseif result.mode == "2p" then
    title = (w == "X" and "P1" or "P2") .. " WINS"
  else
    title = w .. " WINS"
  end

  Ui.header("TIC TAC TOE", { { "END", true } }, "GAME OVER", false)
  Ui.panel()

  Arrange.pushFrame(FRAME_W)

  -- Il titolo si accende una lettera alla volta (come in Pong)
  local shown = math.min(#title, math.floor(timer * 18))
  Dot.drawCentered(title:sub(1, shown) .. string.rep(" ", #title - shown),
    W / 2, 70, Screen.portrait and 6 or 9, Ui.C.ink, Ui.C.ghost)

  local sx, so = string.format("%02d", result.winsX), string.format("%02d", result.winsO)
  local pitch = 7
  Dot.draw(sx, W / 2 - 40 - Dot.width(sx, pitch), 170, pitch, w == "X" and Ui.C.accent or Ui.C.ink, Ui.C.ghost)
  Dot.drawCentered("-", W / 2, 170, pitch, Ui.C.mid)
  Dot.draw(so, W / 2 + 40, 170, pitch, w == "O" and Ui.C.accent or Ui.C.ink, Ui.C.ghost)
  Ui.text(string.format("X  ·  DRAWS %02d  ·  O", result.draws),
    0, 230, Ui.C.mid, Fonts.tiny, "center", W)

  Ui.text("ENTER  PLAY AGAIN      ESC  MENU", 0, 280, Ui.C.mid, Fonts.small, "center", W)

  Arrange.pop()

  local need = math.floor(S.ROUNDS / 2) + 1
  Ui.footer(
    { { result.winsX / need, "ink", "X", sx },
      { result.winsO / need, "mid", "O", so },
      { result.draws / S.ROUNDS, "white", "DRAW", string.format("%02d", result.draws) },
      Ui.volumeKnob() },
    { { "ENTER", "REPLAY" }, { "-/+", "VOL" }, { "ESC", "MENU" } })
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "return" or key == "kpenter" or key == "space" then
    Sfx.play("select")
    StateManager.switch(Registry.play, { mode = result.mode, level = result.level })
  elseif key == "escape" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

function M.mousepressed(x, y, button)
  if button == 1 then M.keypressed("return") end
end

return M
