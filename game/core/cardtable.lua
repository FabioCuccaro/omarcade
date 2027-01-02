-- =========================================================
-- core/cardtable.lua
-- Il "tavolo" comune dei giochi di carte più nuovi (Spider, Pyramid,
-- TriPeaks...): scheda del launcher, menu, pausa, scivolare delle
-- carte, tocco / trascinamento / frecce, tabellone di fine mano.
-- Il gioco scrive solo le regole (logic.lua) e il suo tavolo (play.lua).
--
-- init.lua:
--   return require("core.cardtable").game({
--     id, title, info, rules,            -- come ogni scheda
--     icon = { {r=, s=}, ... },          -- le carte dell'icona
--     menu = { tagline, modes, mode, modeLabel, decor, play, demo },
--     stats = function(rec) return riga1, riga2 end,
--     cells = function(rec) return { { "WON", 3 }, ... } end,
--     def = "games.<id>.play",           -- la tabella qui sotto
--   })
--
-- play.lua restituisce una tabella (T è il tavolo, G la geometria):
--   portrait / landscape / table         -- come per ogni stato
--   new(T)          prepara la partita in T.s (caso: T.rng)
--   draw(T, G)      disegna con T:card, T:slot, T:zone, T:button
--   tap(T, id)      una zona è stata scelta (tocco, clic o Invio)
--   drop(T, a, b)   trascinamento dalla zona a alla zona b
--   cpu(T)          true se ora tocca al computer
--   auto(T)         una mossa del computer (o della demo)
--   settle(T)       chiamata quando finisce una T:hold(secondi)
--   board(T)        { title, lines, foot } se c'è un tabellone
--   next(T)         si va avanti dopo il tabellone
--   chips(T), chip(T, testo), status(T), knobs(T), key(T, tasto), keys
--   undo = true     se il gioco usa T:push() / T:undo()
--   newGame = true  se la pausa deve offrire NEW GAME accanto a RESTART
-- Suoni comuni: ct_deal ct_card ct_move ct_good ct_bad ct_win ct_lose
-- =========================================================

local StateManager = require("core.state_manager")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Pause        = require("core.pause")
local Dot          = require("core.dotfont")
local Cards        = require("core.cards")
local Platform     = require("core.platform")
local History      = require("core.history")
local LevelScores  = require("core.levelscores")
local CardMenu     = require("core.cardmenu")

local M = {}

local STEP, DEMO_NEXT = 0.6, 3

local function sounds()
  Sfx.define("ct_deal", Sfx.arp({ 392, 523, 659 }, 0.04, Sfx.tri), 523, "tri")
  Sfx.define("ct_card", Sfx.click(0.04), 1300, "noise")
  Sfx.define("ct_move", Sfx.pluck(220, 0.09, Sfx.tri, 0.6), 220, "tri")
  Sfx.define("ct_good", Sfx.bell(523, 0.3), 523, "fm")
  Sfx.define("ct_bad",  Sfx.pluck(110, 0.12, Sfx.square, 0.2), 110, "square")
  Sfx.define("ct_win",  Sfx.arp({ 523, 659, 784, 1047, 1319 }, 0.07, Sfx.tri), 1047, "tri")
  Sfx.define("ct_lose", Sfx.arp({ 392, 330, 262 }, 0.1, Sfx.tri), 262, "tri")
end

-- Mescola una lista con il generatore del gioco
function M.shuffle(list, rng)
  for i = #list, 2, -1 do
    local j = rng:random(i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end

-- =========================================================
-- Lo stato PLAY
-- =========================================================
local function playState(def, title, Reg, rec)
  local T = { rec = rec }
  local S = { portrait = def.portrait, landscape = def.landscape, table = def.table }

  local pos = {}                       -- [chiave carta] = { x, y } dove si vede ora
  local zones, drawn, late = {}, {}, {}
  local press, focus, kb
  local paused, clock, holdLeft
  local lastMouse = { x = -1, y = -1 }

  -- ---------- cose che il gioco usa ----------
  function T:get(k) return rec.best[k] or 0 end
  function T:set(k, v) if self.saving then rec.set(k, v) end end
  function T:add(k, n) self:set(k, self:get(k) + (n or 1)) end
  -- record "più alto è meglio"
  function T:high(k, v)
    if not self.saving or v <= self:get(k) then return false end
    rec.set(k, v)
    return true
  end
  function T:cpuTurn() return self.mode == "demo" or (def.cpu and def.cpu(self)) or false end
  function T:hold(seconds) holdLeft = seconds; clock = 0 end
  function T:holding() return holdLeft ~= nil end
  function T:push() if self.hist then self.hist:push(self.s) end end
  function T:undo()
    if not self.hist then return false end
    local s = self.hist:undo()
    if not s then Sfx.play("ct_bad") return false end
    self.s, self.sel, holdLeft = s, nil, nil
    Sfx.play("ct_move")
    return true
  end
  function T:bad(msg) Sfx.play("ct_bad"); if msg then Ui.toast(msg) end end

  -- Una zona da toccare. opt.drag = carte che si possono trascinare
  function T:zone(id, x, y, w, h, opt)
    zones[#zones + 1] = { id = id, x = x, y = y, w = w, h = h, drag = opt and opt.drag }
  end

  -- Una carta: scivola da dov'era a (x, y).
  -- opt: down (coperta), dim, from = {x, y} (da dove entra), mark
  function T:card(c, x, y, w, h, opt)
    opt = opt or {}
    local key = c.k or c
    local p = pos[key]
    if not p then
      local f = opt.from
      p = { x = f and f[1] or x, y = f and f[2] or y }
      pos[key] = p
    end
    p.tx, p.ty = x, y
    drawn[key] = true
    local e = { c = c, p = p, w = w, h = h, down = opt.down, dim = opt.dim, mark = opt.mark }
    local moving = math.abs(p.x - x) + math.abs(p.y - y) > 2
    local dragged = press and press.dragging and press.set[key]
    if moving or dragged then
      e.dragged = dragged
      late[#late + 1] = e
    else
      self:paint(e, p.x, p.y)
    end
  end

  function T:paint(e, x, y)
    if e.down then Cards.back(x, y, e.w, e.h)
    else Cards.face(e.c, x, y, e.w, e.h, e.dim) end
    if e.mark then
      love.graphics.setColor(Ui.C.accent)
      love.graphics.setLineWidth(2.5)
      love.graphics.rectangle("line", x - 2, y - 2, e.w + 4, e.h + 4, 6)
      love.graphics.setLineWidth(1)
    end
  end

  function T:slot(x, y, w, h, mark) Cards.slot(x, y, w, h, mark) end

  -- Un pulsante sul tavolo (è una zona: si tocca o si sceglie con le frecce)
  function T:button(id, label, x, y, w, h, on)
    love.graphics.setColor(on and Ui.C.accent or Ui.C.white)
    love.graphics.rectangle("fill", x, y, w, h, 6)
    if not on then
      love.graphics.setColor(Ui.C.line)
      love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 6)
    end
    Ui.text(label, x, y + h / 2 - 8, on and Ui.C.white or Ui.C.ink, Fonts.small, "center", w)
    self:zone(id, x, y, w, h)
  end

  -- ---------- giochi con la mano in basso e gli avversari attorno ----------
  -- Misura delle carte di una mano, per il display di adesso
  function T:handSize(G)
    local ch = math.floor(math.min(G.fh * 0.23, G.fw / (G.tall and 5.6 or 9.5), 130))
    return math.floor(ch * 64 / 92), ch
  end

  -- La tua mano in basso. Zone "h1".."hn". opt: lift(i, c), dim(i, c), from
  -- In verticale, con più di 7 carte, su due file (si vedono i semi).
  -- Restituisce la y della mano e il posto di ogni carta { x, y, w }.
  function T:hand(G, cards, opt)
    opt = opt or {}
    local cw, ch = self:handSize(G)
    local n = #cards
    local rows = (G.tall and n > 7) and 2 or 1
    local per = math.ceil(n / rows)
    local step = per > 1 and math.min(cw + 4, (G.fw - 30 - cw) / (per - 1)) or 0
    local bottom = math.floor(G.fy + G.fh - ch - (G.tall and 24 or 10))
    local top = bottom - (rows - 1) * (ch + 10)
    local spots = {}
    for i, c in ipairs(cards) do
      local row = math.floor((i - 1) / math.max(1, per))
      local col, count = (i - 1) % math.max(1, per), math.min(per, n - row * per)
      local cx = math.floor(G.cx - (cw + (count - 1) * step) / 2 + col * step)
      local cy = top + row * (ch + 10)
      local w = col == count - 1 and cw or math.min(cw, step)
      spots[i] = { x = cx, y = cy, w = w, h = ch }
      cy = cy - (opt.lift and opt.lift(i, c) or 0)
      self:card(c, cx, cy, cw, ch, { dim = opt.dim and opt.dim(i, c) or nil, from = opt.from })
      self:zone("h" .. i, cx, cy, w, ch)
    end
    return top, spots
  end

  -- Un avversario: mazzetto coperto, nome e punti. at = "left" | "top" | "right"
  function T:seat(G, at, name, info, n, active)
    local cw, ch = self:handSize(G)
    local w, h = math.floor(cw * 0.55), math.floor(ch * 0.55)
    local x, y
    if at == "left" then x, y = G.fx + 20, math.floor(G.fy + G.fh * 0.36)
    elseif at == "right" then x, y = G.fx + G.fw - 20 - w - 12, math.floor(G.fy + G.fh * 0.36)
    else x, y = math.floor(G.cx - w - 20), G.fy + 10 end
    for i = 1, math.min(4, math.ceil(n / 3)) do Cards.back(x + (i - 1) * 3, y - (i - 1) * 2, w, h) end
    local color = active and Ui.C.accent or Ui.C.ink
    if at == "top" then
      Ui.text(name, x + w + 24, y + 8, color, Fonts.small)
      Ui.text(info, x + w + 24, y + 28, Ui.C.mid, Fonts.tiny)
    else
      local tx = at == "left" and x - 6 or x + w + 18 - 120
      Ui.text(name, tx, y + h + 8, color, Fonts.small, at == "right" and "right" or "left", 120)
      Ui.text(info, tx, y + h + 28, Ui.C.mid, Fonts.tiny, at == "right" and "right" or "left", 120)
    end
    return x, y
  end

  -- La geometria del display
  local function geom()
    local fx, fy, fw, fh = Screen.field()
    return { fx = fx, fy = fy, fw = fw, fh = fh, cx = fx + fw / 2, cy = fy + fh / 2, tall = Screen.portrait }
  end

  -- ---------- partita ----------
  local function start(seed)
    T.seed = seed or love.math.random(1, 999999)
    T.rng = love.math.newRandomGenerator(T.seed)
    T.sel, T.s, T.hist = nil, nil, nil
    pos, zones, press, focus = {}, {}, nil, nil
    paused, clock, holdLeft = false, 0, nil
    def.new(T)
    if def.undo then T.hist = History.new(T.s, nil, 300) end
    Sfx.play("ct_deal")
  end

  -- una partita nuova (dopo il tabellone di fine)
  function T:again() start() end

  function S.enter(prev, params)
    T.mode, T.level, T.saving = params.mode or "play", params.level or 1, params.mode ~= "demo" and not params.preview
    print("Entered state: " .. title:lower() .. " play (" .. T.mode .. ")")
    lastMouse.x, lastMouse.y = Screen.mouse()
    kb = false
    start(params.preview and 7 or params.seed)
    if params.preview then
      local n = def.previewSteps or 12
      for _ = 1, n do
        if holdLeft then holdLeft = nil; if def.settle then def.settle(T) end end
        if def.board and def.board(T) then break end
        def.auto(T)
      end
      if holdLeft then holdLeft = nil; if def.settle then def.settle(T) end end
      if params.preview == "pause" then paused = true; Pause.open({ newGame = def.newGame })
      elseif params.preview == "over" then
        for _ = 1, 3000 do
          if def.board and def.board(T) then break end
          if holdLeft then holdLeft = nil; if def.settle then def.settle(T) end end
          def.auto(T)
        end
      end
    end
  end

  function S.leave() if def.leave then def.leave(T) end end

  local function togglePause()
    paused = not paused
    press = nil
    if paused then Pause.open({ newGame = def.newGame }) end
    Sfx.play("select", paused and 0.7 or 1)
  end

  local function toMenu()
    Sfx.play("select", 0.5)
    StateManager.switch(Reg.menu)
  end

  local function pauseAction(a)
    if a == "resume" then togglePause()
    elseif a == "restart" or a == "new" then
      if def.leave then def.leave(T) end
      Sfx.play("select")
      start(a == "restart" and T.seed or nil)
    elseif a == "menu" then toMenu()
    end
  end

  local function zoneAt(x, y, skip)
    for i = #zones, 1, -1 do
      local z = zones[i]
      if z.id ~= skip and x >= z.x and x < z.x + z.w and y >= z.y and y < z.y + z.h then return z end
    end
  end

  local function release(mx, my)
    local p = press
    press = nil
    if p.dragging then
      -- le carte restano dove sono state lasciate, poi scivolano al posto
      for key, o in pairs(p.set) do
        if pos[key] then pos[key].x, pos[key].y = o.x + mx - p.x0, o.y + my - p.y0 end
      end
      local z = zoneAt(mx, my, p.id)
      if z and def.drop then def.drop(T, p.id, z.id) end
    else
      def.tap(T, p.id)
    end
  end

  function S.update(dt)
    if paused then return end
    local k = 1 - math.exp(-dt * 18)
    for _, p in pairs(pos) do
      if p.tx then p.x, p.y = p.x + (p.tx - p.x) * k, p.y + (p.ty - p.y) * k end
    end
    local mx, my = Screen.mouse()
    if mx ~= lastMouse.x or my ~= lastMouse.y then lastMouse.x, lastMouse.y = mx, my; kb = false end
    if press then
      if Screen.down() then
        if not press.dragging and press.cards and math.abs(mx - press.x0) + math.abs(my - press.y0) > 8 then
          press.dragging = true
          T.sel = nil
          press.set = {}
          for _, c in ipairs(press.cards) do
            local p = pos[c.k or c]
            if p then press.set[c.k or c] = { x = p.x, y = p.y } end
          end
        end
      else
        release(mx, my)
      end
      return
    end
    local board = def.board and def.board(T)
    if board then
      clock = clock + dt
      if T.mode == "demo" and clock > DEMO_NEXT then clock = 0; def.next(T) end
      return
    end
    if def.update then def.update(T, dt) end
    if holdLeft then
      holdLeft = holdLeft - dt
      if holdLeft <= 0 then holdLeft = nil; clock = 0; if def.settle then def.settle(T) end end
      return
    end
    if T:cpuTurn() then
      clock = clock + dt
      if clock >= (def.step or STEP) then clock = 0; def.auto(T) end
    else
      clock = 0
    end
  end

  -- ---------- disegno ----------
  local function drawBoard(G, b)
    local w = math.min(G.fw - 40, 440)
    local h = 64 + #b.lines * 24 + 34
    local x, y = G.cx - w / 2, G.fy + (G.fh - h) / 2
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.97))
    love.graphics.rectangle("fill", x, y, w, h, 4)
    love.graphics.setColor(Ui.C.line)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 4)
    Dot.drawCentered(b.title, G.cx, y + 14, 4, Ui.C.ink, Ui.C.ghost)
    for i, l in ipairs(b.lines) do
      local text, hot = l, false
      if type(l) == "table" then text, hot = l[1], true end
      Ui.text(text, x, y + 50 + (i - 1) * 24, hot and Ui.C.accent or Ui.C.ink, Fonts.small, "center", w)
    end
    local foot = T.mode == "demo" and "AGAIN IN A MOMENT"
      or (Platform.touch and "TAP  " or "ENTER  ") .. (b.foot or "NEW GAME")
    Ui.text(foot, x, y + h - 26, Ui.C.mid, Fonts.tiny, "center", w)
  end

  function S.draw()
    local chips = {}
    if T.mode == "demo" then chips[1] = { "DEMO", true }
    elseif def.chips then for _, c in ipairs(def.chips(T)) do chips[#chips + 1] = c end end
    chips[#chips + 1] = { "PAUSE", paused }
    local status, led = def.status(T)
    Ui.header(title, chips, status, led)
    Ui.panel()
    local G = geom()
    if paused then
      Pause.draw(title .. " · " .. status)
    else
      zones, drawn, late = {}, {}, {}
      def.draw(T, G)
      local mx, my = Screen.mouse()
      for _, e in ipairs(late) do
        local x, y = e.p.x, e.p.y
        if e.dragged and press and press.set then
          x, y = e.dragged.x + mx - press.x0, e.dragged.y + my - press.y0
        end
        T:paint(e, x, y)
      end
      for key in pairs(pos) do if not drawn[key] then pos[key] = nil end end
      local b = def.board and def.board(T)
      if b then
        drawBoard(G, b)
      elseif kb and focus then
        for _, z in ipairs(zones) do
          if z.id == focus then
            love.graphics.setColor(Ui.C.ink)
            love.graphics.setLineWidth(2.5)
            love.graphics.rectangle("line", z.x - 4, z.y - 4, z.w + 8, z.h + 8, 7)
            love.graphics.setLineWidth(1)
            break
          end
        end
      end
    end
    local knobs = def.knobs(T)
    knobs[#knobs + 1] = Ui.volumeKnob()
    local keys = T.mode == "demo" and { { "P", "PAUSE" }, { "-/+", "VOL" }, { "ESC", "MENU" } }
      or def.keys or { { "ARROWS", "MOVE" }, { "ENTER", "OK" }, { "P", "PAUSE" }, { "ESC", "MENU" } }
    Ui.footer(knobs, keys, T.mode ~= "demo" and (def.taps or { { "TAP", "PLAY" } }) or nil)
  end

  -- ---------- comandi ----------
  -- Le frecce saltano alla zona più vicina in quella direzione
  local function moveFocus(dx, dy)
    local from
    for _, z in ipairs(zones) do if z.id == focus then from = z end end
    if not from or not kb then
      kb = true
      if not from then focus = zones[#zones] and zones[#zones].id end
      return
    end
    local fx, fy = from.x + from.w / 2, from.y + from.h / 2
    local best, bestV
    for _, z in ipairs(zones) do
      local x, y = z.x + z.w / 2 - fx, z.y + z.h / 2 - fy
      local along, across = x * dx + y * dy, math.abs(x * dy) + math.abs(y * dx)
      if z ~= from and along > 4 then
        local v = along + across * 2.5
        if not bestV or v < bestV then best, bestV = z, v end
      end
    end
    if best then focus = best.id; Sfx.play("move") end
  end

  local function advance()
    if clock > 0.5 then clock = 0; def.next(T) end
  end

  local ARROWS = { left = { -1, 0 }, right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 },
    a = { -1, 0 }, d = { 1, 0 }, w = { 0, -1 }, s = { 0, 1 } }

  function S.keypressed(key)
    if Ui.volumeKey(key) then return end
    if key == "escape" then
      if Platform.touch and T.mode ~= "demo" and not paused then togglePause() return end
      toMenu()
      return
    end
    if key == "p" then togglePause() return end
    if paused then pauseAction(Pause.keypressed(key)) return end
    if T.mode == "demo" then return end
    if def.key and def.key(T, key) then return end
    if def.board and def.board(T) then
      if key == "return" or key == "kpenter" or key == "space" then advance() end
      return
    end
    if ARROWS[key] then moveFocus(ARROWS[key][1], ARROWS[key][2])
    elseif (key == "return" or key == "kpenter" or key == "space") and focus then
      kb = true
      for _, z in ipairs(zones) do
        if z.id == focus then def.tap(T, focus) break end
      end
    end
  end

  function S.mousepressed(x, y, button, istouch)
    if button ~= 1 then return end
    local chip = Ui.chipTextAt(x, y)
    if chip == "PAUSE" then togglePause() return end
    if paused then pauseAction(Pause.mousepressed(x, y)) return end
    if T.mode == "demo" then return end
    if chip and def.chip then def.chip(T, chip) return end
    if def.board and def.board(T) then advance() return end
    kb = false
    local z = zoneAt(x, y)
    if z then
      focus = z.id
      press = { id = z.id, x0 = x, y0 = y, cards = z.drag }
    end
  end

  return S
end

-- =========================================================
-- La scheda del gioco (launcher)
-- =========================================================
function M.game(cfg)
  local Reg = {}
  local rec = LevelScores.new(cfg.id .. "-record.txt")
  local rules = { { "ANY GAME", "P pause · ESC menu · arrows + ENTER" } }
  local Game = { id = cfg.id, title = cfg.title, info = cfg.info, category = "cards", rules = cfg.rules or rules }

  local function menuState()
    local m = cfg.menu
    return CardMenu.new({
      title = cfg.title, tagline = m.tagline, portrait = m.portrait ~= false,
      items = {
        { id = "play",  tag = "PLAY",  text = m.play },
        { id = "demo",  tag = "DEMO",  text = m.demo },
        { id = "rules", tag = "RULES", text = "How to play · keys" },
        { id = "back",  tag = "BACK",  text = "Back to the game collection" },
      },
      modes = m.modes, mode = m.mode, modeLabel = m.modeLabel, decor = m.decor,
      stats = function() return cfg.stats(rec.best) end,
      cells = function() return cfg.cells(rec.best) end,
      knob = function()
        local g, w = rec.best.games or 0, rec.best.wins or 0
        return { g > 0 and w / g or 0, "white", "WON", g > 0 and string.format("%d%%", math.floor(100 * w / g + 0.5)) or "--" }
      end,
      choose = function(id, level) StateManager.switch(Reg.play, { mode = id, level = level }) end,
    })
  end

  function Game.load()
    sounds()
    rec.load()
    Reg.menu = menuState()
    Reg.play = playState(require(cfg.def), cfg.title, Reg, rec)
  end

  -- opts dai test: { demo = true } | { screen = "play" | "pause" | "over" }
  function Game.start(opts)
    opts = opts or {}
    local scr = opts.screen
    if opts.demo then StateManager.switch(Reg.play, { mode = "demo", level = cfg.menu.mode })
    elseif scr == "play" or scr == "pause" or scr == "over" then
      StateManager.switch(Reg.play, { mode = "play", level = cfg.menu.mode, preview = scr })
    else StateManager.switch(Reg.menu) end
  end

  -- Icona: le carte del gioco a ventaglio, la prima e l'ultima si muovono
  function Game.icon(x, y, w, h)
    local list = cfg.icon
    local ch = math.min(h - 10, w * 0.5)
    local cw = ch * 64 / 92
    local cx, cy = x + w / 2, y + h / 2 + 2
    local wob = math.sin(Ui.time * 2) * 0.04
    for i, c in ipairs(list) do
      local d = i - (#list + 1) / 2
      love.graphics.push()
      love.graphics.translate(cx + d * cw * 0.45, cy + math.abs(d) * 3)
      love.graphics.rotate(d * (0.22 + wob))
      Cards.face(c, -cw / 2, -ch / 2, cw, ch)
      love.graphics.pop()
    end
  end

  return Game
end

return M
