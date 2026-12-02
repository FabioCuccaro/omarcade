-- =========================================================
-- tests/invaders – prova automatica delle regole di Invaders
-- Controlla che: la formazione parta come deve, marci di lato e al
-- bordo scenda e si giri, acceleri quando restano pochi alieni; un
-- colpo prenda l'alieno più in basso della colonna e dia i punti
-- giusti; un colpo veloce non "salti" le protezioni (controllo sul
-- tratto); le protezioni si sbriciolino; il cannone colpito perda una
-- vita, a zero vite sia finita; gli alieni arrivati giù chiudano la
-- partita; finita l'ondata la prossima parta più in basso; la vita in
-- più arrivi una volta sola; e che la demo giochi davvero.
-- =========================================================
-- Avvio dalla cartella della repo:  love tests/invaders
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.invaders.logic")
local S     = require("games.invaders.settings")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  local gen = love.math.newRandomGenerator(11)
  local function rng() return gen:random() end
  local function never() return 0.999 end
  local DT = 1 / 60
  local function has(ev, name)
    for _, e in ipairs(ev) do if e[1] == name then return e end end
    return nil
  end
  -- una partita "tranquilla": niente colpi alieni e niente nave
  local function quiet(g) g.bombT, g.ufoT = 1e9, 1e9 end
  -- ...e senza protezioni davanti al cannone
  local function open(g) quiet(g); g.bunkers = {} end

  -- 1) La partenza
  local g = Logic.newGame(2)
  check(#g.aliens == S.COLS * S.ROWS and Logic.alive(g) == 40, "40 alieni")
  check(#g.bunkers == S.BUNKERS and Logic.cellsLeft(g.bunkers[1]) > 50, "quattro protezioni piene")
  check(g.lives == S.LIVES and g.score == 0 and g.wave == 1 and g.phase == "play", "vite, punti, ondata")
  local minX, maxX = Logic.bounds(g)
  check(math.abs((minX + maxX) / 2 - S.FIELD_W / 2) < 1, "formazione al centro")

  -- 2) La marcia: di lato, poi giù e si gira al bordo
  local x0, y0 = g.aliens[1].x, g.aliens[1].y
  Logic.march(g)
  check(g.aliens[1].x == x0 + S.STEP_X and g.aliens[1].y == y0, "un passo a destra")
  local downs, steps = 0, 0
  while downs == 0 and steps < 200 do
    if Logic.march(g) then downs = downs + 1 end
    steps = steps + 1
  end
  local _, maxX2 = Logic.bounds(g)
  check(downs == 1 and g.dir == -1 and g.aliens[1].y == y0 + S.STEP_DOWN, "al bordo scende e si gira")
  check(maxX2 <= S.FIELD_W - S.MARGIN, "non esce dal campo")

  -- 3) Meno alieni = più veloci
  g = Logic.newGame(2)
  local full = Logic.stepTime(g)
  for i = 1, 39 do g.aliens[i].alive = false end
  local one = Logic.stepTime(g)
  check(one < full / 5 and one >= S.STEP_MIN, "l'ultimo alieno corre")
  check(Logic.stepTime(Logic.newGame(3)) < full and Logic.stepTime(Logic.newGame(1)) > full, "velocità del menu")

  -- 4) Il colpo: un solo colpo alla volta, prende il più in basso della colonna
  g = Logic.newGame(2); open(g)
  local col = {}
  for _, a in ipairs(g.aliens) do if a.c == 3 then col[#col + 1] = a end end
  g.player.x = col[1].x + S.ALIEN_W / 2
  local ev = Logic.update(g, DT, { fire = true }, rng)
  check(has(ev, "shot") and g.shot, "spara")
  Logic.update(g, DT, { fire = true }, rng)
  check(g.shots == 1, "un colpo alla volta")
  local hit
  for _ = 1, 120 do
    ev = Logic.update(g, DT, {}, rng)
    hit = has(ev, "alien")
    if hit then break end
  end
  check(hit and hit[2].c == 3 and hit[2].r == S.ROWS, "colpito l'alieno più in basso della colonna")
  check(g.score == S.POINTS[S.ROWS] and Logic.alive(g) == 39 and not g.shot, "punti della riga e colpo finito")

  -- 5) Le protezioni: un colpo veloce non le attraversa
  g = Logic.newGame(2); quiet(g)
  local b = g.bunkers[2]
  local bx = b.x + 6 * S.CELL + 1
  g.player.x = bx
  local before = Logic.cellsLeft(b)
  Logic.update(g, DT, { fire = true }, rng)
  for _ = 1, 30 do ev = Logic.update(g, DT, {}, rng); if has(ev, "bunker") then break end end
  check(Logic.cellsLeft(b) < before and not g.shot, "il colpo si ferma sulla protezione e la sbriciola")
  -- un passo enorme (frame lento): il controllo sul tratto lo ferma lo stesso
  g = Logic.newGame(2); quiet(g)
  b = g.bunkers[2]
  g.shot = { x = b.x + 6 * S.CELL + 1, y = S.BUNKER_Y + 40 }
  before = Logic.cellsLeft(b)
  ev = Logic.update(g, 0.25, {}, rng)          -- 95 px in un passo
  check(has(ev, "bunker") and Logic.cellsLeft(b) < before, "nessun salto della protezione")
  -- anche le bombe aliene si fermano sulle protezioni
  g = Logic.newGame(2); quiet(g)
  b = g.bunkers[1]
  g.bombs = { { x = b.x + 6 * S.CELL + 1, y = S.BUNKER_Y - 30, kind = 1 } }
  before = Logic.cellsLeft(b)
  for _ = 1, 60 do Logic.update(g, DT, {}, rng) end
  check(#g.bombs == 0 and Logic.cellsLeft(b) < before and g.lives == S.LIVES, "bomba fermata dalla protezione")

  -- 6) Cannone colpito, vite, fine
  g = Logic.newGame(2); quiet(g)
  g.player.x = 20
  g.bombs = { { x = 20, y = S.PLAYER_Y - 20, kind = 1 } }
  for _ = 1, 30 do ev = Logic.update(g, DT, {}, rng); if has(ev, "hit") then break end end
  check(g.lives == S.LIVES - 1 and g.phase == "hit", "colpito: una vita in meno")
  for _ = 1, math.ceil(S.HIT_TIME * 60) + 2 do Logic.update(g, DT, {}, rng) end
  check(g.phase == "play" and g.player.x == S.FIELD_W / 2, "si riparte dal centro")
  g.lives = 1
  g.player.x = 20
  g.bombs = { { x = 20, y = S.PLAYER_Y - 20, kind = 1 } }
  local over
  for _ = 1, 200 do ev = Logic.update(g, DT, {}, rng); over = over or has(ev, "over") end
  check(g.phase == "over" and over and over[2] == "lives", "zero vite: finita")

  -- 7) Gli alieni arrivano giù: finita subito
  g = Logic.newGame(2); quiet(g)
  for _, a in ipairs(g.aliens) do a.y = a.y + (S.PLAYER_Y - 60 - S.TOP) end
  over = nil
  for _ = 1, 60 * 120 do
    ev = Logic.update(g, DT, {}, rng)
    over = over or has(ev, "over")
    if g.phase == "over" then break end
  end
  check(over and over[2] == "invaded" and g.lives == 0, "invasione = fine partita")

  -- 8) Ondata finita: la prossima parte più in basso, protezioni nuove
  g = Logic.newGame(2); open(g)
  local top1 = g.aliens[1].y
  for i = 2, #g.aliens do g.aliens[i].alive = false end
  g.stepT = -100        -- (l'ultimo alieno corre: lo teniamo fermo per mirare)
  g.player.x = g.aliens[1].x + S.ALIEN_W / 2
  Logic.update(g, DT, { fire = true }, rng)
  local clear
  for _ = 1, 120 do ev = Logic.update(g, DT, {}, rng); clear = clear or has(ev, "clear"); if clear then break end end
  check(clear and g.phase == "clear", "ondata finita")
  for _ = 1, math.ceil(S.CLEAR_TIME * 60) + 2 do Logic.update(g, DT, {}, rng) end
  check(g.wave == 2 and g.phase == "play" and Logic.alive(g) == 40, "nuova ondata")
  check(g.aliens[1].y == top1 + S.WAVE_DROP, "la nuova ondata parte più in basso")
  check(#g.bunkers == S.BUNKERS, "protezioni rifatte")
  g.wave = 50; Logic.buildWave(g)
  check(g.aliens[1].y == S.TOP + S.MAX_WAVE_DROP, "ma non troppo in basso")

  -- 9) Vita in più, una volta sola
  g = Logic.newGame(2); open(g)
  g.score = S.EXTRA_AT - 10
  g.player.x = g.aliens[1].x + S.ALIEN_W / 2
  Logic.update(g, DT, { fire = true }, rng)
  local extra
  for _ = 1, 120 do ev = Logic.update(g, DT, {}, rng); extra = extra or has(ev, "extra") end
  check(extra and g.lives == S.LIVES + 1, "vita in più a " .. S.EXTRA_AT)
  g.score = S.EXTRA_AT * 3
  Logic.update(g, DT, {}, rng)
  check(g.lives == S.LIVES + 1, "la vita in più arriva una volta")

  -- 10) La nave misteriosa passa e dà punti
  g = Logic.newGame(2)
  g.bombT, g.ufoT, g.bunkers = 1e9, 0, {}
  ev = Logic.update(g, DT, {}, never)
  check(has(ev, "ufo_on") and g.ufo, "passa la nave")
  g.ufo.x, g.ufo.dir = 150, 0       -- (ferma, per mirare)
  g.player.x = 150 + S.UFO_W / 2
  for _, a in ipairs(g.aliens) do if math.abs(a.x + S.ALIEN_W / 2 - g.player.x) < S.ALIEN_W then a.alive = false end end
  local pts = g.ufo.points
  local s0 = g.score
  Logic.update(g, DT, { fire = true }, never)
  local u
  for _ = 1, 120 do ev = Logic.update(g, DT, {}, never); u = u or has(ev, "ufo"); if u then break end end
  check(u and g.score == s0 + pts and not g.ufo, "nave colpita: " .. tostring(pts) .. " punti")

  -- 11) La demo gioca davvero (e la partita è ripetibile col seme)
  local function demoRun(seed)
    local r = love.math.newRandomGenerator(seed)
    local function rr() return r:random() end
    local d = Logic.newGame(2)
    for _ = 1, 60 * 90 do
      Logic.update(d, DT, Logic.demoInput(d, rr), rr)
      if d.phase == "over" then break end
    end
    return d
  end
  local d1, d2 = demoRun(4), demoRun(4)
  check(d1.score == d2.score and d1.wave == d2.wave, "stesso seme, stessa partita")
  print(string.format("demo 90 s: %d punti, ondata %d, %d vite, precisione %d%%",
    d1.score, d1.wave, d1.lives, math.floor(100 * d1.kills / math.max(1, d1.shots))))
  check(d1.score >= 400, "la demo fa punti")

  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
