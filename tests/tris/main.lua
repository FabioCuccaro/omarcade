-- =========================================================
-- tests/tris – prova automatica delle regole del Tris (logic.lua)
-- Controlla che: due computer PRO pareggino sempre, il PRO non
-- perda mai contro mosse a caso, sappia vincere e bloccare.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/tris
-- Carichiamo logic.lua direttamente dalla cartella Arcade
-- (funziona perché il comando parte dalla cartella della repo).
package.path = "./Arcade/?.lua;" .. package.path
local Logic = require("games.tris.logic")
function love.load()
  local ok = true
  local function play(skillX, skillO)
    local b, turn = Logic.newBoard(), "X"
    while true do
      local skill = turn == "X" and skillX or skillO
      b[Logic.cpuMove(b, turn, skill, love.math.random)] = turn
      local w = Logic.winner(b)
      if w then return w end
      if Logic.isFull(b) then return "draw" end
      turn = Logic.other(turn)
    end
  end
  for i = 1, 20 do if play(1, 1) ~= "draw" then ok = false; print("PRO vs PRO not draw") end end
  local losses = 0
  for i = 1, 300 do if play(0, 1) == "X" then losses = losses + 1 end end
  for i = 1, 300 do if play(1, 0) == "O" then losses = losses + 1 end end
  print("PRO losses vs random:", losses)
  if losses > 0 then ok = false end
  -- blocca / vince subito
  local b = { "X", "X", nil, "O", "O" }
  local m = Logic.bestMoves(b, "O"); print("O wins at", m[1]); if m[1] ~= 6 then ok = false end
  b = { "X", "X", nil, nil, "O" }
  m = Logic.bestMoves(b, "O"); print("O blocks at", m[1]); if m[1] ~= 3 then ok = false end
  local t0 = love.timer.getTime(); Logic.bestMoves(Logic.newBoard(), "X")
  print(string.format("empty board: %.0f ms", (love.timer.getTime() - t0) * 1000))
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
