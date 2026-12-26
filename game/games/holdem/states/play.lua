-- =========================================================
-- Stato: PLAY di Hold'em
-- Riceve in params:
--   mode    = "play" | "demo" (il computer gioca anche al tuo posto)
--   level   = 1..3 (S.LEVELS), saved = un torneo da riprendere
--   preview = solo per gli screenshot (vedi games/holdem/init.lua)
--
-- Le regole stanno in logic.lua: qui si guarda g.stage e si decide
-- QUANDO fare il passo dopo (le CPU pensano, le carte scivolano, le
-- fiches volano). Fasi dello schermo (phase):
--   "table"  si gioca      "pause"      "over"  il torneo è finito
--
-- Tasti: F passa · C vede · R rilancia · ←/→ quanto · 1-4 misure
--        Invio mano dopo (o salta la mano, se hai passato)
-- Disegno anche verticale (M.portrait): tutto segue Screen.field().
-- =========================================================

local Registry     = require("games.holdem.registry")
local StateManager = require("core.state_manager")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Cards        = require("core.cards")
local Platform     = require("core.platform")
local Rng          = require("core.rng")
local S            = require("games.holdem.settings")
local Hands        = require("games.holdem.hands")
local Logic        = require("games.holdem.logic")
local Ai           = require("games.holdem.ai")
local Draw         = require("games.holdem.draw")
local Scores       = require("games.holdem.scores")
local Run          = require("games.holdem.run")

local M = {}
M.portrait = true

local ME = 1
local PLACES = { "1ST", "2ND", "3RD", "4TH", "5TH" }

local g, mode, saving
local phase
local now, wait               -- orologio, e tempo dall'ultimo passo
local born, flying            -- arrivo di ogni carta; fiches in volo
local shownPot                -- fiches già raccolte al centro
local amount                  -- il rilancio scelto (totale)
local showOdds = false        -- resta acceso da una partita all'altra
local odds, oddsKey
local winning, message        -- a fine mano: carte vincenti { [carta] = true } e scritte
local buttons = {}
local biggest                 -- il piatto più grande vinto da te nel torneo

-- =========================================================
-- Geometria
-- =========================================================
local function geom()
  local fx, fy, fw, fh = Screen.field()
  local G = { fx = fx, fy = fy, fw = fw, fh = fh, seats = {}, tall = Screen.portrait }
  local sh = Draw.SEAT_H
  if G.tall then
    local sw = math.min(250, (fw - 36) / 2)
    local gap = fw - 2 * sw - 24
    local x1, x2 = fx + 12, fx + 12 + sw + gap
    local y1 = fy + 12
    local y2 = y1 + sh + 30
    -- in senso orario, partendo dalla tua sinistra
    G.seats[2] = { x = x1, y = y2, w = sw, h = sh }
    G.seats[3] = { x = x1, y = y1, w = sw, h = sh }
    G.seats[4] = { x = x2, y = y1, w = sw, h = sh }
    G.seats[5] = { x = x2, y = y2, w = sw, h = sh }
    G.rowH, G.gap = 52, 8
    G.ctrlX, G.ctrlW = fx + 14, fw - 28
    G.ctrlY = fy + fh - 14 - 2 * G.rowH - G.gap
    G.mch = math.min(150, math.max(112, fh * 0.17))
    G.mcw = math.floor(G.mch * 64 / 92)
    G.mx, G.my = fx + 22, G.ctrlY - 16 - G.mch
    G.cw = math.floor(math.min(78, (fw - 60) / 5 - 8))
    G.ch = math.floor(G.cw * 92 / 64)
    local top = y2 + sh + 28
    local free = G.my - 24 - top
    G.potY = top + math.max(0, (free - G.ch - 66) / 2)
    G.by = G.potY + 38
    G.infoX, G.infoY, G.infoW, G.infoAlign = fx, G.by + G.ch + 8, fw, "center"
    G.potX = fx + fw / 2
  else
    local gap = 10
    local sw = math.min(250, (fw - 24 - 3 * gap) / 4)
    local x = fx + (fw - 4 * sw - 3 * gap) / 2
    for p = 2, 5 do G.seats[p] = { x = x + (p - 2) * (sw + gap), y = fy + 12, w = sw, h = sh } end
    local k = math.min(1.35, fh / 360)
    G.rowH, G.gap = math.floor(46 * math.min(1.2, k)), 8
    G.ctrlW = math.min(520, fw * 0.5)
    G.ctrlX = fx + fw - 16 - G.ctrlW
    G.ctrlY = fy + fh - 14 - 2 * G.rowH - G.gap
    G.mch = math.floor(108 * k)
    G.mcw = math.floor(G.mch * 64 / 92)
    G.mx, G.my = fx + 20, fy + fh - 14 - G.mch
    G.ch = math.floor(88 * k)
    G.cw = math.floor(G.ch * 64 / 92)
    local top = fy + 12 + sh + 26
    G.by = math.floor(top + (math.min(G.my, G.ctrlY) - 12 - top - G.ch) / 2)
    G.potX, G.potY = fx + (fw - 5 * G.cw - 32) / 4, G.by + G.ch / 2 - 26
    G.infoX, G.infoY = fx + fw - 236, G.by + G.ch / 2 - 26
    G.infoW, G.infoAlign = 220, "right"
  end
  G.bx = fx + (fw - 5 * G.cw - 4 * 8) / 2
  G.deck = { fx + fw / 2 - G.cw / 2, fy - G.ch }       -- le carte arrivano dall'alto
  -- le puntate: sotto ogni avversario, a destra delle tue carte
  G.bets = {}
  for p = 2, 5 do local r = G.seats[p]; G.bets[p] = { r.x + r.w / 2, r.y + r.h + 13 } end
  G.textX = G.mx + 2 * G.mcw + 8 + 16
  G.textW = (G.tall and fx + fw - 14 or G.ctrlX - 10) - G.textX
  G.bets[ME] = { G.textX + 118, G.my + 28 }
  G.pot = { G.potX, G.potY + 40 }
  return G
end

local function boardSpot(G, i) return G.bx + (i - 1) * (G.cw + 8), G.by end

-- =========================================================
-- Fiches in volo
-- =========================================================
local function fly(from, to, n, delay)
  if n > 0 then flying[#flying + 1] = { from = from, to = to, n = n, t0 = now + (delay or 0) } end
end

-- =========================================================
-- Un passo del gioco
-- =========================================================
local function store() if saving then Run.save(g) end end

-- Tocca a te: il rilancio parte dal minimo
local function prepare()
  wait = 0
  if g.stage == "bet" and g.turn == ME and mode ~= "demo" then
    amount = Logic.options(g).min
    Sfx.play("he_turn")
  end
end

local function newHand()
  Logic.startHand(g)
  winning, message, flying, shownPot = nil, nil, {}, 0
  local p, k = g.button, 0
  for round = 1, 2 do
    for i = 1, #g.seats do
      local s = g.seats[(p - 1 + i) % #g.seats + 1]
      if s.cards then
        born[s.cards[round]] = now + k * S.DEAL_STEP
        k = k + 1
      end
    end
  end
  Sfx.play("he_deal")
  store()
  prepare()
  wait = -k * S.DEAL_STEP                -- la prima CPU aspetta le carte
end

-- Il torneo è finito per te: record, e il salvataggio non serve più
local function finishGame()
  if not saving then return end
  local id = S.LEVELS[g.level].id .. "-"
  local function add(k, n) Scores.set(id .. k, (Scores.best[id .. k] or 0) + n) end
  local place = g.seats[ME].place
  add("games", 1)
  add("hands", g.hand)
  if place == 1 then add("wins", 1) elseif place == 2 then add("second", 1) end
  if biggest > (Scores.best[id .. "pot"] or 0) then Scores.set(id .. "pot", biggest) end
  Run.clear()
  saving = false
end

local function nameOf(p) return S.SEATS[p].name end

-- La mano è finita: chi ha vinto, con che cosa
local function showResult()
  local r = g.result
  local G = geom()
  local main = r.pots[1].winners
  local first = main[1]
  local list, k = {}, 0
  for p in pairs(r.wins) do list[#list + 1] = p end
  table.sort(list)
  for _, p in ipairs(list) do
    fly(G.pot, p == ME and { G.mx + G.mcw, G.my + G.mch / 2 } or { G.seats[p].x + 30, G.seats[p].y + 40 }, r.wins[p], 0.15 + k * 0.15)
    k = k + 1
  end
  message = {}
  if #main > 1 then
    local names = {}
    for i, p in ipairs(main) do names[i] = nameOf(p) end
    message[1] = "SPLIT POT: " .. table.concat(names, " + ")
  else
    message[1] = string.format("%s %s %d", nameOf(first), first == ME and "WIN" or "WINS", r.wins[first])
  end
  if r.showdown then
    local s = g.seats[first]
    local best, score = Hands.best({ s.cards[1], s.cards[2], unpack(g.board) })
    winning = {}
    for _, p in ipairs(main) do
      local t = g.seats[p]
      local five = p == first and best or Hands.best({ t.cards[1], t.cards[2], unpack(g.board) })
      for _, c in ipairs(five) do winning[c] = true end
    end
    message[2] = Hands.name(score) .. " · " .. Hands.detail(score)
  else
    message[2] = "EVERYBODY ELSE FOLDED"
  end
  -- un piatto a parte vinto da qualcun altro
  for i = 2, #r.pots do
    local w = r.pots[i].winners
    if #w == 1 and w[1] ~= first and #main == 1 then
      message[3] = string.format("SIDE POT %d TO %s", r.pots[i].amount, nameOf(w[1]))
    end
  end
  local mine = r.wins[ME] or 0
  if mine > biggest then biggest = mine end
  local s = g.seats[ME]
  if s.place == 1 then Sfx.play("he_champ")
  elseif #r.out > 0 then Sfx.play("he_out")
  elseif mine > 0 then Sfx.play("he_win")
  elseif s.total > 0 and not s.folded then Sfx.play("he_lose")
  else Sfx.play("he_chip") end
  if mode == "play" then
    print(string.format("Hold'em: mano %d, %s (%s)", g.hand, message[1], message[2]))
  end
  if s.place then finishGame() end
end

-- Dopo ogni passo della logica
local function settled()
  if g.stage == "result" or g.stage == "over" then showResult() end
  store()
  prepare()
end

local function act(what, to)
  local p = g.turn
  local s = g.seats[p]
  if not Logic.act(g, what, to) then Sfx.play("he_bad") return false end
  if s.last == "ALL IN" and what ~= "fold" then Sfx.play("he_allin")
  elseif what == "fold" then Sfx.play("he_fold")
  elseif s.last == "CHECK" then Sfx.play("he_check")
  else Sfx.play("he_chip") end
  settled()
  return true
end

-- Giro chiuso: le puntate vanno al centro, poi le carte comuni
local function advance()
  local G = geom()
  for p, s in ipairs(g.seats) do fly(G.bets[p], G.pot, s.bet) end
  shownPot = Logic.pot(g)
  local n = #g.board
  Logic.advance(g)
  for i = n + 1, #g.board do born[g.board[i]] = now + (i - n - 1) * 0.12 end
  if #g.board > n then Sfx.play("he_flip") end
  settled()
end

-- Hai passato: il resto della mano in un colpo solo
local function skip()
  while g.stage == "bet" or g.stage == "street" do
    if g.stage == "bet" then
      if not Logic.act(g, Ai.choose(g)) then Logic.act(g, "fold") end
    else
      Logic.advance(g)
    end
  end
  shownPot = Logic.pot(g)
  settled()
end

local function nextHand()
  if g.seats[ME].place or g.stage == "over" then
    phase = "over"
    Sfx.play("select")
  else
    newHand()
  end
end

local function myTurn()
  return phase == "table" and mode ~= "demo" and g.stage == "bet" and g.turn == ME
end
local function amFolded()
  return mode ~= "demo" and g.seats[ME].folded and (g.stage == "bet" or g.stage == "street")
end
local function handOver() return g.stage == "result" or g.stage == "over" end

-- =========================================================
-- Il rilancio
-- =========================================================
local function presets(o)
  local pot = Logic.pot(g) + o.call            -- il piatto dopo aver visto
  local function to(x)
    local a = math.floor((g.bet + x) / S.CHIP + 0.5) * S.CHIP
    return math.max(o.min, math.min(o.max, a))
  end
  return { { text = "MIN", to = o.min }, { text = "1/2", to = to(pot / 2) }, { text = "POT", to = to(pot) },
    { text = "ALL IN", to = o.max } }
end

local function nudge(d)
  local o = Logic.options(g)
  if not o.raise then Sfx.play("he_bad") return end
  local step = Logic.blinds(g)[2]
  local a = math.max(o.min, math.min(o.max, amount + d * step))
  if a == amount then Sfx.play("he_bad") else amount = a; Sfx.play("move") end
end

local function press(id)
  if id == "next" then if wait > 0.4 then nextHand() end return end
  if id == "skip" then skip() return end
  if id == "again" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode, level = g.level })
    return
  elseif id == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if not myTurn() or wait < 0.2 then return end
  local o = Logic.options(g)
  if id == "fold" then
    if o.call == 0 then Ui.toast("CHECK IS FREE"); act("call") else act("fold") end
  elseif id == "call" then act("call")
  elseif id == "raise" then
    if o.raise then act("raise", amount) else Sfx.play("he_bad") end
  elseif id == "less" then nudge(-1)
  elseif id == "more" then nudge(1)
  elseif type(id) == "number" then
    if o.raise then amount = presets(o)[id].to; Sfx.play("move") else Sfx.play("he_bad") end
  end
end

-- =========================================================
-- Callback dello stato
-- =========================================================
-- Situazioni pronte per gli screenshot
local function preparePreview(kind)
  saving = false
  g = Logic.newGame(4, 2)
  g.hand, g.button = 9, 2
  for p, n in ipairs({ 1840, 960, 2310, 1420, 970 }) do g.seats[p].stack = n end
  Logic.startHand(g)
  for p, c in ipairs({ { 1, 3, 13, 3 }, { 10, 1, 10, 4 }, { 7, 2, 2, 4 }, { 12, 1, 11, 1 }, { 9, 4, 8, 4 } }) do
    g.seats[p].cards = { { r = c[1], s = c[2] }, { r = c[3], s = c[4] } }
  end
  g.deck = { { r = 4, s = 2 }, { r = 12, s = 3 }, { r = 5, s = 1 }, { r = 10, s = 3 }, { r = 13, s = 2 } }
  if kind == "deal" then prepare() return end
  local function to(stage, turn)
    while not (g.stage == stage and (not turn or g.turn == turn)) and not handOver() do
      if g.stage == "street" then Logic.advance(g)
      elseif g.turn == 3 or g.turn == 5 then Logic.act(g, "fold")
      else Logic.act(g, "call") end
    end
  end
  to("bet", ME)
  if kind == "folded" then Logic.act(g, "fold"); prepare(); return end
  Logic.act(g, "raise", 160)
  to("street"); Logic.advance(g)
  shownPot = Logic.pot(g)
  if kind == "play" or kind == "pause" then
    while g.turn ~= ME do Logic.act(g, g.turn == 4 and "raise" or "call", 240) end
    prepare()
    showOdds = true
    if kind == "pause" then phase = "pause"; Pause.open() end
    return
  end
  while not handOver() do
    if g.stage == "street" then Logic.advance(g)
    else
      local o = Logic.options(g)
      if g.turn == 2 and o.raise then Logic.act(g, "raise", o.max)
      elseif g.turn == 4 then Logic.act(g, "fold")
      else Logic.act(g, "call") end
    end
  end
  shownPot = Logic.pot(g)
  showResult()
  flying = {}
  wait = 5
  if kind == "over" or kind == "won" then
    g.hand, biggest = 41, 3280
    g.seats[ME].place = kind == "won" and 1 or 2
    phase = "over"
  end
end

function M.enter(previousState, params)
  mode = params.mode or "play"
  saving = mode == "play"
  phase, now, wait = "table", 0, 0
  born, flying = setmetatable({}, { __mode = "k" }), {}
  shownPot, winning, message, amount = 0, nil, nil, 0
  odds, oddsKey, biggest = nil, nil, 0
  print("Entered state: holdem play (" .. mode .. ")")
  if params.preview then preparePreview(params.preview) return end
  if params.saved then
    g = params.saved
    if g.stage == "result" then newHand() return end
    for _, s in ipairs(g.seats) do shownPot = shownPot + s.total - s.bet end
    prepare()
    return
  end
  g = Logic.newGame(love.math.random(1, 2 ^ 31 - 2), params.level or S.DEFAULT_LEVEL)
  if mode == "demo" then g.level = Ai.PRO end
  newHand()
end

local function togglePause()
  if phase == "pause" then phase = "table"
  elseif phase == "table" then phase = "pause"; Pause.open()
  else return end
  Sfx.play("select", phase == "pause" and 0.7 or 1)
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then press("again")
  elseif a == "menu" then press("menu") end
end

function M.update(dt)
  if phase == "pause" then return end
  now = now + dt
  wait = wait + dt
  for i = #flying, 1, -1 do
    if now - flying[i].t0 > S.CHIP_TIME then
      table.remove(flying, i)
    end
  end
  if phase == "over" then
    if mode == "demo" and wait > S.DEMO_PAUSE then press("again") end
    return
  end
  if g.stage == "bet" then
    if myTurn() then return end
    local pause = amFolded() and S.FAST or mode == "demo" and g.turn == ME and S.DEMO_STEP or S.CPU_STEP
    if wait >= pause then
      local what, to = Ai.choose(g)
      if not act(what, to) then act("fold") end    -- non succede (tests/holdem), ma il gioco non si ferma mai
    end
  elseif g.stage == "street" then
    if wait >= (Logic.allIn(g) and S.RUNOUT_TIME or amFolded() and S.FAST or S.STREET_TIME) then advance() end
  elseif mode == "demo" and wait > S.DEMO_PAUSE then
    wait = 0
    nextHand()
  end
end

-- =========================================================
-- Disegno
-- =========================================================
-- Una carta che scivola dal mazzo al suo posto
local function drawCard(G, c, x, y, w, h, up, faded)
  local k = math.max(0, math.min(1, (now - (born[c] or -10)) / S.SLIDE_TIME))
  if k == 0 then return end
  k = 1 - (1 - k) * (1 - k)
  local cx, cy = G.deck[1] + (x - G.deck[1]) * k, G.deck[2] + (y - G.deck[2]) * k
  if up and k > 0.6 then Cards.face(c, cx, cy, w, h, faded and 0.3 or 1) else Cards.back(cx, cy, w, h) end
end

-- Le carte degli altri si vedono?
local function revealed(p)
  if p == ME then return true end
  if not Logic.inHand(g.seats[p]) then return false end
  return Logic.allIn(g) or (handOver() and g.result.showdown)
end

local function placeText(p) return "OUT · " .. (PLACES[g.seats[p].place] or "") end

local function drawSeats(G)
  for p = 2, 5 do
    local s, r = g.seats[p], G.seats[p]
    local wins = handOver() and g.result.wins[p]
    local label, hot = s.last, s.last == "ALL IN" or s.last == "RAISE" or s.last == "BET"
    if wins then label, hot = "WINS", true end
    if s.place and s.place > 1 then label, hot = placeText(p), false end
    local active = g.stage == "bet" and g.turn == p
    if active then label, hot = "...", true end
    Draw.seat(p, r, { name = nameOf(p), stack = tostring(s.stack), label = label, hot = hot,
      active = active or wins, dim = not Logic.inHand(s) })
    if Logic.inHand(s) then
      for i, c in ipairs(s.cards) do
        local x, y = Draw.seatCard(r, i)
        local up = revealed(p)
        drawCard(G, c, x, y, Draw.CARD_W, Draw.CARD_H, up, up and winning and not winning[c])
      end
    end
    -- sotto: la puntata, o la mano mostrata
    local bx, by = G.bets[p][1], G.bets[p][2]
    if handOver() and g.result.scores[p] then
      Ui.text(Hands.name(g.result.scores[p]), r.x, by - 8, wins and Ui.C.accent or Ui.C.mid, Fonts.tiny, "center", r.w)
    elseif s.bet > 0 and not handOver() then
      Draw.bet(bx, by, s.bet)
    end
    if g.button == p then Draw.dealer(r.x + 16, by) end
  end
end

local function drawBoard(G)
  for i = 1, 5 do
    local x, y = boardSpot(G, i)
    local c = g.board[i]
    if not c or now < (born[c] or -10) then Cards.slot(x, y, G.cw, G.ch) end
    if c then
      local good = winning and winning[c]
      drawCard(G, c, x, y - (good and 6 or 0), G.cw, G.ch, true, winning and not good)
      if good then
        love.graphics.setColor(Ui.C.accent)
        love.graphics.rectangle("fill", x + 6, y + G.ch, G.cw - 12, 3, 1.5)
      end
    end
  end

  -- il piatto
  local total = Logic.pot(g)
  if G.tall then
    Dot.drawCentered("POT " .. total, G.potX, G.potY - 4, 4, Ui.C.ink)
  else
    Ui.text("POT", G.potX - 100, G.potY - 14, Ui.C.mid, Fonts.tiny, "center", 200)
    Dot.drawCentered(tostring(total), G.potX, G.potY + 4, 4, Ui.C.ink)
    if shownPot > 0 and not handOver() then Draw.chips(G.potX, G.potY + 68, shownPot) end
  end

  -- i bui
  local b = Logic.blinds(g)
  local left = Logic.handsToRaise(g)
  local up = left and (left == 1 and "UP NEXT HAND" or "UP IN " .. left .. " HANDS") or "TOP LEVEL"
  local street = handOver() and "HAND " .. g.hand or Logic.STREETS[g.street]
  if G.tall then
    Ui.text(string.format("%s · BLINDS %d/%d · %s", street, b[1], b[2], up), G.infoX, G.infoY, Ui.C.mid, Fonts.tiny, "center", G.infoW)
  else
    Ui.text(street, G.infoX, G.infoY - 14, Ui.C.mid, Fonts.tiny, G.infoAlign, G.infoW)
    Ui.text(string.format("BLINDS %d/%d", b[1], b[2]), G.infoX, G.infoY + 2, Ui.C.ink, Fonts.small, G.infoAlign, G.infoW)
    Ui.text(up, G.infoX, G.infoY + 24, left == 1 and Ui.C.accent or Ui.C.mid, Fonts.tiny, G.infoAlign, G.infoW)
  end
end

-- WIN e NEED: quanto spesso si vince, e quanto spesso serve
local function currentOdds()
  local s = g.seats[ME]
  if not Logic.inHand(s) or handOver() then return nil end
  local foes = Logic.contenders(g) - 1
  local key = g.hand .. "/" .. #g.board .. "/" .. foes
  if key ~= oddsKey then
    oddsKey = key
    odds = Hands.equity(s.cards, g.board, foes, S.SIMS * 3, Rng.new(g.hand))   -- un caso a parte: non tocca il mazzo
  end
  local call = g.stage == "bet" and math.min(s.stack, math.max(0, g.bet - s.bet)) or 0
  return odds, call > 0 and call / (Logic.pot(g) + call) or nil
end

local function drawMe(G)
  local s = g.seats[ME]
  local x, y = G.mx, G.my
  local wins = handOver() and g.result.wins[ME]
  if s.cards then
    for i, c in ipairs(s.cards) do
      local faded = s.folded or (winning and not winning[c])
      drawCard(G, c, x + (i - 1) * (G.mcw + 8), y - ((winning and winning[c]) and 6 or 0), G.mcw, G.mch, true, faded)
    end
    if (g.stage == "bet" and g.turn == ME) or wins then
      Draw.brackets(x, y, 2 * G.mcw + 8, G.mch, Ui.C.accent)
    end
  end
  -- a destra delle carte: fiches, puntata, la mano che hai
  local tx = G.textX
  Ui.text(s.last and not s.folded and not handOver() and "YOU · " .. s.last or "YOU", tx, y - 2, Ui.C.mid, Fonts.tiny)
  Dot.draw(tostring(s.stack), tx, y + 16, 3, Ui.C.ink)
  if s.bet > 0 and not handOver() then Draw.bet(G.bets[ME][1] + 8, G.bets[ME][2], s.bet) end
  if g.button == ME then Draw.dealer(G.textX + 118, y + 5) end
  if s.cards then
    local list = { s.cards[1], s.cards[2], unpack(g.board) }
    local score = Hands.score(list)
    if s.folded then
      Ui.text("FOLDED", tx, y + 48, Ui.C.mid, Fonts.small)
    else
      Ui.text(Hands.name(score), tx, y + 48, wins and Ui.C.accent or Ui.C.ink, Fonts.small)
      Ui.text(Hands.detail(score), tx, y + 68, Ui.C.mid, Fonts.tiny)
    end
  end
  if showOdds then
    local win, need = currentOdds()
    if win then
      local text = string.format("WIN %d%%", math.floor(win * 100 + 0.5))
      Ui.text(text, tx, y + 88, (not need or win >= need) and Ui.C.accent or Ui.C.ink, Fonts.small)
      if need then
        Ui.text(string.format("NEED %d%%", math.ceil(need * 100)), tx + Fonts.width(Fonts.small, text) + 14, y + 88, Ui.C.mid, Fonts.small)
      end
    end
  end
end

-- Un pulsante. kind: "main" pieno, "on" arancione, "soft" solo bordo, "off" spento
local function button(id, text, x, y, w, h, kind, font, key)
  local fill = kind == "main" and Ui.C.ink or kind == "on" and Ui.C.accent or nil
  if fill then
    love.graphics.setColor(fill)
    love.graphics.rectangle("fill", x, y, w, h, 6)
  else
    if kind == "soft" then
      love.graphics.setColor(Ui.C.white)
      love.graphics.rectangle("fill", x, y, w, h, 6)
    end
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 6)
  end
  font = font or Fonts.small
  local color = fill and Ui.C.white or kind == "soft" and Ui.C.ink or Ui.C.line
  Ui.text(text, x, y + h / 2 - (font == Fonts.tiny and 8 or 10), color, font, "center", w)
  if key and fill and not Platform.touch then Ui.text(key, x + 7, y + 3, Ui.alpha(Ui.C.white, 0.6), Fonts.tiny) end
  if kind ~= "off" then buttons[#buttons + 1] = { id = id, x = x, y = y, w = w, h = h } end
end

local function drawControls(G)
  local x, y, w, h, gap = G.ctrlX, G.ctrlY, G.ctrlW, G.rowH, G.gap
  local y2 = y + h + gap
  if myTurn() then
    local o = Logic.options(g)
    -- riga 1: quanto rilanciare
    local list = { { id = "less", text = "-" } }
    for i, p in ipairs(presets(o)) do list[#list + 1] = { id = i, text = p.text, on = o.raise and amount == p.to } end
    list[#list + 1] = { id = "more", text = "+" }
    local bw = (w - (#list - 1) * 6) / #list
    local lit = false
    for i, b in ipairs(list) do
      local on = b.on and not lit                     -- se due misure coincidono, una sola accesa
      lit = lit or on
      button(b.id, b.text, x + (i - 1) * (bw + 6), y, bw, h, not o.raise and "off" or on and "on" or "soft",
        type(b.id) == "number" and Fonts.tiny or Fonts.bold)
    end
    -- riga 2: le mosse
    local aw = (w - 2 * gap) / 3
    local allIn = o.call > 0 and o.call == g.seats[ME].stack
    button("fold", "FOLD", x, y2, aw, h, o.call == 0 and "soft" or "main", nil, "F")
    button("call", o.call == 0 and "CHECK" or (allIn and "ALL IN " or "CALL ") .. o.call, x + aw + gap, y2, aw, h, "main", nil, "C")
    button("raise", not o.raise and "RAISE" or amount == o.max and "ALL IN " .. amount
      or (g.bet == 0 and "BET " or "RAISE ") .. amount, x + 2 * (aw + gap), y2, aw, h, o.raise and "on" or "off", nil, "R")
    return
  end
  if handOver() and message then
    Ui.text(message[1], x, y - 6, Ui.C.ink, Fonts.bold, "center", w)
    Ui.text(message[2], x, y + 18, Ui.C.accent, Fonts.tiny, "center", w)
    if message[3] then Ui.text(message[3], x, y + 34, Ui.C.mid, Fonts.tiny, "center", w) end
    if mode ~= "demo" then
      local last = g.seats[ME].place
      button("next", last and "FINAL RESULT" or "NEXT HAND", x + w / 2 - 120, y2, 240, h, "on")
    end
    return
  end
  local text
  if g.stage == "bet" then text = g.turn == ME and "THINKING..." or nameOf(g.turn) .. " IS THINKING..."
  elseif Logic.allIn(g) then text = "ALL IN"
  else text = "" end
  Ui.text(text, x, y + h / 2 - 8, Ui.C.mid, Fonts.small, "center", w)
  if amFolded() then button("skip", "SKIP THIS HAND", x + w / 2 - 120, y2, 240, h, "main") end
end

local function drawFlying()
  for _, f in ipairs(flying) do
    local k = math.max(0, math.min(1, (now - f.t0) / S.CHIP_TIME))
    k = k * k * (3 - 2 * k)
    Draw.chips(f.from[1] + (f.to[1] - f.from[1]) * k, f.from[2] + (f.to[2] - f.from[2]) * k + 9, f.n)
  end
end

-- Il torneo è finito: posizione, qualche numero, due pulsanti
local function drawOver(G)
  local place = g.seats[ME].place or 1
  local won = place == 1
  local cx = G.fx + G.fw / 2
  local top = G.fy + G.fh / 2 - 160
  Dot.drawCentered(won and "YOU WIN" or PLACES[place] .. " PLACE", cx, top, G.tall and 7 or 8, won and Ui.C.accent or Ui.C.ink, Ui.C.ghost)
  Ui.text(won and "ALL THE CHIPS ARE YOURS" or "OUT OF CHIPS", G.fx, top + 72, Ui.C.mid, Fonts.small, "center", G.fw)
  -- il podio: una pila di fiches per ogni posto, la tua è arancione
  for i = 1, 5 do
    local h = (6 - i) * 12
    local x = cx - 150 + (i - 1) * 62
    love.graphics.setColor(i == place and Ui.C.accent or Ui.C.line)
    love.graphics.rectangle("fill", x, top + 174 - h, 52, h, 3)
    Ui.text(PLACES[i], x, top + 178, i == place and Ui.C.ink or Ui.C.mid, Fonts.tiny, "center", 52)
  end
  Ui.text(string.format("%s · %d HANDS · BIGGEST POT WON %d", S.LEVELS[g.level].name, g.hand, biggest),
    G.fx, top + 206, Ui.C.ink, Fonts.tiny, "center", G.fw)
  if mode == "demo" then return end
  local w = 200
  button("again", "PLAY AGAIN", cx - w - 6, top + 240, w, 52, "on")
  button("menu", "MENU", cx + 6, top + 240, w, 52, "main")
end

function M.draw()
  local status = string.format("HAND %d · %d LEFT", g.hand, Logic.alive(g))
  Ui.header("HOLDEM", { mode == "demo" and { "DEMO", true } or { S.LEVELS[g.level].name, false },
    { "ODDS", showOdds }, { "PAUSE", phase == "pause" } }, status, myTurn())
  Ui.panel()
  buttons = {}
  local G = geom()
  local s = g.seats[ME]
  if phase == "pause" then
    Pause.draw(string.format("HAND %d · %d CHIPS", g.hand, s.stack))
  elseif phase == "over" then
    drawOver(G)
  else
    drawSeats(G)
    drawBoard(G)
    drawMe(G)
    drawControls(G)
    drawFlying()
  end
  local total = S.STACK * #S.SEATS
  local keys = phase == "over" and { { "ENTER", "PLAY AGAIN" }, { "ESC", "MENU" } }
    or myTurn() and { { "F", "FOLD" }, { "C", "CALL" }, { "←/→", "SIZE" }, { "R", "RAISE" }, { "ESC", "MENU" } }
    or handOver() and mode ~= "demo" and { { "ENTER", "NEXT" }, { "O", "ODDS" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
    or amFolded() and { { "ENTER", "SKIP" }, { "O", "ODDS" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
    or { { "O", "ODDS" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
  Ui.footer(
    { { s.stack / total, "ink", "CHIPS", tostring(s.stack) },
      { Logic.alive(g) / #g.seats, "mid", "LEFT", tostring(Logic.alive(g)) },
      { (Logic.blindLevel(g.hand) - 1) / (#S.BLINDS - 1), "white", "BLIND", tostring(Logic.blinds(g)[2]) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "BUTTONS" } } or nil)
end

-- =========================================================
-- Tastiera e mouse
-- =========================================================
local function toggleOdds()
  showOdds = not showOdds
  Sfx.play("move")
end

-- Per le opzioni nella pausa (games/holdem/init.lua)
M.toggleOdds = toggleOdds
function M.odds() return showOdds end

local KEYS = { f = "fold", c = "call", r = "raise", left = "less", right = "more", down = "less", up = "more",
  ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4 }

function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and phase == "table" then togglePause() return end
    press("menu")
    return
  end
  if key == "p" then togglePause() return end
  if phase == "pause" then pauseAction(Pause.keypressed(key)) return end
  if key == "o" then toggleOdds() return end
  if mode == "demo" then return end
  local enter = key == "return" or key == "kpenter" or key == "space"
  if phase == "over" then
    if enter then press("again") end
  elseif enter then
    if handOver() then press("next") elseif amFolded() then press("skip") end
  elseif KEYS[key] and myTurn() then
    press(KEYS[key])
  end
end

function M.mousepressed(x, y, btn, istouch)
  if btn ~= 1 then return end
  local chip = Ui.chipTextAt(x, y)
  if chip == "PAUSE" then togglePause() return end
  if chip == "ODDS" then toggleOdds() return end
  if phase == "pause" then pauseAction(Pause.mousepressed(x, y)) return end
  if mode == "demo" then return end
  for _, b in ipairs(buttons) do
    if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then press(b.id) return end
  end
end

return M
