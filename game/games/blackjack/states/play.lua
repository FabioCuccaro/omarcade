-- =========================================================
-- Stato: PLAY del Blackjack
-- Riceve in params:
--   mode    = "play" | "demo" (il computer gioca con la strategia di base)
--   preview = solo per gli screenshot ("bet" | "turn" | "result" | "pause")
--
-- Fasi: "bet" (scegli la puntata) -> "deal" (quattro carte) -> "turn"
-- (tocca a te, mano per mano) -> "dealer" (il banco gira la carta
-- coperta e tira) -> "result" -> di nuovo "bet". "broke": niente
-- fiches, REFILL ne ridà 1000.
-- Le carte si danno una alla volta: una coda di passi (queue) ne
-- esegue uno ogni S.DEAL_STEP, e ogni carta scivola dal sabot.
--
-- Tasti: H hit · S stand · D double · X split · T consiglio (TIP)
--        ←/→ pulsante (o puntata) · Invio conferma · P pausa
-- Dito: i pulsanti grandi in basso; TIP e PAUSE in alto.
-- Disegno anche verticale (M.portrait): tutto segue Screen.field().
-- =========================================================

local Registry     = require("games.blackjack.registry")
local StateManager = require("core.state_manager")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Cards        = require("core.cards")
local Platform     = require("core.platform")
local S            = require("games.blackjack.settings")
local Logic        = require("games.blackjack.logic")
local Scores       = require("games.blackjack.scores")

local M = {}
M.portrait = true

local mode, saving, shoe
local bank, betIdx
local hands, active, dealer, holeUp
local phase, phaseTime, resumePhase
local queue, queueTime
local born, now                 -- quando è arrivata ogni carta (per lo scivolamento)
local focus, tip, demoTime
local buttons = {}
local roundNet

local function stat(k) return Scores.best[k] or 0 end
local function bet() return S.BETS[betIdx] end

local function save(k, v) if saving then Scores.set(k, v) end end

-- =========================================================
-- Geometria
-- =========================================================
local function geom()
  local fx, fy, fw, fh = Screen.field()
  local G = { fx = fx, fy = fy, fw = fw, fh = fh }
  local tall = Screen.portrait
  G.ch = math.floor(math.min(tall and 150 or 128, fh * (tall and 0.2 or 0.3), fw / (tall and 3.4 or 8)))
  G.cw = math.floor(G.ch * 64 / 92)
  G.dealerY = fy + (tall and 70 or 34)
  G.playerY = tall and (fy + fh * 0.46) or (fy + fh * 0.5)
  G.btnH = tall and 52 or 40
  G.btnY = fy + fh - G.btnH - (tall and 20 or 14)
  G.shoe = { fx + fw - G.cw - 18, fy + 18 }
  return G
end

-- Dove sta ogni carta di una mano (centrata in x0..x0+w)
local function handSpots(G, cards, x0, w, y)
  local n = #cards
  local step = math.min(G.cw + 6, n > 1 and (w - G.cw - 12) / (n - 1) or 0)
  local total = G.cw + (n - 1) * step
  local x = x0 + (w - total) / 2
  local out = {}
  for i = 1, n do out[i] = { math.floor(x + (i - 1) * step), math.floor(y + (i - 1) * 3) } end
  return out
end

local function handBox(G, i)
  local w = G.fw / #hands
  return G.fx + (i - 1) * w, w
end

-- =========================================================
-- Coda dei passi (le carte arrivano una alla volta)
-- =========================================================
local function later(fn) queue[#queue + 1] = fn end

local function give(cards)
  local c = Logic.draw(shoe)
  cards[#cards + 1] = c
  born[c] = now
  Sfx.play("bj_deal")
  return c
end

local nextHand, dealerTurn, finish

-- La mano attiva ha finito: la prossima, o il banco
function nextHand()
  for i = 1, #hands do
    if not hands[i].done then
      active = i
      local h = hands[i]
      if #h.cards == 1 then
        -- mano nata da uno split: riceve la seconda carta adesso
        later(function()
          give(h.cards)
          if h.aces or Logic.total(h.cards) == 21 then h.done = true; later(nextHand) end
        end)
      end
      phase = "turn"
      focus = 1
      return
    end
  end
  dealerTurn()
end

function dealerTurn()
  phase = "dealer"
  active = 0
  later(function() holeUp = true; Sfx.play("bj_flip") end)
  local allBust = true
  for _, h in ipairs(hands) do if not Logic.bust(h.cards) then allBust = false end end
  local function step()
    if not allBust and Logic.dealerHits(dealer) then
      give(dealer)
      later(step)
    else
      later(finish)
    end
  end
  later(step)
end

function finish()
  holeUp = true
  local back = 0
  local wins, bj = 0, 0
  roundNet = 0
  for _, h in ipairs(hands) do
    h.result, h.payout = Logic.settle(h, dealer)
    back = back + h.payout
    roundNet = roundNet + h.payout - h.bet
    if h.result == "win" or h.result == "blackjack" then wins = wins + 1 end
    if h.result == "blackjack" then bj = bj + 1 end
  end
  bank = bank + back
  if roundNet > 0 then Sfx.play(bj > 0 and "bj_bj" or "bj_win")
  elseif roundNet < 0 then Sfx.play("bj_lose")
  else Sfx.play("bj_push") end
  save("bank", bank)
  save("hands", stat("hands") + #hands)
  if wins > 0 then save("wins", stat("wins") + wins) end
  if bj > 0 then save("blackjacks", stat("blackjacks") + bj) end
  if bank > stat("peak") then save("peak", bank) end
  phase, phaseTime = "result", 0
  print(string.format("Blackjack: %s contro %d, %+d, banca %d", hands[1].result, Logic.total(dealer), roundNet, bank))
end

-- =========================================================
-- Azioni del giocatore
-- =========================================================
local function deal()
  if phase ~= "bet" then return end
  if bank < bet() then Sfx.play("bj_bad"); Ui.toast("NOT ENOUGH CHIPS") return end
  if Logic.needsShuffle(shoe) then
    Logic.shuffle(shoe)
    Ui.toast("NEW SHOE")
  end
  bank = bank - bet()
  save("bank", bank)          -- lasciare a metà mano perde la puntata
  Sfx.play("bj_chip")
  hands = { { cards = {}, bet = bet() } }
  dealer, holeUp, active = {}, false, 1
  phase = "deal"
  later(function() give(hands[1].cards) end)
  later(function() give(dealer) end)
  later(function() give(hands[1].cards) end)
  later(function() give(dealer) end)
  later(function()
    local pBJ = Logic.blackjack(hands[1])
    local dBJ = Logic.dealerPeeks(dealer[1]) and Logic.total(dealer) == 21
    if pBJ or dBJ then
      hands[1].done = true
      holeUp = true
      if dBJ then Ui.toast("DEALER BLACKJACK") end
      later(finish)
    else
      nextHand()
    end
  end)
end

local function current() return hands and hands[active] end

local function allowed(a)
  local h = current()
  if phase ~= "turn" or not h or #queue > 0 then return false end
  if a == "hit" or a == "stand" then return not h.done end
  if a == "double" then return Logic.canDouble(h, bank) end
  if a == "split" then return Logic.canSplit(h, hands, bank) end
  return false
end

local function doAction(a)
  if not allowed(a) then Sfx.play("bj_bad") return end
  local h = current()
  if a == "hit" then
    give(h.cards)
    if Logic.total(h.cards) >= 21 then
      h.done = true
      if Logic.bust(h.cards) then Sfx.play("bj_lose") end
      later(nextHand)
    end
  elseif a == "stand" then
    h.done = true
    Sfx.play("select", 0.8)
    nextHand()
  elseif a == "double" then
    bank = bank - h.bet
    h.bet = h.bet * 2
    h.doubled = true
    save("bank", bank)
    Sfx.play("bj_chip")
    give(h.cards)
    h.done = true
    later(nextHand)
  elseif a == "split" then
    bank = bank - h.bet
    save("bank", bank)
    Sfx.play("bj_chip")
    local second = table.remove(h.cards)
    local aces = h.cards[1].r == 1
    local nh = { cards = { second }, bet = h.bet, split = true, aces = aces }
    h.split, h.aces = true, aces
    table.insert(hands, active + 1, nh)
    later(function()
      give(h.cards)
      if aces or Logic.total(h.cards) == 21 then h.done = true; later(nextHand) end
    end)
  end
end

local function newRound()
  if phase ~= "result" then return end
  hands, dealer, holeUp, active = nil, {}, false, 0
  if bank < S.BETS[1] then phase = "broke" return end
  while betIdx > 1 and bet() > bank do betIdx = betIdx - 1 end
  phase = "bet"
  focus = 4
  if mode == "demo" then deal() end
end

local function refill()
  if phase ~= "broke" then return end
  bank = S.START_BANK
  save("bank", bank)
  save("refills", stat("refills") + 1)
  Sfx.play("bj_win")
  phase = "bet"
  betIdx = S.DEFAULT_BET
end

local function setBet(d)
  local n = math.max(1, math.min(#S.BETS, betIdx + d))
  if n ~= betIdx then betIdx = n; Sfx.play("move") else Sfx.play("bj_bad") end
end

-- =========================================================
-- I pulsanti in basso: cambiano con la fase
-- =========================================================
local ACTIONS = {
  { id = "hit", text = "HIT", key = "H" },
  { id = "stand", text = "STAND", key = "S" },
  { id = "double", text = "DOUBLE", key = "D" },
  { id = "split", text = "SPLIT", key = "X" },
}

local function buttonList()
  if phase == "bet" then
    return { { id = "less", text = "-" }, { id = "bet", text = "BET " .. bet(), passive = true },
      { id = "more", text = "+" }, { id = "deal", text = "DEAL" } }
  elseif phase == "turn" or phase == "deal" or phase == "dealer" then
    local out = {}
    for i, a in ipairs(ACTIONS) do out[i] = { id = a.id, text = a.text, key = a.key, off = not allowed(a.id) } end
    return out
  elseif phase == "result" then
    return { { id = "next", text = "NEXT HAND" } }
  elseif phase == "broke" then
    return { { id = "refill", text = "REFILL " .. S.START_BANK } }
  end
  return {}
end

local function press(id)
  if id == "less" then setBet(-1)
  elseif id == "more" then setBet(1)
  elseif id == "deal" then deal()
  elseif id == "next" then newRound()
  elseif id == "refill" then refill()
  elseif id ~= "bet" then doAction(id) end
end

-- =========================================================
-- Callback dello stato
-- =========================================================
local function preparePreview(kind)
  saving = false
  shoe = Logic.newShoe(love.math.newRandomGenerator(7))
  bank = 1000
  if kind == "bet" then return end
  -- una mano già servita: 10 e 6 contro un 9 del banco
  hands = { { cards = { { r = 10, s = 3 }, { r = 6, s = 1 } }, bet = 25 } }
  dealer = { { r = 9, s = 2 }, { r = 12, s = 4 } }
  bank = 975
  for _, h in ipairs(hands) do for _, c in ipairs(h.cards) do born[c] = -10 end end
  for _, c in ipairs(dealer) do born[c] = -10 end
  active, phase = 1, "turn"
  tip = true
  if kind == "result" then
    hands = { { cards = { { r = 8, s = 3 }, { r = 8, s = 2 }, { r = 3, s = 4 } }, bet = 25, split = true, done = true },
      { cards = { { r = 8, s = 1 }, { r = 1, s = 4 } }, bet = 25, split = true, done = true } }
    dealer = { { r = 9, s = 2 }, { r = 12, s = 4 } }
    for _, h in ipairs(hands) do for _, c in ipairs(h.cards) do born[c] = -10 end end
    bank = 950
    finish()
    phaseTime = 5
  elseif kind == "pause" then
    phase = "pause"; resumePhase = "turn"
    Pause.open()
  end
end

function M.enter(previousState, params)
  mode = params.mode or "play"
  saving = mode ~= "demo"
  print("Entered state: blackjack play (" .. mode .. ")")
  shoe = Logic.newShoe(love.math.newRandomGenerator(love.math.random(1, 2 ^ 30)))
  bank = (saving and Scores.best.bank) or S.START_BANK
  betIdx = S.DEFAULT_BET
  hands, dealer, holeUp, active = nil, {}, false, 0
  queue, queueTime = {}, 0
  born, now = setmetatable({}, { __mode = "k" }), 0
  focus, tip, demoTime, roundNet = 4, params.tip or false, 0, 0
  phase, phaseTime = "bet", 0
  if bank < S.BETS[1] then phase = "broke" end
  if params.preview then preparePreview(params.preview) end
end

local function togglePause()
  if phase == "pause" then
    phase = resumePhase
  elseif phase ~= "broke" then
    resumePhase = phase
    phase = "pause"
    Pause.open()
  else
    return
  end
  Sfx.play("select", phase == "pause" and 0.7 or 1)
end

local function pauseAction(a)
  if a == "resume" then togglePause()
  elseif a == "restart" then
    Sfx.play("select")
    StateManager.switch(M, { mode = mode, tip = tip })
  elseif a == "menu" then
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
  end
end

function M.update(dt)
  if phase == "pause" then return end
  now = now + dt
  phaseTime = phaseTime + dt
  if #queue > 0 then
    queueTime = queueTime + dt
    if queueTime >= S.DEAL_STEP then
      queueTime = 0
      table.remove(queue, 1)()
    end
    return
  end
  queueTime = S.DEAL_STEP * 0.6
  if mode == "demo" then
    demoTime = demoTime + dt
    if phase == "bet" and demoTime > S.DEMO_STEP then demoTime = 0; deal()
    elseif phase == "turn" and demoTime > S.DEMO_STEP then
      demoTime = 0
      local h = current()
      if h then doAction(Logic.strategy(h, dealer[1], hands, bank)) end
    elseif phase == "result" and phaseTime > S.DEMO_PAUSE then demoTime = 0; newRound()
    elseif phase == "broke" then refill() end
  end
end

-- =========================================================
-- Disegno
-- =========================================================
local function drawCard(G, c, x, y, faceUp)
  local b = born[c] or -10
  local k = math.min(1, (now - b) / S.SLIDE_TIME)
  k = 1 - (1 - k) * (1 - k)
  local sx, sy = G.shoe[1], G.shoe[2]
  local cx, cy = sx + (x - sx) * k, sy + (y - sy) * k
  if faceUp and k > 0.5 then Cards.face(c, cx, cy, G.cw, G.ch) else Cards.back(cx, cy, G.cw, G.ch) end
end

local RESULT = { blackjack = "BLACKJACK", win = "WIN", push = "PUSH", lose = "LOSE", bust = "BUST" }

local function totalText(cards, hidden)
  if hidden then return tostring(Logic.points(cards[1]) == 1 and 11 or Logic.points(cards[1])) .. " + ?" end
  local t, soft = Logic.total(cards)
  if #cards == 2 and t == 21 then return "BLACKJACK" end
  if t > 21 then return t .. " BUST" end
  return (soft and "SOFT " or "") .. t
end

local function brackets(x, y, w, h, color)
  local l, p = 9, 5
  x, y, w, h = x - p, y - p, w + 2 * p, h + 2 * p
  love.graphics.setColor(color)
  love.graphics.setLineWidth(2.5)
  love.graphics.line(x, y + l, x, y, x + l, y)
  love.graphics.line(x + w - l, y, x + w, y, x + w, y + l)
  love.graphics.line(x, y + h - l, x, y + h, x + l, y + h)
  love.graphics.line(x + w - l, y + h, x + w, y + h, x + w, y + h - l)
  love.graphics.setLineWidth(1)
end

local function drawTable(G)
  -- il sabot in alto a destra
  Cards.back(G.shoe[1], G.shoe[2], G.cw, G.ch)
  Ui.text(string.format("SHOE %d", #shoe.cards), G.shoe[1] - 20, G.shoe[2] + G.ch + 4, Ui.C.mid, Fonts.tiny, "center", G.cw + 40)
  -- la banca in alto a sinistra
  Ui.text("BANK", G.fx + 18, G.fy + 16, Ui.C.mid, Fonts.tiny)
  Ui.text(tostring(bank), G.fx + 18, G.fy + 30, Ui.C.ink, Fonts.bold)
  if hands then
    local staked = 0
    for _, h in ipairs(hands) do staked = staked + h.bet end
    Ui.text("ON TABLE " .. staked, G.fx + 18, G.fy + 54, Ui.C.mid, Fonts.tiny)
  end

  -- il banco
  local cx = G.fx + G.fw / 2
  local spots = handSpots(G, dealer, G.fx, G.fw, G.dealerY)
  if #dealer > 0 then
    Ui.text("DEALER  " .. totalText(dealer, not holeUp), G.fx, G.dealerY - 20, Ui.C.mid, Fonts.tiny, "center", G.fw)
  else
    Ui.text("DEALER STANDS ON 17 · BLACKJACK PAYS 3:2", G.fx, G.dealerY + G.ch / 2 - 8, Ui.C.mid, Fonts.tiny, "center", G.fw)
  end
  for i, c in ipairs(dealer) do drawCard(G, c, spots[i][1], spots[i][2], i ~= 2 or holeUp) end

  -- le mani del giocatore
  if not hands then
    if phase == "bet" then
      Dot.drawCentered(tostring(bet()), cx, G.playerY + 10, 5, Ui.C.accent, Ui.C.ghost)
      Ui.text(Platform.touch and "TAP + / - TO BET, THEN DEAL" or "←/→ BET · ENTER DEAL", G.fx, G.playerY + 56,
        Ui.C.mid, Fonts.tiny, "center", G.fw)
    elseif phase == "broke" then
      Dot.drawCentered("BROKE", cx, G.playerY, 5, Ui.C.accent, Ui.C.ghost)
      Ui.text("OUT OF CHIPS · TAKE " .. S.START_BANK .. " MORE", G.fx, G.playerY + 46, Ui.C.mid, Fonts.tiny, "center", G.fw)
    end
    return
  end
  for i, h in ipairs(hands) do
    local x0, w = handBox(G, i)
    local hs = handSpots(G, h.cards, x0, w, G.playerY)
    local label = #h.cards > 0 and totalText(h.cards) or ""
    local color = (i == active and phase == "turn") and Ui.C.accent or Ui.C.mid
    Ui.text(label, x0, G.playerY - 20, color, Fonts.tiny, "center", w)
    for j, c in ipairs(h.cards) do drawCard(G, c, hs[j][1], hs[j][2], true) end
    local by = G.playerY + G.ch + 2 * #h.cards + 6
    if h.result then
      local net = h.payout - h.bet
      local txt = RESULT[h.result] .. (net ~= 0 and string.format(" %+d", net) or "")
      Ui.text(txt, x0, by, (net > 0) and Ui.C.accent or Ui.C.ink, Fonts.small, "center", w)
    else
      Ui.text("BET " .. h.bet .. (h.doubled and " x2" or ""), x0, by, Ui.C.mid, Fonts.tiny, "center", w)
    end
    if i == active and phase == "turn" and #hands > 1 and #h.cards > 0 then
      local last = hs[#hs]
      brackets(hs[1][1], hs[1][2], last[1] - hs[1][1] + G.cw, last[2] - hs[1][2] + G.ch, Ui.C.accent)
    end
  end
end

local function drawButtons(G)
  local list = buttonList()
  buttons = {}
  local n = #list
  if n == 0 then return end
  local gap = 10
  local maxW = Screen.portrait and 999 or 150
  local bw = math.min(maxW, (G.fw - 36 - (n - 1) * gap) / n)
  if n == 1 then bw = math.min(G.fw - 36, 260) end
  local x = G.fx + (G.fw - (n * bw + (n - 1) * gap)) / 2
  local best = tip and phase == "turn" and current() and Logic.strategy(current(), dealer[1], hands, bank)
  for i, b in ipairs(list) do
    local r = { x = x, y = G.btnY, w = bw, h = G.btnH, id = b.id }
    buttons[i] = r
    local focused = (i == focus) and not Platform.touch
    if b.off then
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", x + 0.5, G.btnY + 0.5, bw - 1, G.btnH - 1, 6)
      Ui.text(b.text, x, G.btnY + G.btnH / 2 - 8, Ui.C.line, Fonts.small, "center", bw)
    elseif b.passive then
      Ui.text(b.text, x, G.btnY + G.btnH / 2 - 8, Ui.C.ink, Fonts.small, "center", bw)
    else
      love.graphics.setColor(focused and Ui.C.accent or Ui.C.ink)
      love.graphics.rectangle("fill", x, G.btnY, bw, G.btnH, 6)
      Ui.text(b.text, x, G.btnY + G.btnH / 2 - 8, Ui.C.white, Fonts.small, "center", bw)
      if b.key and not Platform.touch then
        Ui.text(b.key, x + 6, G.btnY + 3, Ui.alpha(Ui.C.white, 0.6), Fonts.tiny)
      end
    end
    if best == b.id then
      brackets(x, G.btnY, bw, G.btnH, Ui.alpha(Ui.C.accent, 0.6 + 0.4 * math.sin(Ui.time * 8)))
    end
    x = x + bw + gap
  end
end

function M.draw()
  local chips
  if mode == "demo" then chips = { { "DEMO", true }, { "PAUSE", phase == "pause" } }
  else chips = { { "TIP", tip }, { "PAUSE", phase == "pause" } } end
  local status
  if phase == "result" then
    status = roundNet > 0 and string.format("YOU WIN %+d", roundNet) or roundNet < 0 and string.format("YOU LOSE %d", -roundNet) or "PUSH"
  else
    status = string.format("BANK %d · BET %d", bank, bet())
  end
  Ui.header("BLACKJACK", chips, status, phase == "turn")
  Ui.panel()
  local G = geom()
  if phase == "pause" then
    Pause.draw("BLACKJACK · BANK " .. bank)
  else
    drawTable(G)
    drawButtons(G)
  end
  local peak = math.max(stat("peak"), bank, 1)
  local keys = mode == "demo" and { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
    or phase == "bet" and { { "←/→", "BET" }, { "ENTER", "DEAL" }, { "T", "TIP" }, { "P", "PAUSE" } }
    or { { "H", "HIT" }, { "S", "STAND" }, { "D", "DOUBLE" }, { "X", "SPLIT" }, { "T", "TIP" } }
  Ui.footer(
    { { math.min(1, bank / peak), "ink", "BANK", bank >= 10000 and string.format("%dK", math.floor(bank / 1000)) or tostring(bank) },
      { (betIdx - 1) / (#S.BETS - 1), "mid", "BET", tostring(bet()) },
      { #shoe.cards / (Logic.DECKS * 52), "white", "SHOE", tostring(#shoe.cards) },
      Ui.volumeKnob() },
    keys, mode ~= "demo" and { { "TAP", "BUTTONS" } } or nil)
end

-- =========================================================
-- Tastiera e mouse
-- =========================================================
function M.keypressed(key)
  if Ui.volumeKey(key) then return end
  if key == "escape" then
    if Platform.touch and mode ~= "demo" and phase ~= "pause" and phase ~= "bet" and phase ~= "broke" then togglePause() return end
    Sfx.play("select", 0.5)
    StateManager.switch(Registry.menu)
    return
  end
  if key == "p" then togglePause() return end
  if phase == "pause" then pauseAction(Pause.keypressed(key)) return end
  if mode == "demo" then return end
  if key == "t" then tip = not tip; Sfx.play("move") return end
  local list = buttonList()
  if phase == "bet" and (key == "left" or key == "a" or key == "down") then setBet(-1) return end
  if phase == "bet" and (key == "right" or key == "d" or key == "up") then setBet(1) return end
  if key == "left" or key == "a" then focus = (focus - 2) % math.max(1, #list) + 1; Sfx.play("move")
  elseif key == "right" then focus = focus % math.max(1, #list) + 1; Sfx.play("move")
  elseif key == "return" or key == "kpenter" or key == "space" then
    if phase == "bet" then deal()
    elseif phase == "result" then if phaseTime > 0.4 then newRound() end
    elseif phase == "broke" then refill()
    elseif list[focus] then press(list[focus].id) end
  elseif phase == "turn" then
    local map = { h = "hit", s = "stand", d = "double", x = "split" }
    if map[key] then doAction(map[key]) end
  end
end

function M.mousepressed(x, y, button, istouch)
  if button ~= 1 then return end
  local chip = Ui.chipTextAt(x, y)
  if chip == "PAUSE" then togglePause() return end
  if chip == "TIP" then tip = not tip; Sfx.play("move") return end
  if phase == "pause" then pauseAction(Pause.mousepressed(x, y)) return end
  if mode == "demo" then return end
  for i, b in ipairs(buttons) do
    if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
      focus = i
      press(b.id)
      return
    end
  end
  if phase == "result" and phaseTime > 0.4 then newRound() end
end

return M
