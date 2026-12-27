-- =========================================================
-- games/gambit/run.lua – la corsa di Gambit Run, SENZA love.*
--
-- La corsa è una macchina a stati:
--   wait   il primo problema: niente si muove finché non tocchi
--   think  l'ostacolo si avvicina (dist da 1 a 0) mentre pensi
--   wrong  mossa sbagliata: si vede perché, poi il pezzo torna indietro
--   solve  mossa giusta: scatto fino all'ostacolo e superamento
--   crash  tempo finito (o vite finite): si vede la mossa giusta
--   over   partita finita
--
-- Il disegno non decide nulla: legge i campi e gli EVENTI di ogni passo:
--   { "puzzle" } { "select", casella } { "move", from, to, pezzo, preso }
--   { "retake", from, to, pezzo } { "solved", punti, swift } { "slip", motivo }
--   { "reset" } { "crash" } { "pass" } { "rise" } { "area", n } { "over" }
-- =========================================================

local S     = require("games.gambit.settings")
local Logic = require("games.gambit.logic")

local M = {}

local NAMES = { p = "pawn", r = "rook", n = "knight", b = "bishop", q = "queen", k = "king" }

local function emit(r, ...) r.events[#r.events + 1] = { ... } end

local function shuffled(count, rnd)
  local bag = {}
  for i = 1, count do bag[i] = i end
  for i = count, 2, -1 do
    local j = rnd(i)
    bag[i], bag[j] = bag[j], bag[i]
  end
  return bag
end

local function autoSelect(r)
  local own = Logic.own(r.board)
  r.sel = #own == 1 and own[1] or nil
end

-- Il problema dopo: tipo già deciso, posizione cercata a piccole dosi
local PREPARE_TRIES = 8
local function prepare(r)
  local a = r.ahead
  if a and not a.puzzle and a.kind ~= "mate" then
    a.puzzle = Logic.generate(a.kind, a.level, r.rnd, PREPARE_TRIES)
  end
end

local function nextPuzzle(r)
  local a = r.ahead or {}
  local kind = a.kind or Logic.pickKind(r.level, S.AREA, r.rnd)
  local p = a.puzzle
  if kind == "mate" then
    if #r.bag == 0 then r.bag = shuffled(#Logic.MATES, r.rnd) end
    p = Logic.mateBoard(Logic.MATES[table.remove(r.bag)], r.rnd(2) == 1)
  elseif not p then
    p = Logic.generate(kind, r.level, r.rnd)
  end
  r.ahead = { level = r.level + 1, kind = Logic.pickKind(r.level + 1, S.AREA, r.rnd) }
  r.puzzle, r.board = p, Logic.copy(p.board)
  r.dist, r.t = 1, 0
  r.total = S.thinkTime(kind, r.level)
  r.phase = r.started and "think" or "wait"
  r.missed = false
  local area = math.floor(r.level / S.AREA) + 1
  if area ~= r.area then
    r.area = area
    emit(r, "area", area)
  end
  autoSelect(r)
  r.demoT = S.DEMO_THINK[1] + (S.DEMO_THINK[2] - S.DEMO_THINK[1]) * r.rnd(100) / 100
  emit(r, "puzzle")
end

--   mode = "rush" | "calm";  rnd(k) = intero da 1 a k
function M.new(mode, rnd)
  local r = {
    mode = mode, calm = mode == "calm", rnd = rnd,
    lives = S.LIVES, points = 0, level = 0, passed = 0, streak = 0, bestStreak = 0,
    area = 1, bag = {}, events = {}, started = false,
  }
  nextPuzzle(r)
  return r
end

function M.legal(r)
  if not r.sel or (r.phase ~= "think" and r.phase ~= "wait") then return {} end
  return Logic.moves(r.board, r.puzzle.n, r.sel)
end

-- Perché la mossa from->to non va
local function reason(r, from, to)
  local p = r.puzzle
  if p.kind == "mate" then return "Not checkmate" end
  local k = Logic.taker(r.board, p.n, from, to)
  if k then return "The " .. NAMES[r.board[k]] .. " takes you back", k end
  return "Nothing captured there"
end

local function dashTime(d) return S.DASH_MIN + S.DASH_SPAN * d end

local function crash(r)
  r.lives = math.max(0, r.lives - 1)
  r.streak = 0
  r.phase, r.t = "crash", 0
  r.board = Logic.copy(r.puzzle.board)
  r.sel = nil
  r.up = false
  emit(r, "reset")
  emit(r, "crash")
end

-- ---------------------------------------------------------
-- Un tocco sulla casella i: sceglie un pezzo o fa la mossa.
-- ---------------------------------------------------------
function M.tap(r, i)
  if r.phase == "wait" then
    r.started, r.phase = true, "think"
  end
  if r.phase ~= "think" then return end
  if Logic.mine(r.board[i]) then
    r.sel = i
    emit(r, "select", i)
    return
  end
  if not r.sel or not Logic.has(M.legal(r), i) then return end

  local p, from = r.puzzle, r.sel
  local piece, taken = r.board[from], r.board[i]
  r.sel = nil
  if from == p.from and i == p.to then
    if p.kind == "mate" and piece == "P" and Logic.rowCol(i, p.n) == 0 then piece = "Q" end
    r.board[i], r.board[from] = piece, ""
    r.streak = r.streak + 1
    r.bestStreak = math.max(r.bestStreak, r.streak)
    local swift = not r.calm and r.dist >= S.SWIFT_AT
    local gain = (S.POINTS[p.kind] + (swift and S.SWIFT or 0)) * math.min(S.MAX_STREAK, r.streak)
    r.points = r.points + gain
    r.dash0, r.dashT = r.dist, dashTime(r.dist)
    r.phase, r.t, r.done = "solve", 0, false
    emit(r, "move", from, i, piece, taken)
    emit(r, "solved", gain, swift)
  else
    local why, k = reason(r, from, i)
    r.board[i], r.board[from] = piece, ""
    emit(r, "move", from, i, piece, taken)
    if k then
      emit(r, "retake", k, i, r.board[k])
      r.board[i], r.board[k] = r.board[k], ""
    end
    r.streak = 0
    r.missed = true
    if r.calm then r.lives = r.lives - 1 end
    r.phase, r.t = "wrong", 0
    r.slip0 = r.dist
    emit(r, "slip", why)
  end
end

-- ---------------------------------------------------------
-- Un passo. Restituisce gli eventi (anche quelli dei tocchi).
-- ---------------------------------------------------------
function M.update(r, dt)
  r.t = r.t + dt
  prepare(r)
  if r.phase == "think" then
    if r.calm then
      r.dist = math.max(S.CALM_STOP, r.dist - dt / S.CALM_WALK)
    else
      r.dist = r.dist - dt / r.total
      if r.dist <= 0 then
        r.dist = 0
        crash(r)
      end
    end
  elseif r.phase == "wrong" then
    if not r.calm then
      local k = math.min(1, r.t / 0.5)
      r.dist = math.max(0.02, r.slip0 - S.SLIP * k)
    end
    if r.t >= S.WRONG_TIME then
      if r.lives <= 0 then
        r.lives = 1        -- crash() toglie l'ultima
        crash(r)
      else
        r.board = Logic.copy(r.puzzle.board)
        r.phase, r.t = "think", 0
        autoSelect(r)
        emit(r, "reset")
      end
    end
  elseif r.phase == "solve" then
    if r.t < r.dashT then
      r.dist = r.dash0 * (1 - r.t / r.dashT)
    else
      if not r.done then
        r.done = true
        r.passed = r.passed + 1
        emit(r, "pass")
      end
      r.dist = -(r.t - r.dashT) * S.PASS_SPEED
      if r.t >= r.dashT + S.PASS_TIME then
        r.level = r.level + 1
        nextPuzzle(r)
      end
    end
  elseif r.phase == "crash" then
    if r.t >= S.CRASH_TIME and r.lives <= 0 then
      r.phase, r.t = "over", 0
      emit(r, "over")
    elseif r.t >= S.CRASH_TIME and not r.up then
      r.up = true
      emit(r, "rise")
    elseif r.t >= S.CRASH_TIME + S.RISE_TIME then
      r.level = r.level + 1
      nextPuzzle(r)
    end
  end
  local ev = r.events
  r.events = {}
  return ev
end

-- Solo per screenshot e test: un problema nuovo per il livello scritto in r.level
function M.skip(r) nextPuzzle(r) end

-- Il computer che gioca: aspetta un po', poi quasi sempre indovina
function M.demo(r, dt)
  if r.phase ~= "think" and r.phase ~= "wait" then return end
  r.demoT = r.demoT - dt
  if r.demoT > 0 then return end
  local p = r.puzzle
  if r.sel ~= p.from then
    M.tap(r, p.from)
    r.demoT = 0.45
    return
  end
  if not r.missed and r.rnd(100) <= S.DEMO_SLIP * 100 then
    for _, j in ipairs(M.legal(r)) do
      if j ~= p.to then
        r.demoT = 0.9
        M.tap(r, j)
        return
      end
    end
  end
  M.tap(r, p.to)
end

return M
