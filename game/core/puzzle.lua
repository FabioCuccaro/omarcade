-- =========================================================
-- core/puzzle.lua
-- Scopo: l'impalcatura comune dei rompicapo a livelli (NONOGRAM,
-- TRIPLET, LINKS, PIPES, HANGMAN, KAKURO, HANOI, PEGS): menu, partita,
-- UNDO/REDO, aiuto, demo, pausa, record e schermata di fine.
-- Il gioco scrive solo le regole (logic.lua, senza love.*) e come si
-- disegna e si tocca la sua griglia (init.lua).
--
--   require("core.puzzle").game(Game, cfg)   -- aggiunge load() e start()
--
-- logic: LEVELS · load(n) -> s, par · solved(s) · lost(s) (facolt.)
--        step(s) -> una mossa giusta (demo e HINT), false se non ce n'è
--        s.moves è il numero che va nel record (meno è meglio)
-- cfg:   logic, hint (riga del menu), demoText, art(cx, y), name(n), par(n)
--        board(s) -> { x, y, w, h } sulla tela 880x360 (colonne: 200)
--        draw(P) la griglia · tap(P, x, y) · drag(P, x, y) · release(P)
--        key(P, key) -> true se l'ha usato
--        stats(P) -> { { "ETICHETTA", valore }, ... } (colonna sinistra)
--        panel(P) e panelTap(P, x, y): colonna destra del gioco (200x360)
--        chips(P) -> pillole in più · chip(P, testo)
--        help / touchHelp · undo = false · time = true (record = secondi)
--        won / lost = parola grande finale · demoWait · update(P, dt)
--        keys = legenda in basso · endTop = fine in una striscia in cima
-- P (passato al gioco): s, level, mode, par, cursor, data, commit()
-- =========================================================

local StateManager = require("core.state_manager")
local L            = require("core.layout")
local Fonts        = require("core.fonts")
local Screen       = require("core.screen")
local Platform     = require("core.platform")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Dot          = require("core.dotfont")
local Arrange      = require("core.arrange")
local Pause        = require("core.pause")
local History      = require("core.history")

local F = {}

local W, SIDE_W, SIDE_H_TALL = 880, 200, 250

local function sounds()
  if F.sounds then return end
  F.sounds = true
  Sfx.define("pz_put",  Sfx.pluck(523, 0.09, Sfx.tri, 0.2),  523, "tri")
  Sfx.define("pz_undo", Sfx.pluck(392, 0.08, Sfx.sine, -0.5), 392, "sine")
  Sfx.define("pz_hint", Sfx.bell(880, 0.3), 880, "fm")
  Sfx.define("pz_good", Sfx.arp({ 523, 784 }, 0.05, Sfx.tri), 784, "tri")
end

local function clock(t) return string.format("%d:%02d", math.floor(t / 60), math.floor(t) % 60) end

local function makePlay(Game, cfg, Scores, menu)
  local Logic = cfg.logic
  local M = { portrait = true }
  local P = { data = {} }
  local hist, phase, phaseTime, paused, isRecord, hints, demoT, dragging, saving
  M.P = P

  local function layout()
    return Arrange.layout(cfg.board(P.s), SIDE_W, Screen.portrait and SIDE_H_TALL or nil)
  end

  local function load(n)
    P.level = n
    P.s, P.par = Logic.load(n)
    P.cursor, P.data, P.clock = nil, {}, 0
    hist = History.new(P.s)
    phase, phaseTime, paused, isRecord, hints, demoT, dragging = "play", 0, false, false, 0, -0.5, false
    saving = P.mode == "play"
    print(string.format("%s: livello %d (%s)", Game.id, n, P.mode))
  end

  local function score() return cfg.time and math.floor(P.clock) or P.s.moves end

  -- Dopo un cambiamento: fotografa per UNDO e guarda se è finita
  local function settle()
    if Logic.solved(P.s) then
      phase, phaseTime = "won", 0
      if saving then saving = false; isRecord = Scores.submit(P.level, score()) end
      Sfx.play("win")
    elseif Logic.lost and Logic.lost(P.s) then
      phase, phaseTime = "lost", 0
      Sfx.play("lose")
    end
  end

  function P.commit(sound)
    hist:push(P.s)
    if sound ~= false then Sfx.play(sound or "pz_put") end
    settle()
  end
  function P.playing() return phase == "play" and not paused end
  function P.over() return phase ~= "play" end

  local function restore(s)
    if not s then Sfx.play("nope") return end
    P.s, P.data, dragging = s, {}, false
    phase = "play"
    Sfx.play("pz_undo")
    settle()
  end
  local function canEdit() return P.mode ~= "demo" and not paused end
  local function undo() if canEdit() and cfg.undo ~= false then restore(hist:undo()) end end
  local function redo() if canEdit() and cfg.undo ~= false then restore(hist:redo()) end end
  local function reset()
    if not canEdit() then return end
    if cfg.undo == false then load(P.level) return end
    if not hist:canUndo() then return end
    restore(hist:reset())
    Ui.toast("RESET · UNDO BRINGS IT BACK", 1.6)
  end

  local function hint()
    if not canEdit() or phase ~= "play" then return end
    if not Logic.step(P.s) then Ui.toast("NO MOVE FROM HERE · UNDO", 1.6); Sfx.play("nope") return end
    hints, P.data = hints + 1, {}
    P.commit("pz_hint")
  end

  local function nextLevel()
    if P.level < Logic.LEVELS and (P.mode == "demo" or P.level + 1 <= Scores.highest() + 1) then
      Sfx.play("select")
      load(P.level + 1)
      return true
    end
    return false
  end

  local function togglePause()
    if phase ~= "play" then return end
    paused, dragging = not paused, false
    if paused then Pause.open() end
    Sfx.play("select", paused and 0.7 or 1)
  end

  local function toMenu()
    Sfx.play("select", 0.5)
    StateManager.switch(menu, { level = P.mode == "play" and P.level or nil })
  end

  local function pauseAction(a)
    if a == "resume" then togglePause()
    elseif a == "restart" then paused = false; reset()
    elseif a == "menu" then toMenu()
    end
  end

  function M.enter(_, params)
    P.mode = params.mode or "play"
    load(params.level or 1)
    local kind = params.preview
    if not kind then return end
    saving = false
    local n = kind == "gameover" and 5000 or 3
    while n > 0 and not Logic.solved(P.s) and Logic.step(P.s) do hist:push(P.s); n = n - 1 end
    if kind == "gameover" then settle(); phaseTime = 10 end
    if kind == "pause" then paused = true; Pause.open() end
  end

  function M.leave() dragging = false end

  local function boardPoint(x, y)
    return Arrange.toBoard(layout(), x - L.FIELD_X, y - L.FIELD_Y)
  end

  function M.update(dt)
    if paused then return end
    phaseTime = phaseTime + dt
    if cfg.update then cfg.update(P, dt) end
    if phase == "play" then P.clock = P.clock + dt end
    if dragging then
      if Screen.down() then
        if phase == "play" then cfg.drag(P, boardPoint(Screen.mouse())) end
      else
        dragging = false
        if cfg.release then cfg.release(P) end
      end
    end
    if P.mode == "demo" then
      if phase ~= "play" then
        if phaseTime > 2 then load(P.level % Logic.LEVELS + 1) end
        return
      end
      demoT = demoT + dt
      if demoT >= (cfg.demoWait or 0.4) then
        demoT = 0
        if Logic.step(P.s) then P.data = {}; P.commit() else load(P.level % Logic.LEVELS + 1) end
      end
    end
  end

  -- ------------------------------------------------- disegno
  local function big(text, y)
    local s = tostring(text)
    Dot.drawCentered(s, SIDE_W / 2, y, #s > 5 and 3 or 4, Ui.C.ink, Ui.C.ghost)
  end

  local function drawLeft()
    local function label(t, y, c) Ui.text(t, 0, y, c or Ui.C.mid, Fonts.tiny, "center", SIDE_W) end
    local y = 6
    label("LEVEL", y)
    big(string.format("%02d", P.level), y + 18)
    y = y + 58
    for _, st in ipairs(cfg.stats(P)) do
      label(st[1], y)
      Ui.text(tostring(st[2]), 0, y + 16, Ui.C.ink, Fonts.bold, "center", SIDE_W)
      y = y + 46
    end
    local best = Scores.best[P.level]
    label(P.mode == "demo" and "DEMO · NO RECORDS" or ("BEST " .. (best and (cfg.time and clock(best) or best) or "--")), y)
    if hints > 0 then label(string.format("%d %s USED", hints, hints == 1 and "HINT" or "HINTS"), y + 18, Ui.C.accent) end
  end

  local function drawEnd()
    local b = cfg.board(P.s)
    local a = math.min(1, phaseTime / 0.4)
    -- endTop: striscia bassa in cima, per non coprire il disegno finito
    local top = cfg.endTop
    local bw, bh = 330, top and 88 or 118
    local x0, y0 = b.x + b.w / 2 - bw / 2, b.y + (top and 0 or b.h / 2 - bh / 2)
    love.graphics.setColor(Ui.alpha(Ui.C.panel, 0.96 * a))
    love.graphics.rectangle("fill", x0, y0, bw, bh, 6)
    love.graphics.setColor(Ui.alpha(Ui.C.line, a))
    love.graphics.rectangle("line", x0 + 0.5, y0 + 0.5, bw - 1, bh - 1, 6)
    local won = phase == "won"
    Dot.drawCentered(won and (cfg.won or "SOLVED") or (cfg.lost or "NO LUCK"), x0 + bw / 2, y0 + (top and 6 or 12), top and 3 or 4,
      Ui.alpha(Ui.C.accent, a))
    local info = cfg.endText and cfg.endText(P) or (cfg.time and ("TIME " .. clock(P.clock))
      or string.format("%d MOVES%s", P.s.moves, P.par and (" · PAR " .. P.par) or ""))
    Ui.text(info, x0, y0 + (top and 34 or 52), Ui.alpha(Ui.C.ink, a), Fonts.small, "center", bw)
    if isRecord and not top then Ui.text("NEW BEST", x0, y0 + 72, Ui.alpha(Ui.C.accent, a), Fonts.tiny, "center", bw) end
    if P.mode ~= "demo" then
      local more = won and P.level < Logic.LEVELS
      local t
      if Platform.touch then t = won and (more and "TAP  NEXT LEVEL" or "TAP  MENU") or "TAP  TRY AGAIN"
      else t = won and (more and "ENTER  NEXT  ·  ESC  MENU" or "ENTER  MENU") or "ENTER  TRY AGAIN  ·  ESC  MENU" end
      Ui.text(t, x0, y0 + (top and 62 or 94), Ui.alpha(Ui.C.mid, a), Fonts.tiny, "center", bw)
    end
  end

  local function chips()
    local list = { { P.mode == "demo" and "DEMO" or "PLAY", true } }
    if P.mode ~= "demo" then
      for _, c in ipairs(cfg.chips and cfg.chips(P) or {}) do list[#list + 1] = c end
      if cfg.undo ~= false then list[#list + 1] = { "UNDO" }; list[#list + 1] = { "REDO" } end
      list[#list + 1] = { "RESET" }; list[#list + 1] = { "HINT" }
    end
    list[#list + 1] = { "PAUSE", paused }
    return list
  end

  function M.draw()
    local status = phase == "won" and (cfg.won or "SOLVED") or string.format("LEVEL %02d", P.level)
    if cfg.time and phase == "play" then status = status .. " · " .. clock(P.clock) end
    Ui.header(Game.title, chips(), status, P.playing())
    Ui.panel()
    love.graphics.push()
    love.graphics.translate(L.FIELD_X, L.FIELD_Y)
    local lay = layout()
    Arrange.push(lay, "left"); drawLeft(); Arrange.pop()
    if cfg.panel then
      Arrange.push(lay, "right")
      love.graphics.translate(W - SIDE_W, 0)
      cfg.panel(P)
      Arrange.pop()
    end
    if not cfg.panel and not Screen.portrait then
      -- dove il gioco non ha un pannello suo, a destra stanno le istruzioni
      Arrange.push(lay, "right")
      local help = P.mode == "demo" and Ui.demoHelp() or (Platform.touch and cfg.touchHelp or cfg.help)
      Ui.text(help or "", W - SIDE_W, 150, Ui.C.mid, Fonts.tiny, "center", SIDE_W)
      Arrange.pop()
    end
    Arrange.push(lay, "board")
    cfg.draw(P)
    if phase ~= "play" then drawEnd() end
    Arrange.pop()
    love.graphics.pop()
    if paused then Pause.draw(string.format("%s · LEVEL %02d", Game.title, P.level)) end
    local keys = P.mode == "demo" and { { "P", "PAUSE" }, { "ESC", "MENU" } }
      or cfg.keys or { { "ARROWS", "MOVE" }, { "R", "RESET" }, { "H", "HINT" }, { "ESC", "MENU" } }
    Ui.footer({ { (P.level - 1) / math.max(1, Logic.LEVELS - 1), "ink", "LVL", string.format("%02d", P.level) },
      Ui.volumeKnob() }, keys, P.mode ~= "demo" and { { "TAP", "PLAY" } } or nil)
  end

  -- ------------------------------------------------- comandi
  local function advance()
    if phaseTime <= 0.6 then return end
    if phase == "lost" then load(P.level)
    elseif not nextLevel() then toMenu() end
  end

  function M.keypressed(key)
    if Ui.volumeKey(key) then return end
    if key == "escape" then
      if Platform.touch and P.mode ~= "demo" and not paused and phase == "play" and hist:canUndo() then togglePause() return end
      toMenu()
      return
    end
    if paused then
      if key == "p" then togglePause() else pauseAction(Pause.keypressed(key)) end
      return
    end
    if P.mode == "demo" then
      if key == "p" then togglePause() end
      return
    end
    -- il gioco ha la precedenza (HANGMAN usa tutte le lettere)
    if phase == "play" and cfg.key and cfg.key(P, key) then return end
    if key == "p" then togglePause()
    elseif key == "u" or key == "z" or key == "backspace" then undo()
    elseif key == "y" then redo()
    elseif key == "r" then reset()
    elseif key == "h" then hint()
    elseif key == "n" then nextLevel()
    elseif phase ~= "play" and (key == "return" or key == "kpenter" or key == "space") then advance()
    end
  end

  function M.mousepressed(x, y, button)
    if button ~= 1 and button ~= 2 then return end
    local chip = Ui.chipTextAt(x, y)
    if paused then
      if chip == "PAUSE" then togglePause() else pauseAction(Pause.mousepressed(x, y)) end
      return
    end
    if chip == "PAUSE" then togglePause() return end
    if P.mode == "demo" then return end
    if chip == "UNDO" then undo()
    elseif chip == "REDO" then redo()
    elseif chip == "RESET" then reset()
    elseif chip == "HINT" then hint()
    elseif chip then if cfg.chip then cfg.chip(P, chip) end
    elseif phase ~= "play" then advance()
    else
      local lay = layout()
      if cfg.panelTap then
        local r, k = lay.right, lay.right.k or 1
        local px = (x - L.FIELD_X - r.x) / k - (W - SIDE_W)
        local py = (y - L.FIELD_Y - r.y) / k
        if px >= 0 and px <= SIDE_W and py >= 0 and py <= 360 then cfg.panelTap(P, px, py) return end
      end
      local bx, by = Arrange.toBoard(lay, x - L.FIELD_X, y - L.FIELD_Y)
      P.button = button
      cfg.tap(P, bx, by)
      dragging = cfg.drag ~= nil and phase == "play"
    end
  end

  return M
end

function F.game(Game, cfg)
  local Logic = cfg.logic
  local Scores = require("core.levelscores").new(Game.id .. "-record.txt")
  local menu, play

  local function value(v) return v and (cfg.time and clock(v) or tostring(v)) or "--" end

  function Game.load()
    sounds()
    Scores.load()
    local pars = {}
    local function par(i)
      if cfg.par then return cfg.par(i) end
      if pars[i] == nil then pars[i] = select(2, Logic.load(i)) or false end
      return pars[i] or nil
    end
    menu = require("core.levelmenu").new({
      title = Game.title, dot = cfg.dot, hint = cfg.hint,
      items = {
        { id = "play", tag = "PLAY", text = "Level by level" },
        { id = "demo", tag = "DEMO", text = cfg.demoText or "Watch the computer solve it" },
        { id = "rules", tag = "RULES", text = "How to play · keys · scoring" },
        { id = "back", tag = "BACK", text = "Back to the game collection" },
      },
      label = "LEVEL",
      count = function() return Logic.LEVELS end,
      open  = function(i) return i <= Scores.highest() + 1 end,
      name  = function(i) return cfg.name and cfg.name(i) or string.format("LEVEL %02d", i) end,
      info  = function(i)
        local p = par(i)
        return p and ("PAR " .. p) or string.format("%d LEVELS", Logic.LEVELS),
          string.format("BEST %s · %d OF %d CLEARED", value(Scores.best[i]), Scores.count(), Logic.LEVELS)
      end,
      cells = function(i)
        local c = { { "BEST", value(Scores.best[i]) }, { "CLEARED", Scores.count() .. " / " .. Logic.LEVELS } }
        if par(i) then table.insert(c, 1, { "PAR", par(i) }) end
        return c
      end,
      knobs = function(i)
        return { { (i - 1) / math.max(1, Logic.LEVELS - 1), "mid", "LVL", string.format("%02d", i) } }
      end,
      art = cfg.art,
      choose = function(id, i) StateManager.switch(play, { mode = id, level = i }) end,
    })
    local enter = menu.enter
    function menu.enter(prev, params)
      if not menu.touched then menu.selection = math.min(Logic.LEVELS, Scores.highest() + 1) end
      if params and params.level then menu.selection = params.level end
      menu.touched = true
      enter(prev, params)
    end
    play = makePlay(Game, cfg, Scores, menu)
    Game.menu, Game.play = menu, play
  end

  -- opts dai test: { demo = true } | { screen = "play" | "pause" | "gameover" }
  function Game.start(opts)
    opts = opts or {}
    if opts.demo then
      StateManager.switch(play, { mode = "demo", level = 1 })
    elseif opts.screen then
      StateManager.switch(play, { mode = "play", level = math.min(opts.level or 6, Logic.LEVELS), preview = opts.screen })
    else
      StateManager.switch(menu)
    end
  end

  return Game
end

return F
