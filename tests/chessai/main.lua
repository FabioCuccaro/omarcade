-- =========================================================
-- tests/chessai – il computer degli scacchi (core/chessai.lua):
-- trova i matti, non regala la donna, gioca solo mosse legali.
-- Avvio dalla cartella della repo:  love tests/chessai
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")

function love.load()
  local Chess = require("core.chess")
  local AI = require("core.chessai")
  local ok = true
  local function check(cond, msg) if not cond then ok = false; print("FAIL: " .. msg) end end
  local function best(fen, depth)
    local pos = Chess.parse(fen)
    local t = love.timer.getTime()
    local mv, d = AI.best(pos, { depth = depth, time = 5, noise = 0 })
    print(string.format("%-5s depth %2d  %.2fs  %s", Chess.uci(mv), d, love.timer.getTime() - t, fen))
    return Chess.uci(mv), pos
  end

  check(best("6k1/5ppp/8/8/8/8/5PPP/4R1K1 w - - 0 1", 3) == "e1e8", "matto in 1")
  check(best("r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4", 3) == "h5f7", "matto del barbiere")
  check(best("4k3/8/8/3q4/8/8/3R4/3K4 w - - 0 1", 3) == "d2d5", "prende la donna")
  -- la donna non deve prendere un pedone difeso
  check(best("4k3/8/2p5/3p4/8/8/3Q4/4K3 w - - 0 1", 3) ~= "d2d5", "regala la donna")
  best(Chess.START)     -- quanto in fondo arriva in apertura

  -- una partita intera, computer contro computer: sempre legale e finisce
  local Logic = require("games.chess.logic")
  local g = Logic.new()
  local seen, plies = {}, 0
  while not g.result and plies < 60 do
    seen[AI.hash(g.pos)] = true
    local mv = AI.best(g.pos, { depth = 2, time = 0.3, seen = seen })
    local legal = false
    for _, m in ipairs(g.legal) do
      if m.from == mv.from and m.to == mv.to and m.promo == mv.promo then Logic.play(g, m); legal = true break end
    end
    check(legal, "mossa illegale " .. Chess.uci(mv))
    if not legal then break end
    plies = plies + 1
  end
  print("partita: " .. plies .. " mezze mosse" .. (g.result and ", " .. g.result.reason or ""))
  print(ok and "CHESSAI OK" or "CHESSAI FAIL")
  love.event.quit(ok and 0 or 1)
end
