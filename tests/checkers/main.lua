-- =========================================================
-- tests/checkers – prova automatica delle regole di Checkers
-- (games/checkers/logic.lua) e del cervello (core/minimax.lua).
-- Avvio dalla cartella della repo:  love tests/checkers
-- =========================================================
package.path = "./game/?.lua;" .. package.path
io.stdout:setvbuf("no")
local Logic = require("games.checkers.logic")
local Board = require("core.board")
local S     = require("games.checkers.settings")

local D, L = Logic.DARK, Logic.LIGHT

-- Una posizione da una "mappa" di 8 righe:
--   . vuota  d pedina nera  D dama nera  l pedina bianca  L dama bianca
local function position(rows, turn)
  local b = Board.new(8, 8)
  local V = { d = 1, D = 2, l = -1, L = -2 }
  for r, line in ipairs(rows) do
    for c = 1, 8 do
      local ch = line:sub(c, c)
      if V[ch] then b.cells[(r - 1) * 8 + c] = V[ch] end
    end
  end
  return { board = b, turn = turn or D, quiet = 0, ply = 0 }
end

local function sq(name)       -- "a1" -> numero della casella
  local c = name:byte(1) - 96
  local r = 9 - tonumber(name:sub(2))
  return (r - 1) * 8 + c
end

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) else print("ok   " .. msg) end
  end

  -- 1. Posizione iniziale
  local g = Logic.newGame()
  check(Logic.count(g.board, D) == 12 and Logic.count(g.board, L) == 12, "12 pieces each")
  check(g.board.cells[sq("a1")] == 1 and g.board.cells[sq("h8")] == -1, "a1 dark, h8 light")
  check(Board.isDark(g.board, sq("a1")) and not Board.isDark(g.board, sq("b1")), "a1 is a dark square")
  local moves, jumps = Logic.moves(g)
  check(#moves == 7 and not jumps, "7 opening moves for dark")

  -- 2. Cattura obbligatoria: se si può mangiare, le mosse semplici non valgono
  local p = position({
    "........",
    "........",
    "........",
    "........",
    "...l....",
    "..d.....",
    "........",
    "d.......",
  })
  moves, jumps = Logic.moves(p)
  check(jumps and #moves == 1, "capture is mandatory (only 1 legal move)")
  check(moves[1].from == sq("c3") and moves[1].path[1] == sq("e5") and moves[1].caps[1] == sq("d4"),
    "c3 x e5 captures d4")
  local after = Logic.play(p, moves[1])
  check(after.board.cells[sq("d4")] == nil and after.board.cells[sq("e5")] == 1, "captured piece removed")
  check(after.turn == L and after.quiet == 0, "turn passes, quiet counter reset")

  -- 3. Presa multipla: deve continuare fino in fondo
  p = position({
    "........",
    "........",
    "...l....",
    "........",
    "...l....",
    "..d.....",
    "........",
    "........",
  })
  moves = Logic.moves(p)
  check(#moves == 1 and #moves[1].caps == 2 and moves[1].path[2] == sq("c7"), "double jump c3-e5-c7")

  -- 4. Due catene possibili: il giocatore sceglie (anche quella corta, è legale)
  p = position({
    "........",
    "........",
    ".l......",
    "........",
    ".l.l....",
    "..d.....",
    "........",
    "........",
  })
  moves = Logic.moves(p)
  local lengths = {}
  for _, m in ipairs(moves) do lengths[#lengths + 1] = #m.caps end
  table.sort(lengths)
  check(#moves == 2 and lengths[1] == 1 and lengths[2] == 2, "two capture chains to choose from")

  -- 5. Promozione: arrivare in fondo fa dama e chiude la mossa
  p = position({
    "........",
    "..l.l...",
    ".d......",
    "........",
    "........",
    "........",
    "........",
    "........",
  })
  moves = Logic.moves(p)
  check(#moves == 1 and #moves[1].caps == 1 and moves[1].path[1] == sq("d8"), "jump into king row stops there")
  after = Logic.play(p, moves[1])
  check(after.board.cells[sq("d8")] == 2 and after.crowned, "man is crowned king")

  -- 6. La dama va anche indietro, la pedina no
  p = position({
    "........",
    "........",
    "........",
    "...D....",
    "........",
    "........",
    "........",
    "........",
  })
  check(#Logic.moves(p) == 4, "king moves in 4 directions")
  p = position({
    "........",
    "........",
    "........",
    "...d....",
    "........",
    "........",
    "........",
    "........",
  })
  check(#Logic.moves(p) == 2, "man moves forward only")

  -- 7. Fine partita: chi non può muovere perde
  p = position({
    "........",
    "........",
    "........",
    "........",
    "........",
    "l.......",
    ".d......",
    "d.......",
  }, D)
  p.board.cells[sq("c3")] = -1        -- b2 può mangiare c3 (atterra su d4)
  local w, why = Logic.result(p)
  check(w == nil, "dark b2 can still capture or move")
  local empty = position({ "........", "........", "........", "........",
                           "........", "........", "........", "l......." }, D)
  w, why = Logic.result(empty)
  check(w == L and why == "pieces", "no pieces left: light wins")
  local blocked = position({
    "........",
    "........",
    "........",
    "........",
    "........",
    "........",
    "l.l.....",
    ".d......",
  }, D)
  blocked.board.cells[sq("d3")] = -1   -- dietro c2: nessun salto possibile
  w, why = Logic.result(blocked)
  check(w == L and why == "blocked", "blocked: light wins")

  -- 8. Patta dopo tante mosse di sole dame
  p = position({ ".D......", "........", "........", "........",
                 "........", "........", "........", "L......." }, D)
  local quiet = Logic.play(p, Logic.moves(p)[1])
  check(quiet.quiet == 1, "a king move counts as quiet")
  quiet.quiet = S.DRAW_PLIES
  w, why = Logic.result(quiet)
  check(w == 0 and why == "quiet", "draw after " .. S.DRAW_PLIES .. " quiet plies")

  -- 9. Il computer vede una presa doppia e non regala pezzi
  p = position({
    "........",
    "........",
    "...l....",
    "........",
    "...l....",
    "..d.....",
    ".......d",
    "........",
  })
  local mv = Logic.cpuMove(p, S.LEVELS[3], love.math.random)
  check(#mv.caps == 2, "HARD takes the double jump")
  p = position({
    "........",
    "........",
    "........",
    "........",
    "........",
    "..l.....",
    "........",
    "d...d...",
  })
  -- a1-b2 si fa mangiare (c3xa1), e1-d2 / e1-f2 no
  mv = Logic.cpuMove(p, S.LEVELS[2], function() return 0.5 end)
  check(mv.from == sq("e1"), "MEDIUM does not hang a piece")
  mv = Logic.cpuMove(p, S.LEVELS[2], function() return 0 end)
  check(mv.from == sq("a1") and mv.path[1] == sq("b2"), "MEDIUM can blunder")

  -- 10. Partite intere: i livelli più forti battono quelli deboli
  local function match(lvDark, lvLight, maxPlies)
    local s = Logic.newGame()
    for _ = 1, maxPlies do
      local moves_ = Logic.moves(s)
      local winner = Logic.result(s, moves_)
      if winner then return winner end
      local lv = s.turn == D and lvDark or lvLight
      s = Logic.play(s, Logic.cpuMove(s, lv, love.math.random))
    end
    return 0
  end
  local RANDOM = { depth = 1, blunder = 1 }
  local score = { win = 0, draw = 0, loss = 0 }
  for k = 1, 10 do
    local hardDark = (k % 2 == 1)
    local w_ = hardDark and match(S.LEVELS[2], RANDOM, 300) or match(RANDOM, S.LEVELS[2], 300)
    local mine = hardDark and D or L
    if w_ == mine then score.win = score.win + 1 elseif w_ == 0 then score.draw = score.draw + 1
    else score.loss = score.loss + 1 end
  end
  print(string.format("MEDIUM vs random: %d W  %d D  %d L", score.win, score.draw, score.loss))
  check(score.loss == 0 and score.win >= 8, "MEDIUM beats random play")

  score = { win = 0, draw = 0, loss = 0 }
  for k = 1, 6 do
    local hardDark = (k % 2 == 1)
    local w_ = hardDark and match(S.LEVELS[3], S.LEVELS[1], 300) or match(S.LEVELS[1], S.LEVELS[3], 300)
    local mine = hardDark and D or L
    if w_ == mine then score.win = score.win + 1 elseif w_ == 0 then score.draw = score.draw + 1
    else score.loss = score.loss + 1 end
  end
  print(string.format("HARD vs EASY: %d W  %d D  %d L", score.win, score.draw, score.loss))
  check(score.loss == 0 and score.win >= 4, "HARD beats EASY")

  -- 11. Quanto pensa il computer (dalla posizione iniziale e a metà partita)
  for _, lv in ipairs(S.LEVELS) do
    local t0 = love.timer.getTime()
    local Minimax = require("core.minimax")
    local _, _, nodes = Minimax.best(Logic.rules, Logic.newGame(), { depth = lv.depth })
    print(string.format("%-6s depth %d: %6d positions, %4.0f ms", lv.name, lv.depth, nodes,
      (love.timer.getTime() - t0) * 1000))
  end

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
