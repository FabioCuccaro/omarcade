-- =========================================================
-- Stato: PLAY di Hearts (tu contro tre CPU)
-- Riceve in params:
--   mode    = "play" | "demo" (giocano quattro CPU)
--   level   = 1 EASY | 2 NORMAL (come gioca il computer)
--   preview = solo per gli screenshot ("pass" | "play" | "round" | "over" | "pause")
--
-- Fasi: "pass" (scegli 3 carte) -> "play" (prese; la CPU gioca dopo
-- un attimo) -> "trick" (presa completa, si vede chi l'ha vinta) ->
-- di nuovo "play" ... -> "round" (punti della mano) -> "over" a 100.
--
-- Tasti: ←/→ carta · Invio gioca (o sceglie da passare) · Spazio passa
--        P pausa · Esc menu
-- Mouse/dito: clic sulla carta (dito: primo tocco la alza, il
-- secondo la gioca); il pulsante PASS al centro.
-- Disegno anche verticale (M.portrait): tutto segue Screen.field().
-- =========================================================

local Registry     = require("games.hearts.registry")
local StateManager = require("core.state_manager")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Cards        = require("core.cards")
local Platform     = require("core.platform")
local S            = require("games.hearts.settings")
local Logic        = require("games.hearts.logic")
local Scores       = require("games.hearts.scores")

local M = {}
M.portrait = true

local mode, level, rng, saving
local r, roundNo, totals, roundPts, moon, winner
local phase, phaseTime, resumePhase
local picks, cursor, cpuTime, newCards
local fly                       -- [carta] = { x, y, t }: da dove arriva
local lastMouse = { x = -1, y = -1 }
local passBtn

local function stat(k) return Scores.best[k] or 0 end
local function cpu(p) return mode == "demo" or p ~= 1 end

-- =========================================================
-- Geometria
-- =========================================================
local function geom()
  local fx, fy, fw, fh = Screen.field()
  local tall = Screen.portrait
  local G = { fx = fx, fy = fy, fw = fw, fh = fh }
  G.ch = math.floor(math.min(fh * 0.24, fw / (tall and 5.6 or 9.5), 130))
  G.cw = math.floor(G.ch * 64 / 92)
  G.cx = fx + fw / 2
  G.handY = fy + fh - G.ch - (tall and 24 or 10)
  local dx, dy = G.cw * 0.78, G.ch * 0.4
  -- la presa al centro: sotto il mazzetto di NORD, sopra la tua mano
  G.cy = tall and (fy + fh * 0.4) or math.min(fy + 66 + G.ch * 0.9, G.handY - 30 - G.ch / 2 - dy)
  G.spot = {
    { G.cx - G.cw / 2, G.cy - G.ch / 2 + dy },
    { G.cx - G.cw / 2 - dx, G.cy - G.ch / 2 },
    { G.cx - G.cw / 2, G.cy - G.ch / 2 - dy },
    { G.cx - G.cw / 2 + dx, G.cy - G.ch / 2 },
  }
  -- da dove arrivano le carte degli avversari (e dove vanno le prese)
  G.seat = {
    { G.cx - G.cw / 2, G.handY },
    { fx + 30, G.cy - G.ch / 2 },
    { G.cx - G.cw / 2, fy - G.ch },
    { fx + fw - 30 - G.cw, G.cy - G.ch / 2 },
  }
  return G
end

-- Le carte della tua mano: { x, y } per ognuna
local function handSpots(G)
  local hand = r.hands[1]
  local n = #hand
  local avail = G.fw - 40
  local step = math.min(G.cw + 4, n > 1 and (avail - G.cw) / (n - 1) or 0)
  local x = G.cx - (G.cw + (n - 1) * step) / 2
  local out = {}
  for i, c in ipairs(hand) do
    local lift = 0
    if phase == "pass" and picks[c] then lift = 16
    elseif i == cursor and (phase == "play" or phase == "pass") and not cpu(1) then lift = 8 end
    out[i] = { math.floor(x + (i - 1) * step), G.handY - lift, step }
  end
  return out
end

local function handAt(G, x, y)
  local spots = handSpots(G)
  for i = #spots, 1, -1 do
    local s = spots[i]
    if x >= s[1] and x < s[1] + G.cw and y >= s[2] and y < s[2] + G.ch + 16 then return i end
  end
end

-- =========================================================
-- Azioni
-- =========================================================
local function startRound()
  roundNo = roundNo + 1
  r = Logic.newRound(rng, roundNo)
  picks, newCards, fly = {}, {}, setmetatable({}, { __mode = "k" })
  cursor = 1
  roundPts, moon = nil, nil
  if Logic.passShift(roundNo) == 0 then
    Logic.startPlay(r)
    phase = "play"
  else
    phase = "pass"
  end
  phaseTime, cpuTime = 0, 0
  Sfx.play("h_deal")
end

local function countPicks()
  local n = 0
  for _ in pairs(picks) do n = n + 1 end
  return n
end

local function doPass()
  if phase ~= "pass" then return end
  local mine = {}
  for _, c in ipairs(r.hands[1]) do if picks[c] then mine[#mine + 1] = c end end
  if cpu(1) then mine = Logic.choosePass(r.hands[1], level, rng) end
  if #mine ~= 3 then Sfx.play("h_bad"); Ui.toast("PICK 3 CARDS") return end
  local all = { mine }
  for p = 2, 4 do all[p] = Logic.choosePass(r.hands[p], level, rng) end
  Logic.applyPass(r, all)
  newCards = {}
  for _, c in ipairs(r.received[1] or {}) do newCards[c] = true end
  picks = {}
  phase, phaseTime, cpuTime = "play", 0, 0
  Sfx.play("h_pass")
end

local function playCard(p, card, G)
  local from
  if p == 1 then
    for i, c in ipairs(r.hands[1]) do
      if c == card then local s = handSpots(G)[i]; from = { s[1], s[2] } end
    end
  else
    from = G.seat[p]
  end
  local res = Logic.play(r, p, card)
  if not res then Sfx.play("h_bad") return end
  fly[card] = { from[1], from[2], 0 }
  newCards = {}
  if card.s == Logic.HEARTS then Sfx.play("h_heart", 2 ^ ((Logic.rank(card) - 2) / 24))
  elseif Logic.isQS(card) then Sfx.play("h_queen")
  else Sfx.play("h_card") end
  cursor = math.min(cursor, math.max(1, #r.hands[1]))
  if res.done then
    phase, phaseTime = "trick", 0
  end
  cpuTime = 0
end

local function finishGame()
  winner = Logic.gameWinner(totals)
  phase, phaseTime = "over", 0
  Sfx.play(winner == 1 and mode ~= "demo" and "h_win" or "h_lose")
  if saving then
    Scores.set("games", stat("games") + 1)
    if winner == 1 then
      Scores.set("wins", stat("wins") + 1)
      Scores.submit("best", totals[1])
    end
  end
  print(string.format("Hearts: vince %s, %d %d %d %d", Logic.NAMES[winner], totals[1], totals[2], totals[3], totals[4]))
end

local function endTrick()
  local res = Logic.trickPoints(r.trick)
  Logic.collect(r)
  if res > 0 then Sfx.play("h_take") end
  if Logic.over(r) then
    roundPts, moon = Logic.roundPoints(r)
    for p = 1, 4 do totals[p] = totals[p] + roundPts[p] end
    if moon then Sfx.play("h_moon") if saving and moon == 1 then Scores.set("moons", stat("moons") + 1) end end
    phase, phaseTime = "round", 0
  else
    phase, phaseTime, cpuTime = "play", 0, 0
  end
end

local function nextRound()
  if phase == "round" then
    if Logic.gameWinner(totals) then finishGame() else startRound() end
  elseif phase == "over" then
    totals, roundNo = { 0, 0, 0, 0 }, 0
    startRound()
  end
end

-- =========================================================
-- Callback dello stato
-- =========================================================
local function preparePreview(kind)
  saving = false
  rng = love.math.newRandomGenerator(11)
  roundNo = 0
  startRound()
  if kind == "pass" then
    local list = Logic.choosePass(r.hands[1], 2, rng)
    picks[list[1]], picks[list[2]] = true, true
    return
  end
  for _, c in ipairs(Logic.choosePass(r.hands[1], 2, rng)) do picks[c] = true end
  doPass()
  -- qualche presa giocata dal computer
  local function auto(maxTricks)
    while not Logic.over(r) and r.tricks < maxTricks do
      local p = r.turn
      local res = Logic.play(r, p, Logic.choosePlay(r, p, 2, rng))
      if res.done then endTrick() end
    end
  end
  if kind == "play" or kind == "pause" then
    auto(5)
    while r.turn ~= 1 do Logic.play(r, r.turn, Logic.choosePlay(r, r.turn, 2, rng)) end
    phase = "play"
    for _, e in ipairs(r.trick.cards) do fly[e.card] = nil end
    totals = { 14, 31, 8, 23 }
    if kind == "pause" then resumePhase = "play"; phase = "pause"; Pause.open() end
  elseif kind == "round" or kind == "over" then
    totals = kind == "over" and { 62, 104, 75, 88 } or { 14, 31, 8, 23 }
    auto(13)
    if kind == "over" then finishGame(); phaseTime = 5 end
  end
end

function M.enter(previousState, params)
  mode = params.mode or "play"
  level = params.level or 2
  if mode == "demo" then level = 2 end
  saving = mode ~= "demo"
  print("Entered state: hearts play (" .. mode .. ")")
  rng = love.math.newRandomGenerator(love.math.random(1, 2 ^ 30))
  totals, roundNo, winner = { 0, 0, 0, 0 }, 0, nil
  lastMouse.x, lastMouse.y = Screen.mouse()
  startRound()
  if params.preview then preparePreview(params.preview) end
end

function M.leave()
  -- una partita lasciata a metà conta come persa
  if saving and phase ~= "over" and (roundNo > 1 or (r and r.tricks > 0)) then Scores.set("games", stat("games") + 1) end
end

local function togglePause()
  if phase == "pause" then phase = resumePhase
  else resumePhase = phase; phase = "pause"; Pause.open() end
  Sfx.play("select", phase == "pause" and 0.7 or 1)
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode, level = level })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

function M.update(dt)
  if phase == "pause" then return end
  phaseTime = phaseTime + dt
  for _, f in pairs(fly) do f[3] = f[3] + dt end
  local G = geom()

  local mx, my = Screen.mouse()
  if mx ~= lastMouse.x or my ~= lastMouse.y then
    lastMouse.x, lastMouse.y = mx, my
    local i = handAt(G, mx, my)
    if i and i ~= cursor and not Platform.touch then cursor = i end
  end

  if phase == "pass" and cpu(1) and phaseTime > S.DEMO_PASS then doPass()
  elseif phase == "play" and r.turn and cpu(r.turn) then
    cpuTime = cpuTime + dt
    if cpuTime >= S.CPU_STEP then playCard(r.turn, Logic.choosePlay(r, r.turn, level, rng), G) end
  elseif phase == "trick" and phaseTime >= S.TRICK_TIME then
    endTrick()
  elseif mode == "demo" and (phase == "round" or phase == "over") and phaseTime > S.DEMO_PAUSE then
    nextRound()
  end
end

-- =========================================================
-- Disegno
-- =========================================================
local function lerp(a, b, k) return a + (b - a) * k end

local function drawTrick(G)
  local take = phase == "trick" and math.max(0, (phaseTime - S.TRICK_TIME + S.COLLECT_TIME) / S.COLLECT_TIME) or 0
  local w = (phase == "trick") and Logic.winner(r.trick) or nil
  for _, e in ipairs(r.trick.cards) do
    local x, y = G.spot[e.p][1], G.spot[e.p][2]
    local f = fly[e.card]
    if f then
      local k = math.min(1, f[3] / S.SLIDE_TIME)
      k = 1 - (1 - k) * (1 - k)
      x, y = lerp(f[1], x, k), lerp(f[2], y, k)
    end
    if take > 0 then
      local k = take * take
      x, y = lerp(x, G.seat[w][1], k), lerp(y, G.seat[w][2], k)
    end
    Cards.face(e.card, x, y, G.cw, G.ch)
  end
  if w and take == 0 and phaseTime > 0.25 then
    local s = G.spot[w]
    love.graphics.setColor(Ui.C.accent)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", s[1] - 3, s[2] - 3, G.cw + 6, G.ch + 6, 6)
    love.graphics.setLineWidth(1)
  end
end

local function seatLabel(p)
  local taken = 0
  for _, c in ipairs(r.taken[p]) do taken = taken + Logic.points(c) end
  return Logic.NAMES[p], string.format("%d  +%d", totals[p], taken)
end

local function drawSeats(G)
  local small = math.floor(G.cw * 0.55)
  local sh = math.floor(small * 92 / 64)
  for p = 2, 4 do
    local name, score = seatLabel(p)
    local n = #r.hands[p]
    local x, y
    if p == 2 then x, y = G.fx + 20, G.cy - sh / 2
    elseif p == 4 then x, y = G.fx + G.fw - 20 - small - 40, G.cy - sh / 2
    else x, y = G.cx - 60 - small, G.fy + 8 end
    -- un piccolo mazzetto coperto (più basso se ha meno carte)
    for i = 1, math.min(4, math.ceil(n / 3)) do Cards.back(x + (i - 1) * 3, y - (i - 1) * 2, small, sh) end
    local active = r.turn == p and phase == "play"
    local tx = x + small + 14
    if p == 3 then tx = G.cx + 70 end
    local ty = p == 3 and (G.fy + 10) or (y + 6)
    Ui.text(name, tx, ty, active and Ui.C.accent or Ui.C.ink, Fonts.small)
    Ui.text(score, tx, ty + 20, Ui.C.mid, Fonts.tiny)
  end
  local name, score = seatLabel(1)
  Ui.text(name .. "  " .. score, G.fx + 20, G.handY - 26, r.turn == 1 and phase == "play" and Ui.C.accent or Ui.C.mid, Fonts.tiny)
end

local function drawHand(G)
  local spots = handSpots(G)
  local legal = {}
  local myTurn = phase == "play" and r.turn == 1
  if myTurn then for _, c in ipairs(Logic.legal(r, 1)) do legal[c] = true end end
  for i, c in ipairs(r.hands[1]) do
    local s = spots[i]
    local dim = myTurn and not legal[c] and not cpu(1)
    Cards.face(c, s[1], s[2], G.cw, G.ch, dim and 0.35 or nil)
    if newCards[c] then
      love.graphics.setColor(Ui.C.accent)
      love.graphics.circle("fill", s[1] + math.min(s[3], G.cw) / 2, s[2] + G.ch - 8, 3)
    end
  end
end

local function drawCenter(G)
  if phase == "pass" then
    local n = countPicks()
    local shift = Logic.passShift(roundNo)
    local target = Logic.NAMES[(shift) % 4 + 1]
    Ui.text(string.format("PASS 3 CARDS %s TO %s", Logic.PASS_NAME[shift], target), G.fx, G.cy - 40, Ui.C.ink, Fonts.small, "center", G.fw)
    local w, h = 200, 40
    passBtn = { x = G.cx - w / 2, y = G.cy - 6, w = w, h = h }
    love.graphics.setColor(n == 3 and Ui.C.accent or Ui.C.line)
    if n == 3 then love.graphics.rectangle("fill", passBtn.x, passBtn.y, w, h, 6)
    else love.graphics.rectangle("line", passBtn.x + 0.5, passBtn.y + 0.5, w - 1, h - 1, 6) end
    Ui.text(n == 3 and "PASS" or string.format("%d / 3", n), passBtn.x, passBtn.y + h / 2 - 8,
      n == 3 and Ui.C.white or Ui.C.mid, Fonts.small, "center", w)
  else
    passBtn = nil
  end
end

local function drawBoard(G, title, lines, foot)
  local w, h = math.min(G.fw - 40, 440), 64 + #lines * 24 + 34
  local x, y = G.cx - w / 2, G.fy + (G.fh - h) / 2
  love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.97))
  love.graphics.rectangle("fill", x, y, w, h, 4)
  love.graphics.setColor(Ui.C.line)
  love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 4)
  Dot.drawCentered(title, G.cx, y + 14, 4, Ui.C.ink, Ui.C.ghost)
  for i, l in ipairs(lines) do
    Ui.text(l[1], x, y + 50 + (i - 1) * 24, l[2] or Ui.C.ink, Fonts.small, "center", w)
  end
  Ui.text(foot, x, y + h - 26, Ui.C.mid, Fonts.tiny, "center", w)
end

local function drawResults(G)
  if phase == "round" then
    local lines = {}
    for p = 1, 4 do
      lines[p] = { string.format("%-6s %+3d   %3d", Logic.NAMES[p], roundPts[p], totals[p]), (moon == p) and Ui.C.accent or nil }
    end
    if moon then lines[5] = { Logic.NAMES[moon] .. " SHOT THE MOON", Ui.C.accent } end
    drawBoard(G, "HAND " .. roundNo, lines, mode == "demo" and "NEXT HAND IN A MOMENT"
      or Platform.touch and "TAP  NEXT HAND" or "ENTER  NEXT HAND")
  elseif phase == "over" then
    local lines = {}
    local order = { 1, 2, 3, 4 }
    table.sort(order, function(a, b) return totals[a] < totals[b] end)
    for i, p in ipairs(order) do lines[i] = { string.format("%d  %-6s %3d", i, Logic.NAMES[p], totals[p]), p == winner and Ui.C.accent or nil } end
    drawBoard(G, winner == 1 and mode ~= "demo" and "YOU WIN" or (Logic.NAMES[winner] .. " WINS"), lines,
      mode == "demo" and "NEW GAME IN A MOMENT" or Platform.touch and "TAP  NEW GAME  ·  BACK  MENU" or "ENTER  NEW GAME  ·  ESC  MENU")
  end
end

function M.draw()
  local chips = mode == "demo" and { { "DEMO", true }, { "PAUSE", phase == "pause" } }
    or { { level == 1 and "EASY" or "NORMAL", true }, { "PAUSE", phase == "pause" } }
  local status
  if phase == "pass" then status = string.format("HAND %d · PASS %s", roundNo, Logic.PASS_NAME[Logic.passShift(roundNo)])
  else status = string.format("HAND %d · %s", roundNo, r.heartsBroken and "HEARTS BROKEN" or "HEARTS CLOSED") end
  Ui.header("HEARTS", chips, status, phase == "play" and r.turn == 1 and not cpu(1))
  Ui.panel()
  local G = geom()
  if phase == "pause" then
    Pause.draw(string.format("HEARTS · HAND %d", roundNo))
  else
    drawSeats(G)
    drawTrick(G)
    drawCenter(G)
    drawHand(G)
    drawResults(G)
  end
  local mine = 0
  for _, c in ipairs(r.taken[1]) do mine = mine + Logic.points(c) end
  local keys = mode == "demo" and { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
    or phase == "pass" and { { "←/→", "CARD" }, { "ENTER", "PICK" }, { "SPACE", "PASS" }, { "P", "PAUSE" } }
    or { { "←/→", "CARD" }, { "ENTER", "PLAY" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  Ui.footer(
    { { math.min(1, totals[1] / Logic.END_SCORE), "ink", "SCORE", tostring(totals[1]) },
      { mine / 26, "mid", "HAND", "+" .. mine },
      { r.tricks / 13, "white", "TRICK", string.format("%02d", math.min(13, r.tricks + (phase == "play" and 1 or 0))) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "PICK" }, { "TAP AGAIN", "PLAY" } } or nil)
end

-- =========================================================
-- Tastiera e mouse
-- =========================================================
local function useCard(i)
  local c = r.hands[1][i]
  if not c then return end
  if phase == "pass" then
    if picks[c] then picks[c] = nil; Sfx.play("move")
    elseif countPicks() < 3 then picks[c] = true; Sfx.play("h_card")
    else Sfx.play("h_bad") end
  elseif phase == "play" and r.turn == 1 then
    if Logic.isLegal(r, 1, c) then playCard(1, c, geom())
    else
      Sfx.play("h_bad")
      local lead = r.trick.cards[1]
      Ui.toast(lead and "FOLLOW SUIT" or (r.tricks == 0 and "LEAD THE 2 OF CLUBS" or "HEARTS NOT BROKEN"))
    end
  end
end

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and phase ~= "pause" and phase ~= "over" then togglePause() return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if key == "p" then togglePause() return end
  if phase == "pause" then pauseAction(Pause.keypressed(key)) return end
  if mode == "demo" then return end
  if phase == "round" or phase == "over" then
    if (key == "return" or key == "kpenter" or key == "space") and phaseTime > 0.5 then nextRound() end
    return
  end
  local n = #r.hands[1]
  if key == "left" or key == "a" then cursor = (cursor - 2) % n + 1; Sfx.play("move")
  elseif key == "right" or key == "d" then cursor = cursor % n + 1; Sfx.play("move")
  elseif key == "return" or key == "kpenter" or key == "up" or key == "w" then useCard(cursor)
  elseif key == "space" then
    if phase == "pass" then doPass() else useCard(cursor) end
  end
end

function M.mousepressed(x, y, button, istouch)
  if button ~= 1 then return end
  if Ui.chipTextAt(x, y) == "PAUSE" then togglePause() return end
  if phase == "pause" then pauseAction(Pause.mousepressed(x, y)) return end
  if mode == "demo" then return end
  if phase == "round" or phase == "over" then
    if phaseTime > 0.5 then nextRound() end
    return
  end
  local b = passBtn
  if b and x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then doPass() return end
  local i = handAt(geom(), x, y)
  if i then
    -- dito, al momento di giocare: il primo tocco alza la carta
    if phase == "play" and Ui.firstTap(istouch, i, cursor) then cursor = i return end
    cursor = i
    useCard(i)
  end
end

return M
