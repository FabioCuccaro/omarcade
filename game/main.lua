-- =========================================================
-- main.lua – OMARCADE, una piccola piattaforma di mini giochi
-- Avvio dalla cartella della repo:  love game
--
-- Come è fatta:
--   core/      il "kit" condiviso: stile (ui, font, display a punti),
--              suoni (sfx), scala della finestra (screen), stati
--   launcher/  la prima schermata: la griglia dei giochi
--   games/     un gioco per cartella (pong, tris, ...)
--
-- main.lua fa solo le cose uguali per tutti: passo fisso a 60 Hz,
-- scala, schermo intero, mouse, opzioni per i test. Il resto lo
-- fanno gli stati, tramite lo State Manager.
-- =========================================================

local StateManager = require("core.state_manager")
local Registry     = require("core.registry")
local L            = require("core.layout")
local Screen       = require("core.screen")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Update       = require("core.update")
local Platform     = require("core.platform")
local pressAt          -- un tocco in coordinate della tela (vedi love.mousepressed)
local Display      = require("core.display")

-- Accumulatore per il passo fisso
local accumulator = 0

-- Solo per i test automatici:
--   love game --frames 300 --shot launcher.png
--   love game --frames 600 --open pong --demo --shot pong.png
--   love game --frames 90 --open tris --screen gameover --shot fine.png
--   love game --frames 60 --size 1600x1000 --shot grande.png
--   love game --frames 60 --size 540x1170 --touch --shot verticale.png
--     (finestra alta = disegno verticale, dove c'è)
--   love game --frames 60 --open nonogram --screen play --level 12 --shot p.png
--   love game --frames 60 --page 2 --shot pagina2.png
--   love game --frames 90 --press pagedown@20,right@40 --shot tasti.png
--   love game --frames 60 --touch --safe 80,0,40,0 --shot telefono.png
--     (--touch: legenda "da telefono"; --safe: finge un notch, in pixel)
--   love game --frames 60 --phone --size 2400x1080 --safe 130,0,0,0 --shot telefono.png
--     (--phone: come --touch, ma anche con la tela del telefono)
--   love game --frames 90 --open mines --tap 400,300@20 --hold 500,300@40-80
--     (tocchi finti in coordinate della tela: tap = tocco breve,
--      hold = dito giù dal frame 40 al frame 80)
--   love game --frames 120 --open quatris --size 960x540 --rotate 540x1170@40
--     (--rotate: la finestra cambia misura a quel frame, come un
--      telefono girato a metà partita)
local check = { frames = nil, shot = nil, count = 0, presses = {}, touches = {}, rotations = {} }

-- ---------------------------------------------------------
-- love.load(args)
-- Scopo: caricare il kit, registrare i giochi e aprire il launcher.
-- ---------------------------------------------------------
function love.load(args)
  -- Telefono: il tasto/gesto INDIETRO a volte non manda il "rilascio".
  -- Per LÖVE allora il tasto resta giù e i "indietro" successivi sono
  -- ripetizioni, che senza key repeat vengono buttate via: il secondo
  -- indietro non faceva nulla. Con il repeat acceso le riceviamo e le
  -- filtriamo noi in love.keypressed.
  if Platform.mobile then love.keyboard.setKeyRepeat(true) end

  -- Prima di leggere qualsiasi record: porta i salvataggi del vecchio
  -- nome ("arcade-fabio") nella cartella nuova, se è ancora vuota
  require("core.migrate").run()

  local opts, gameId, winMode = {}, nil, nil
  for i, a in ipairs(args) do
    if a == "--frames" then check.frames = tonumber(args[i + 1]) end
    if a == "--shot" then check.shot = args[i + 1] end
    -- solo per i test: tasti "premuti" a un certo frame (tasto@frame,...)
    if a == "--press" then
      for key, frame in (args[i + 1] or ""):gmatch("([^,@]+)@(%d+)") do
        check.presses[#check.presses + 1] = { key = key, frame = tonumber(frame) }
      end
    end
    -- solo per i test: tocchi finti (x,y@frame oppure x,y@inizio-fine)
    if a == "--tap" or a == "--hold" then
      for x, y, f1, f2 in (args[i + 1] or ""):gmatch("(%d+),(%d+)@(%d+)%-?(%d*)") do
        f1 = tonumber(f1)
        check.touches[#check.touches + 1] = { x = tonumber(x), y = tonumber(y),
          from = f1, to = tonumber(f2) or (f1 + 2) }
      end
    end
    if a == "--rotate" then
      for w, h, frame in (args[i + 1] or ""):gmatch("(%d+)x(%d+)@(%d+)") do
        check.rotations[#check.rotations + 1] = { w = tonumber(w), h = tonumber(h), frame = tonumber(frame) }
      end
    end
    if a == "--touch" then Platform.fakeTouch() end
    if a == "--phone" then Platform.fakePhone() end
    if a == "--safe" then
      local l, t, r, b = (args[i + 1] or ""):match("(%d+),(%d+),(%d+),(%d+)")
      if l then Screen.fakeInsets = { tonumber(l), tonumber(t), tonumber(r), tonumber(b) } end
    end
    if a == "--open" then gameId = args[i + 1] end
    if a == "--demo" then opts.demo = true end
    if a == "--level" then opts.level = tonumber(args[i + 1]) end
    if a == "--screen" then opts.screen = args[i + 1] end
    -- solo per gli screenshot: --page 2 apre il launcher sulla seconda pagina
    if a == "--page" then opts.page = tonumber(args[i + 1]) end
    -- solo per gli screenshot: --category arcade apre quella categoria
    if a == "--category" then opts.category = args[i + 1] end
    -- solo per gli screenshot: --open updates --update-status available
    if a == "--update-status" then Update.demo(args[i + 1]) end
    -- controlla gli aggiornamenti appena parte (es. omarcade --check-updates)
    if a == "--check-updates" then opts.checkUpdates = true end
    -- comando "omarcade --fullscreen" / "omarcade --windowed" (vedi tools/install-linux.sh)
    if a == "--fullscreen" then winMode = "full" end
    if a == "--windowed" then winMode = "window" end
    if a == "--size" then
      -- es. --size 1600x900: prova la scala con una finestra diversa
      local w, h = (args[i + 1] or ""):match("(%d+)x(%d+)")
      if w then
        local _, _, flags = love.window.getMode()
        love.window.updateMode(tonumber(w), tonumber(h), flags)
      end
    end
  end

  -- Impostazioni grafiche salvate (vsync, antialias, limite FPS)
  Display.load()
  Display.apply()

  love.graphics.setLineStyle("smooth")
  -- Schermo intero come l'ultima volta (la prima volta in finestra),
  -- a meno che il comando non dica --fullscreen o --windowed.
  -- Nei test automatici la finestra resta quella scelta (screenshot uguali)
  if not check.frames then Screen.restoreWindow(winMode) end
  Screen.update()
  -- A ogni cambio di schermata la tela può cambiare forma (verticale
  -- solo per le schermate che lo sanno fare), e sul telefono le
  -- schermate solo orizzontali (landscape = true) lo girano di lato
  StateManager.onSwitch = function(state)
    Display.applyOrientation(state and state.landscape and "landscape" or nil)
    Screen.update()
  end
  Sfx.load()

  -- I giochi della piattaforma, nell'ordine della griglia.
  -- Per aggiungerne uno: crea games/nome/init.lua e mettilo qui
  -- (nella scheda, category = "arcade" / "logic" / "cards" / "board").
  -- I giochi nuovi vanno IN CIMA alla lista: così sono i primi della
  -- loro categoria (e nel mosaico della sua icona).
  Registry.games = {
    require("games.pinball"),
    require("games.trails"),
    require("games.burrow"),
    require("games.fuse"),
    require("games.crawler"),
    require("games.skyhop"),
    require("games.touchdown"),
    require("games.skyguard"),
    require("games.spider"),
    require("games.pyramid"),
    require("games.tripeaks"),
    require("games.videopoker"),
    require("games.crazyeights"),
    require("games.ginrummy"),
    require("games.spades"),
    require("games.pegs"),
    require("games.hanoi"),
    require("games.kakuro"),
    require("games.hangman"),
    require("games.pipes"),
    require("games.links"),
    require("games.triplet"),
    require("games.nonogram"),
    require("games.go"),
    require("games.domino"),
    require("games.yacht"),
    require("games.mancala"),
    require("games.dots"),
    require("games.gomoku"),
    require("games.backgammon"),
    require("games.chess"),
    require("games.gambit"),
    require("games.leap"),
    require("games.burst"),
    require("games.holdem"),
    require("games.delve"),
    require("games.swarm"),
    require("games.drift"),
    require("games.haunt"),
    require("games.sudoku"),
    require("games.memory"),
    require("games.battleship"),
    require("games.pong"),
    require("games.tris"),
    require("games.mines"),
    require("games.2048"),
    require("games.snake"),
    require("games.quatris"),
    require("games.checkers"),
    require("games.connect4"),
    require("games.simon"),
    require("games.reversi"),
    require("games.breakout"),
    require("games.solitaire"),
    require("games.flap"),
    require("games.codebreaker"),
    require("games.chesspuzzles"),
    require("games.words"),
    require("games.invaders"),
    require("games.crates"),
    require("games.lights"),
    require("games.slide"),
    require("games.freecell"),
    require("games.blackjack"),
    require("games.hearts"),
    require("games.mill"),
  }
  -- Alcuni giochi sono pensati solo per il PC (desktopOnly = true nella
  -- scheda): sul telefono non entrano nella lista, quindi non compaiono
  -- nel launcher e --open li ignora. Oggi nessuno: il solitario sul
  -- telefono c'è, ma solo in orizzontale (landscape = true nei suoi stati).
  if Platform.mobile then
    local list = {}
    for _, game in ipairs(Registry.games) do
      if not game.desktopOnly then list[#list + 1] = game end
    end
    Registry.games = list
  end
  for _, game in ipairs(Registry.games) do
    game.load()
  end
  Registry.launcher = require("launcher.launcher")

  if opts.checkUpdates then Update.check() end
  -- --open updates apre la schermata "check for updates"
  if gameId == "updates" then
    StateManager.switch(require("launcher.updates"))
    return
  end
  if gameId == "graphics" then
    StateManager.switch(require("launcher.graphics"))
    return
  end
  -- --open pong apre subito quel gioco (comodo per provarlo)
  for _, game in ipairs(Registry.games) do
    if game.id == gameId then
      require("core.wintitle").game(game)
      Registry.current = game
      game.start(opts)
      return
    end
  end
  if opts.category then Registry.launcher.showCategory(opts.category) end
  if opts.page then Registry.launcher.showPage(opts.page) end
  StateManager.switch(Registry.launcher)
end

-- ---------------------------------------------------------
-- love.update(dt)
-- Scopo: far avanzare la simulazione a passi fissi da STEP secondi.
-- Perché: con passi sempre uguali le collisioni sono prevedibili
-- e la palla non "salta" attraverso la racchetta se il PC rallenta.
-- ---------------------------------------------------------
function love.update(dt)
  -- Limite FPS scelto in GRAPHICS (solo con VSYNC OFF)
  Display.limit()
  -- Se il gioco si blocca per un attimo (es. trascini la finestra),
  -- non recuperiamo più di 0.25 s, altrimenti la palla teletrasporta.
  accumulator = accumulator + math.min(dt, 0.25)

  -- Animazioni dell'interfaccia (led, oscilloscopio): basta il dt normale
  Ui.update(dt)
  Sfx.update(dt)
  -- Risultati del controllo aggiornamenti (se ne è partito uno)
  Update.poll()

  while accumulator >= L.STEP do
    StateManager.update(L.STEP)
    accumulator = accumulator - L.STEP
  end

  -- Test automatico: dopo N frame stampa OK ed esce
  check.count = check.count + 1
  for _, p in ipairs(check.presses) do
    if p.frame == check.count then love.keypressed(p.key) end
  end
  for _, r in ipairs(check.rotations) do
    if r.frame == check.count then
      local _, _, flags = love.window.getMode()
      love.window.updateMode(r.w, r.h, flags)
      love.resize(love.graphics.getDimensions())
    end
  end
  -- Tocchi finti: il dito "scende" a from e si alza a to
  for _, t in ipairs(check.touches) do
    if t.from == check.count then
      Screen.fakeFinger = { x = t.x, y = t.y }
      Screen.lastFinger = Screen.fakeFinger
      pressAt(t.x, t.y, 1, true)
    elseif t.to == check.count then
      Screen.fakeFinger = nil
    end
  end
  if check.frames and check.count == check.frames and check.shot then
    -- Screenshot salvato nella cartella dei salvataggi di LÖVE
    love.graphics.captureScreenshot(check.shot)
  elseif check.frames and check.count > check.frames then
    print("RUN OK frames=" .. check.frames)
    love.event.quit(0)
  end
end

-- ---------------------------------------------------------
-- love.draw()
-- ---------------------------------------------------------
function love.draw()
  -- Sfondo: il "corpo" grigio dello strumento
  love.graphics.clear(Ui.C.body)
  Screen.push()
  StateManager.draw()
  Screen.pop()
end

-- ---------------------------------------------------------
-- love.keypressed(key)
-- Scopo: tasti globali, poi delega allo stato corrente.
-- ---------------------------------------------------------
local lastBack = -1   -- quando è arrivato l'ultimo "indietro" (telefono)

function love.keypressed(key, scancode, isrepeat)
  -- Ripetizioni (tasto tenuto giù): sul PC non arrivano proprio; sul
  -- telefono le scartiamo, tranne INDIETRO se è passato abbastanza tempo
  -- dal precedente (allora è un indietro nuovo, vedi love.load).
  if isrepeat then
    if key ~= "escape" or love.timer.getTime() - lastBack < 0.35 then
      if key == "escape" then lastBack = love.timer.getTime() end
      return
    end
  end
  if key == "escape" then lastBack = love.timer.getTime() end
  -- F11 oppure Alt+Invio: schermo intero (vale in tutte le schermate)
  if key == "f11" or (key == "return" and love.keyboard.isDown("lalt", "ralt")) then
    -- Screen ricorda la scelta per il prossimo avvio
    Screen.toggleFullscreen()
    return
  end
  StateManager.keypressed(key)
end

-- ---------------------------------------------------------
-- love.mousepressed(x, y, button, istouch)
-- Scopo: il clic arriva in pixel della FINESTRA; lo convertiamo in
-- coordinate della tela 960x540, così gli stati non devono
-- preoccuparsi della scala.
-- Sul telefono anche un tocco arriva qui (button 1, istouch = true):
-- chi vuole distinguerli (es. tocco lungo in Minesweeper) guarda istouch.
-- ---------------------------------------------------------
pressAt = function(vx, vy, button, istouch)
  if button == 1 and Ui.volumeTap(vx, vy) then return end
  -- Il pulsante BACK (solo touch) fa esattamente come il gesto indietro
  if button == 1 and Platform.touch and Ui.backTap(vx, vy) then
    StateManager.keypressed("escape")
    return
  end
  StateManager.mousepressed(vx, vy, button, istouch)
end

function love.mousepressed(x, y, button, istouch)
  local vx, vy = Screen.toVirtual(x, y)
  pressAt(vx, vy, button, istouch)
end

-- Un dito vero sullo schermo: da qui in poi la legenda parla di tocchi
function love.touchpressed()
  Platform.sawTouch()
end

-- ---------------------------------------------------------
-- love.gamepadpressed(joystick, button)
-- Scopo: un gamepad funziona in TUTTI i giochi, senza che ognuno
-- debba saperlo: ogni pulsante diventa il tasto equivalente.
--   croce = frecce, A = Invio, B / BACK = Esc, START = P (pausa)
--   X = Spazio, Y = F, LB = Z, RB = H  (nel solitario: pesca,
--   in fondazione, annulla, suggerimento)
-- ---------------------------------------------------------
local PAD = {
  dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
  a = "return", b = "escape", back = "escape", start = "p",
  x = "space", y = "f", leftshoulder = "z", rightshoulder = "h",
}

function love.gamepadpressed(joystick, button)
  local key = PAD[button]
  if key then love.keypressed(key, key, false) end
end

-- ---------------------------------------------------------
-- love.wheelmoved(dx, dy)
-- Scopo: la rotella (es. per sfogliare le pagine del launcher).
-- ---------------------------------------------------------
function love.wheelmoved(dx, dy)
  StateManager.wheelmoved(dx, dy)
end

-- ---------------------------------------------------------
-- love.resize(w, h)
-- Scopo: la finestra è cambiata (trascinata, schermo intero...):
-- ricalcoliamo scala e margini; il display si allarga da solo.
-- Sul telefono arriva anche quando lo giri: la tela può passare da
-- orizzontale a verticale (e viceversa) a partita in corso.
-- ---------------------------------------------------------
function love.resize(w, h)
  Screen.update()
end
