-- =========================================================
-- Stato: GAMEOVER
-- Scopo: mostrare il vincitore e proporre una nuova partita.
-- Riceve in params: winner (1 o 2), mode, score1, score2.
-- =========================================================

local Registry     = require("registry")
local StateManager = require("state_manager")
local Settings     = require("settings")
local Fonts        = require("fonts")

local M = {}

local result = nil
local demoTimer = 0

function M.enter(previousState, params)
  result = params
  demoTimer = 0
  print(string.format("Game over: vince il giocatore %d (%d - %d)",
    params.winner, params.score1, params.score2))
end

function M.update(dt)
  -- In modalità demo si ricomincia da soli dopo 2 secondi
  if result.mode == "demo" then
    demoTimer = demoTimer + dt
    if demoTimer > 2 then
      StateManager.switch(Registry.play, { mode = "demo" })
    end
  end
end

local function centered(text, font, y)
  love.graphics.setFont(font)
  love.graphics.printf(text, 0, y, Settings.WIDTH, "center")
end

function M.draw()
  local title
  if result.mode == "cpu" then
    title = (result.winner == 1) and "HAI VINTO!" or "HA VINTO IL COMPUTER"
  else
    title = "VINCE IL GIOCATORE " .. result.winner
  end

  love.graphics.setColor(1, 1, 1)
  centered(title, Fonts.large, 140)
  centered(result.score1 .. "  -  " .. result.score2, Fonts.medium, 260)
  centered("Invio  -  Rigioca", Fonts.medium, 340)
  centered("Esc  -  Menu", Fonts.medium, 390)
end

function M.keypressed(key)
  if key == "return" or key == "kpenter" then
    StateManager.switch(Registry.play, { mode = result.mode })
  elseif key == "escape" then
    StateManager.switch(Registry.menu)
  end
end

return M
