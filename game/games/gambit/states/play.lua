-- =========================================================
-- Stato: PLAY di Gambit Run
-- Riceve in params:
--   mode    = "rush" | "calm"
--   demo    = true: gioca il computer
--   preview = solo per gli screenshot (vedi preparePreview)
--
-- Comandi:
--   dito / mouse    tocca il pezzo e poi la casella, oppure trascinalo
--   tastiera        frecce + Invio
--   P, ESC o il tondo in alto     pausa
--
-- Lo schermo è tutto del gioco (art/frame.lua): niente barra né
-- manopole di OmArcade.
-- =========================================================

local Registry     = require("games.gambit.registry")
local StateManager = require("core.state_manager")
local Platform     = require("core.platform")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local S            = require("games.gambit.settings")
local Logic        = require("games.gambit.logic")
local Run          = require("games.gambit.run")
local Scores       = require("games.gambit.scores")
local Kit          = require("games.gambit.art.kit")
local Style = require("games.gambit.art.style")
local Frame        = require("games.gambit.art.frame")
local Panel        = require("games.gambit.art.panel")
local Stage        = require("games.gambit.art.stage")
local BoardView    = require("games.gambit.art.boardview")
local Loader       = require("games.gambit.art.loader")
local Help         = require("games.gambit.art.help")
local g = love.graphics

local M = {}

M.portrait = true
M.table = true

local ASK = {
  take = "Jaguar! Capture the piece nobody protects",
  flee = "Boulder! Reach the only safe square",
  mate = "Temple gate: checkmate in one move",
}
local WON = { take = "Clean capture", flee = "Safe", mate = "Checkmate" }

local mode, demo, preview, r, stage, board
local paused, frozen, message, cursor, drag, record, frame
local feet

local function random(k) return love.math.random(k) end

local function say(text, tone) message = { text = text, tone = tone, t = 0 } end

local function newRun()
  r = Run.new(mode, random)
  stage, board = Stage.new(1), BoardView.new()
  paused, cursor, drag, record, feet = false, nil, nil, false, 0
  message = { text = "", t = 0 }
end

local function ask()
  local text = ASK[r.puzzle.kind]
  if r.phase == "wait" and not demo then text = "Capture the piece nobody protects" end
  say(text)
end

local function handle(events)
  for _, e in ipairs(events) do
    local kind = e[1]
    stage:event(e, r)
    board:event(e, r)
    if kind == "puzzle" then
      ask()
      cursor = cursor and math.ceil(r.puzzle.n * r.puzzle.n / 2)
    elseif kind == "select" then
      Sfx.play("gr_pick")
    elseif kind == "move" then
      Sfx.play("gr_stone")
    elseif kind == "solved" then
      Sfx.play(r.puzzle.kind == "mate" and "gr_mate" or "gr_good", 1 + 0.06 * (math.min(S.MAX_STREAK, r.streak) - 1))
      say(WON[r.puzzle.kind] .. (e[3] and " and swift!" or "!"), "good")
      Platform.buzz(0.02)
    elseif kind == "pass" then
      Sfx.play(({ take = "gr_leaves", flee = "gr_jump", mate = "gr_gate" })[r.puzzle.kind])
    elseif kind == "slip" then
      Sfx.play("gr_bad")
      Platform.buzz(0.05)
      say(e[2] .. (r.calm and ": you lose a life" or ": it gains on you"), "bad")
    elseif kind == "crash" then
      Sfx.play("gr_hit")
      Platform.buzz(0.15)
      say("Caught! This was the move", "bad")
    elseif kind == "area" then
      Sfx.play("gr_area")
    elseif kind == "reset" and r.phase == "think" then
      ask()
    elseif kind == "over" then
      Sfx.play("lose")
      print(string.format("Gambit Run finito: %d punti, %d ostacoli", r.points, r.passed))
      if not demo and not preview then
        record = Scores.submit(mode, r.points, r.passed)
        if record then Sfx.play("win") end
      end
      Panel.sel = nil
    end
  end
end

-- ---------------------------------------------------------
-- Solo per gli screenshot: --screen take | flee | mate | dash | jump |
-- gate | burst | dark | wrong | crash | night | pause | gameover
-- ---------------------------------------------------------
local function preparePreview(kind)
  local seed = love.math.newRandomGenerator(({ flee = 12, jump = 12, mate = 5 })[kind] or 8)
  random = function(k) return seed:random(k) end
  local levels = { flee = 2, jump = 2, mate = 4, gate = 4, wrong = 10, crash = 15, night = 23, dash = 1, burst = 1, dark = 4 }
  newRun()
  r.level, r.started, r.streak = levels[kind] or 0, true, (kind == "dash" or kind == "burst") and 4 or 1
  r.points, r.passed, r.area = 60 + r.level * 25, r.level, math.floor(r.level / S.AREA) + 1
  r.ahead = nil
  Run.skip(r)
  stage, board = Stage.new(r.area), BoardView.new()
  local function go(seconds)
    for _ = 1, seconds * 60 do
      handle(Run.update(r, 1 / 60))
      stage:update(r, 1 / 60)
      board:update(1 / 60)
      message.t = message.t + 1 / 60
    end
  end
  local function solve() Run.tap(r, r.puzzle.from) Run.tap(r, r.puzzle.to) end
  local function miss()
    Run.tap(r, r.puzzle.from)
    for _, j in ipairs(Run.legal(r)) do
      if j ~= r.puzzle.to and Logic.taker(r.board, r.puzzle.n, r.puzzle.from, j) then Run.tap(r, j) return end
    end
  end
  go(kind == "mate" and 26 or 5.5)
  if kind == "dash" then solve() go(r.dashT - 0.1)
  elseif kind == "burst" then solve() go(r.dashT + 0.12)
  elseif kind == "dark" then while r.phase ~= "crash" do go(0.1) end go(0.4)
  elseif kind == "jump" then solve() go(r.dashT + 0.05)
  elseif kind == "gate" then solve() go(0.36)
  elseif kind == "wrong" then miss() go(0.9)
  elseif kind == "crash" then go(12) while r.phase ~= "crash" do go(0.1) end go(0.35)
  elseif kind == "gameover" then
    r.lives = 1
    while r.phase ~= "over" do go(0.1) end
    go(1)
  end
  if r.phase == "think" then Run.tap(r, r.puzzle.from) end
  paused = kind == "pause"
  frozen = not paused
end

function M.enter(_, params)
  mode, demo, preview = params.mode or "rush", params.demo, params.preview
  frozen = false
  random = function(k) return love.math.random(k) end
  print("Entered state: gambit play (" .. mode .. (demo and ", demo" or "") .. ")")
  Loader.sync()
  Loader.all()
  Panel.sel = nil
  newRun()
  if preview then preparePreview(preview) end
end

function M.leave()
  Kit.clip()
  Help.open = false
end

local function togglePause()
  if r.phase == "over" then return end
  paused = not paused
  drag, Panel.sel = nil, nil
  Sfx.play("select", paused and 0.7 or 1)
end

local function act(id)
  if id == "pause" or id == "resume" then
    togglePause()
  elseif id == "again" then
    Sfx.play("select")
    newRun()
  elseif id == "rules" then
    Sfx.play("select")
    Help.open = true
  elseif id == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  elseif id == "quieter" or id == "louder" then
    Sfx.setVolume(Sfx.volume + (id == "louder" and 1 or -1))
    Sfx.play("move")
  end
end

local function play(i)
  if not i then return end
  Run.tap(r, i)
end

function M.update(dt)
  if paused or frozen then return end
  if demo then Run.demo(r, dt) end
  if demo and r.phase == "over" and r.t > 4 then newRun() end
  handle(Run.update(r, dt))
  stage:update(r, dt)
  board:update(dt)
  message.t = message.t + dt
  if stage.step ~= feet then
    feet = stage.step
    Sfx.play("gr_step", 0.9 + 0.2 * love.math.random())
  end
  -- il pezzo trascinato: si lascia dove si alza il dito
  if drag then
    local x, y = Screen.mouse()
    if not drag.moved and (x - drag.x0) ^ 2 + (y - drag.y0) ^ 2 > 100 then drag.moved = true end
    drag.x, drag.y = x, y
    if not Screen.down() or r.phase ~= "think" then
      local i = board:at(x, y)
      if drag.moved and i and i ~= drag.i and r.phase == "think" then play(i) end
      drag = nil
    end
  end
end

-- =========================================================
-- Disegno
-- =========================================================
-- Una vita: il cappello dell'esploratore
local function hat(x, y, s, on)
  g.push()
  g.translate(x, y)
  g.scale(s)
  local a = on and 1 or 0.28
  Kit.set(on and Kit.hex "3A2214" or Kit.hex "0A151A", on and 0.9 or 0.5)
  g.ellipse("fill", 0, 4, 15.5, 5)
  g.rectangle("fill", -9.5, -8.5, 19, 13, 5)
  if on then
    Kit.set(Kit.hex "D79A52")
    g.ellipse("fill", 0, 3.4, 14, 3.4)
    g.rectangle("fill", -8, -7, 16, 10, 4)
    Kit.set(Kit.hex "F0502E")
    g.rectangle("fill", -8, -0.6, 16, 3)
  else
    Kit.set(Panel.CREAM, a)
    g.setLineWidth(1.2)
    g.ellipse("line", 0, 3.4, 14, 3.4)
  end
  g.pop()
end

local function drawHud(f)
  local hud = f.hud
  local y = hud.y + 17
  local w = Kit.shadowText(tostring(r.points), hud.x, y, "title", 34, Panel.CREAM)
  if r.streak > 1 and r.phase ~= "over" then
    local text = "×" .. math.min(S.MAX_STREAK, r.streak)
    local tw = Kit.textWidth(text, "title", 20)
    local grow = r.phase == "solve" and math.max(0, 1 - r.t * 4) * 5 or 0
    Kit.set(Panel.GOLD)
    g.rectangle("fill", hud.x + w + 11 - grow, y - 13 - grow, tw + 16 + 2 * grow, 28 + 2 * grow, 14)
    Kit.text(text, hud.x + w + 19 + tw / 2, y, "title", 20, Kit.hex "2A1608", "center")
  end
  for i = 1, S.LIVES do hat(hud.r - 64 - (S.LIVES - i) * 35, y - 1, 1, i <= r.lives) end
  Panel.round("pause", hud.r - 19, y, 19, function(cx, cy)
    g.rectangle("fill", cx - 6.5, cy - 7, 4.5, 14, 1.5)
    g.rectangle("fill", cx + 2, cy - 7, 4.5, 14, 1.5)
  end)
  if demo then Kit.shadowText("DEMO", hud.x, y + 30, "text", 17, Panel.GOLD) end

  -- la zona nuova, scritta grande
  local word = stage.words[1]
  local scx = f.scene.x + f.scene.w / 2
  if word then
    local a = Kit.smooth(word.t / 0.3) * Kit.smooth((2.6 - word.t) / 0.5)
    local wy = f.scene.y + f.scene.h * 0.4
    local size = 42
    local tw = Kit.textWidth(word.text, "title", size)
    if tw > f.scene.w - 60 then size = math.floor(size * (f.scene.w - 60) / tw) tw = f.scene.w - 60 end
    Kit.glow(scx, wy, tw * 0.85, 74, Style.shade, 0.6 * a)
    Kit.shadowText(word.sub, scx, wy - 34, "text", 19, Panel.GOLD, "center", a)
    Kit.shadowText(word.text, scx, wy, "title", size, Panel.CREAM, "center", a)
    Kit.set(Panel.GOLD, a)
    g.rectangle("fill", scx - tw * 0.3 * a, wy + 30, tw * 0.6 * a, 2)
  end
  if stage.gain then
    local t = stage.gain.t
    local gx, gy = f.scene.x + (stage.hx - 74) * stage.k, stage.ground - (140 + 40 * (1 - (1 - math.min(1, t)) ^ 2)) * stage.k
    local a = Kit.smooth((1.1 - t) / 0.4)
    Kit.glow(gx, gy, 62, 40, Style.shade, 0.75 * a)
    Kit.shadowText(stage.gain.text, gx, gy, "title", 34, Panel.GOLD, "center", a)
  end
end

local function drawOver(f)
  local p, b = f.panel, f.board
  local a = Kit.smooth(r.t / 0.4)
  Kit.veil(0.84 * a)
  g.rectangle("fill", b.x - 10, b.y - 10, b.side + 20, b.side + 21, 8)
  local cx, s = f.cx, b.side
  Kit.text(record and "New record" or "Run over", cx, b.y + s * 0.13, "title", 34, record and Panel.GOLD or Panel.CREAM, "center", a)
  Kit.text(tostring(r.points), cx, b.y + s * 0.31, "title", 74, Panel.CREAM, "center", a)
  local line = string.format("%d %s behind you  ·  best streak %d", r.passed, r.passed == 1 and "danger" or "dangers", r.bestStreak)
  Panel.fit(line, cx, b.y + s * 0.45, s - 24, 20, Panel.CREAM, a, "text")
  if not demo then
    Kit.text(string.format("Best in %s  %d", mode, Scores.stats[mode].best), cx, b.y + s * 0.52, "text", 20, Panel.GOLD, "center", a)
    local bw = math.min(300, s - 40)
    Panel.button("again", cx - bw / 2, b.y + s * 0.62, bw, 62, "Run again", { gold = true })
    Panel.button("menu", cx - bw / 2, b.y + s * 0.62 + 76, bw, 52, "Menu")
  end
end

local function drawPause(f)
  local v = f.view
  Kit.veil(0.78)
  g.rectangle("fill", v.x, v.y, v.w, v.h)
  Panel.begin()
  local w = math.min(340, v.sw - 48)
  local bh, gap = 60, 14
  local cx = v.sx + v.sw / 2
  local y = v.sy + math.max(16, (v.sh - (76 + 4 * (bh + gap))) * 0.5)
  Kit.text("Paused", cx, y + 24, "title", 46, Panel.CREAM, "center")
  y = y + 76
  Panel.button("resume", cx - w / 2, y, w, bh, "Resume", { gold = true })
  y = y + bh + gap
  Panel.button("rules", cx - w / 2, y, w, bh, "How to play")
  y = y + bh + gap
  local half = (w - gap) / 2
  Panel.button("again", cx - w / 2, y, half, bh, "Restart")
  Panel.button("menu", cx + gap / 2, y, half, bh, "Menu")
  y = y + bh + gap
  Panel.button("quieter", cx - w / 2, y, bh, bh, "–")
  Panel.button("louder", cx + w / 2 - bh, y, bh, bh, "+")
  Kit.text("Sound " .. Sfx.volume, cx, y + bh / 2 - 2, "title", 24, Panel.CREAM, "center")
end

function M.draw()
  Ui.volumeRect, Ui.backRect, Ui.chipRects = nil, nil, {}     -- niente zone da toccare della piattaforma
  frame = Frame.get()
  local f = frame
  Panel.begin()
  local hour = stage:colors()
  stage:draw(r, f.scene.x, f.scene.y, f.scene.w, f.scene.h)
  Panel.back(hour, f.panel.x, f.panel.y, f.panel.w, f.panel.h, f.upright)

  if not r.calm then Panel.fuse(f.bar.x, f.bar.y, f.bar.w, Kit.clamp(r.dist, 0, 1), stage.time) end
  local tone = message.tone == "bad" and Panel.RED or (message.tone == "good" and Panel.GOLD or Panel.CREAM)
  Panel.fit(message.text, f.cx, f.msgY + (r.calm and -8 or 0), f.board.side, 25, tone, Kit.smooth(0.3 + message.t * 6))

  local thinking = (r.phase == "think" or r.phase == "wait")
  board:draw(f.board.x, f.board.y, f.board.side, {
    time = stage.time, sel = thinking and r.sel or nil, legal = Run.legal(r),
    cursor = thinking and cursor or nil, drag = drag and drag.moved and drag or nil,
  })
  drawHud(f)
  if r.phase == "over" then drawOver(f) end
  if paused then drawPause(f) end
  if Help.open then Help.draw() end
end

-- ---------------------------------------------------------
-- Tastiera, mouse, dita
-- ---------------------------------------------------------
local ARROWS = { up = { -1, 0 }, down = { 1, 0 }, left = { 0, -1 }, right = { 0, 1 },
                 w = { -1, 0 }, s = { 1, 0 }, a = { 0, -1 }, d = { 0, 1 } }
local PAUSE_KEYS = { "resume", "rules", "again", "menu" }

-- Un elenco di pulsanti con le frecce
local function listKey(list, key)
  local at = 0
  for i, id in ipairs(list) do if id == Panel.sel then at = i end end
  if key == "return" or key == "kpenter" or key == "space" then
    act(at > 0 and list[at] or list[1])
  elseif ARROWS[key] then
    local d = ARROWS[key][1] + ARROWS[key][2]
    Panel.sel = list[at == 0 and 1 or (at - 1 + d) % #list + 1]
    Sfx.play("move")
  end
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if Help.keypressed(key) then Sfx.play("move") return end
  if demo then
    if key == "p" then togglePause() elseif key == "escape" then act("menu") end
    if paused then listKey(PAUSE_KEYS, key) end
    return
  end
  if r.phase == "over" then
    if key == "escape" then act("menu") elseif r.t > 0.6 then listKey({ "again", "menu" }, key) end
    return
  end
  if key == "p" or key == "escape" then togglePause() return end
  if paused then listKey(PAUSE_KEYS, key) return end
  local n = r.puzzle.n
  if ARROWS[key] then
    if not cursor then cursor = r.sel or math.ceil(n * n / 2) end
    local row, col = Logic.rowCol(cursor, n)
    row, col = Kit.clamp(row + ARROWS[key][1], 0, n - 1), Kit.clamp(col + ARROWS[key][2], 0, n - 1)
    cursor = row * n + col + 1
    Sfx.play("move")
  elseif key == "return" or key == "kpenter" or key == "space" then
    play(cursor)
  end
end

function M.mousepressed(x, y, button)
  if button ~= 1 or frozen then return end
  if Help.mousepressed(x, y) then Sfx.play("move") return end
  local id = Panel.hit(x, y)
  if r.phase == "over" and r.t < 0.6 then return end
  if id then Panel.sel = nil act(id) return end
  if paused or demo or r.phase == "over" then return end
  cursor = nil
  local i = board:at(x, y)
  if not i then return end
  play(i)
  if r.phase == "think" and Logic.mine(r.board[i]) then drag = { i = i, x0 = x, y0 = y, x = x, y = y } end
end

-- Solo per i test
function M.run() return r end
function M.board() return board end

return M
