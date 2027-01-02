# Aggiungere un gioco

[← Wiki](README.md)

Esempio con **Snake** (id `snake`). Lo schema è lo stesso di Pong, Tic Tac Toe,
Minesweeper e 2048: copiare la struttura di quello più simile è il modo più veloce.

## 1. La cartella

```
game/games/snake/
├── init.lua       -- la scheda per il launcher
├── registry.lua   -- return {}  (si riempie in Game.load)
├── settings.lua   -- velocità, dimensioni della griglia, tempi
├── logic.lua      -- le regole, senza love.*
└── states/
    ├── menu.lua
    ├── play.lua
    └── gameover.lua
```

## 2. La scheda `init.lua`

Deve restituire una tabella con **sempre** questi campi:

```lua
local StateManager = require("core.state_manager")
local Sfx          = require("core.sfx")
local Ui           = require("core.ui")
local Registry     = require("games.snake.registry")

local Game = {
  id    = "snake",          -- usato da --open e come nome della cartella
  title = "SNAKE",          -- in inglese, maiuscolo
  info  = "EAT · 1P",       -- riga piccola sotto il titolo nella cartuccia
  category = "arcade",      -- arcade / logic / cards / board (launcher/categories.lua)
  rules = {                 -- schermata RULES (core/rules.lua), in inglese
    { "GOAL", "Eat the orange food to grow." },
    { "KEYS", "Arrows turn · P pause · ESC menu" },
    { "TOUCH", "Swipe to turn" },
  },
}

function Game.load()        -- UNA volta all'avvio: stati e suoni
  Registry.menu     = require("games.snake.states.menu")
  Registry.play     = require("games.snake.states.play")
  Registry.gameover = require("games.snake.states.gameover")
  Sfx.define("eat", Sfx.pluck(880, 0.08, Sfx.tri, 0.5), 880, "tri")
end

function Game.start(opts)   -- il launcher la chiama per aprire il gioco
  opts = opts or {}
  if opts.demo then
    StateManager.switch(Registry.play, { mode = "demo" })
  elseif opts.screen == "play" or opts.screen == "gameover" then
    StateManager.switch(Registry[opts.screen], {})
  else
    StateManager.switch(Registry.menu)
  end
end

function Game.icon(x, y, w, h)  -- disegna l'icona nella cartuccia (può animarsi con Ui.time)
  love.graphics.setColor(Ui.C.ink)
  -- ...
end

return Game
```

## 3. Registrarlo

In `game/main.lua`, aggiungi il gioco **in cima** alla lista: l'ordine è quello della
griglia, e i giochi nuovi sono i primi della loro categoria.
Non c'è un numero massimo: il launcher mette 15 giochi per pagina e aggiunge le pagine da solo.

Poi fai l'**anteprima** per la griglia: aggiungi una riga in `CROP` dentro `tools/make-tiles.py` (quale
quadrato ritagliare dallo scatto) e lancia `tools/make-tiles.py snake`. Crea
`game/assets/tiles/<tema>/snake.jpg` per i quattro temi; `love tests/launcher` controlla che ci siano.
Senza anteprima il launcher mostra l'icona della scheda. Rilancialo anche quando cambi la grafica di un gioco.

```lua
Registry.games = {
  require("games.snake"),      -- il gioco nuovo, in cima
  require("games.pong"),
  require("games.tris"),
  -- ... gli altri
}
```

Un gioco che ha senso solo sul PC mette `desktopOnly = true` nella sua scheda (`init.lua`): sul
telefono `main.lua` lo toglie dalla lista, quindi non compare nel launcher (oggi nessuno lo usa).

Uno stato che sul telefono funziona solo in orizzontale (es. il solitario, che non ha il disegno
verticale) mette `landscape = true`: entrandoci `main.lua` blocca il telefono in orizzontale,
uscendo torna la scelta di GRAPHICS > ORIENTATION. Sul PC non cambia nulla.

Sul telefono manopole e legenda non ci sono: `Ui.footer` disegna solo il pulsante BACK nella barra in
alto e il display arriva quasi ai bordi (`L.PHONE` è vero). Il volume sta in GRAPHICS e in PAUSE >
OPTIONS. Un gioco che si adatta da solo a un display più grande (928x480) può mettere `table = true`
(`L.TABLE`): lì BACK non c'è, serve una pillola in alto (PAUSE o MENU).

## 4. Gli stati

Ogni stato è una tabella con le funzioni che servono: `enter(prev, params)`, `leave`,
`update(dt)`, `draw`, `keypressed(key)`, `mousepressed(x, y, button)`. Lo State Manager
chiama solo quelle presenti; `update` riceve sempre il passo fisso di 1/60 s.

- Disegna con la carrozzeria comune: `Ui.header(...)`, `Ui.panel()`, poi il gioco, poi
  `Ui.footer(manopole, tasti, gesti)`. Guarda `games/pong/states/menu.lua` come modello.
- **Telefono**: tutto quello che si fa col mouse va fatto anche col dito (un tocco arriva come
  `mousepressed(x, y, 1, istouch)`). Niente tasto destro né tasti come `P` o `R` senza
  un'alternativa: pillola toccabile in alto (`Ui.chipAt`), tocco lungo, swipe. Per sapere se il
  dito è ancora giù usa `Screen.down()` e `Screen.mouse()`; il terzo argomento di `Ui.footer`
  (`{ { "SWIPE", "MOVE" } }`) è la legenda dei gesti. Pulsanti e
  tasti da toccare almeno 45-50 unità della tela. Il **menu** sul telefono è lo stesso per tutti
  (`core/phonemenu.lua`: pulsanti grandi, un tocco solo): `core/cardmenu.lua` e `core/levelmenu.lua` lo
  usano già (campo `cells` per i record), un menu fatto a mano chiama `PhoneMenu.attach` in fondo. Con `Esc` a metà partita metti in pausa (sul telefono) oppure usa
  `Ui.backAgain(inCorso)`. Vedi [Android](android.md).
- Per un gioco a griglia usa `core/arrange.lua`: sceglie da solo il modo con la griglia più grande.
- Per un gioco da tavolo (dama, Reversi...) parti da Checkers: `core/board.lua` (le caselle),
  `core/boardview.lua` (disegno e tocco) e `core/minimax.lua` (il computer, con alpha-beta).
  Per gli scacchi ci sono già le regole (`core/chess.lua`) e i pezzi (`core/chesspieces.lua`):
  vedi Chess (partita intera) e Chess Puzzles.
- Un gioco **a turni contro il computer** (da tavolo, dadi, tessere)? `core/tablegame.lua` fa già
  menu, turni, computer, UNDO, pausa, salvataggio e record: al gioco restano `logic.lua` e il
  disegno in `init.lua`. Vedi Backgammon, Gomoku, Dots, Mancala, Yacht, Domino e Go.
- Un gioco **a mosse** con UNDO? Usa `core/history.lua` (undo/redo/reset illimitati) e, se ha
  livelli, `core/levelmenu.lua` e `core/levelscores.lua`: vedi Crates, Lights e Slide.
- Un gioco **con una mappa a caselle**? `core/dungeon.lua` genera stanze o grotte e sa fare vista,
  distanze e strade; `core/rng.lua` è un caso ripetibile da un seme; `core/serial.lua` salva
  una partita intera (tabella -> testo e ritorno, senza `load()`): vedi Delve.
- Un gioco **di carte**? Le carte sono `core/cards.lua` (`{ r = 1..13, s = 1..4 }`) e il menu è
  `core/cardmenu.lua`: vedi FreeCell, Blackjack, Hearts e Holdem. Lo stesso menu, con `art` al posto delle
  carte, va bene per qualunque gioco: vedi Battleship e Sudoku.
- Per un gioco di carte nuovo la strada più corta è `core/cardtable.lua`: mette scheda, menu,
  pausa, carte che scivolano, tocco/trascinamento/frecce e tabellone; il gioco scrive solo
  `logic.lua` e il tavolo in `play.lua` (vedi Spider, Gin Rummy, Spades).
- `Esc` dal menu torna al launcher:
  `StateManager.switch(require("core.registry").launcher)`.
- Rispetta lo [stile](stile.md): palette `Ui.C`, testi in inglese, suoni da `core/sfx.lua`.
- I nomi dei suoni (`Sfx.define`) sono comuni a tutti i giochi: usa un prefisso (Quatris usa
  `q_lock`, `q_level`...) per non coprire quelli di un altro gioco.
- La rotella arriva allo stato come `wheelmoved(dx, dy)` (se lo stato la definisce).
- Record? Copia `games/2048/scores.lua` (un file di testo in `love.filesystem`).

## 5. Provarlo

```sh
love game --open snake                                   # a mano
love game --frames 600 --open snake --demo               # il computer gioca da solo
love game --frames 90 --open snake --screen gameover --shot fine.png
love game --frames 60 --size 1920x1080 --shot grande.png # prova la scala
love game --frames 300 --open snake --press return@6,up@120 --shot t.png  # "preme" tasti a certi frame
```

Con `--frames N` il gioco si chiude da solo dopo N frame e stampa `RUN OK` (o l'errore,
con codice di uscita 1). Gli screenshot di `--shot` finiscono nella cartella dei
salvataggi (`omarcade`). Prova anche finestre strane (`--size 800x1000`): la grafica
deve riempire qualunque forma.

## 6. Un test delle regole

Crea `tests/snake/main.lua`: carica solo `logic.lua` e controlla le regole, senza grafica.

```lua
package.path = "./game/?.lua;" .. package.path
local Logic = require("games.snake.logic")

function love.load()
  local ok = true
  local function check(cond, msg)
    if not cond then ok = false; print("FAIL: " .. msg) end
  end
  -- check(...) sulle regole
  print(ok and "LOGIC OK" or "LOGIC FAIL")
  love.event.quit(ok and 0 or 1)
end
```

Si lancia dalla cartella della repo con `love tests/snake`.

## 7. Documentarlo

- Screenshot in `docs/screenshots/` (`snake-menu.png`, `snake-play.png`, `snake-gameover.png`).
- Una sezione nel [Manuale](manuale.md) con comandi e "cosa si impara", e una riga nella tabella dei giochi del [README](../README.md) (in inglese).
- Una riga nella pagina [Giochi](giochi.md) di questa wiki.

## Le opzioni (OPTIONS)

Con la pausa comune (`core/pause.lua`) il pulsante OPTIONS c'è già: apre tema, orientamento e
grafica sopra la partita. Per aggiungere righe del gioco, nella scheda metti
`options = function() return { { tag = "ODDS", value = "ON", text = "...", change = function(d) ... end } } end`
(vedi Holdem). Il tema può quindi cambiare a metà partita: non copiare i colori all'inizio.

## Le regole (RULES)

Ogni scheda ha `rules`: sezioni `{ "TITOLO", "riga", "riga", ... }` (scopo, comandi
tastiera e touch, punteggio). Le righe non vanno a capo da sole: devono stare in
`Rules.TEXT_W` pixel (circa 42 caratteri), e `love tests/rules` lo controlla per
tutti i giochi. La schermata si apre da sola dalla pausa comune (pulsante RULES di
`core/pause.lua`); nel menu del gioco basta una riga
`{ id = "rules", tag = "RULES", text = "How to play · keys · scoring" }` prima di BACK
e, in `choose()`, `if item.id == "rules" then Rules.open() return end`
(i menu a livelli di `core/levelmenu.lua` lo fanno già).

## I rompicapo a livelli (`core/puzzle.lua`)

Un rompicapo a un giocatore non ha bisogno di `states/`: `core/puzzle.lua` fa menu, partita,
UNDO/REDO, aiuto, demo, pausa, record e schermata di fine. Servono solo `logic.lua` (senza
`love.*`: `LEVELS`, `load`, `solved`, `step`) e `init.lua` (la scheda più il disegno e il tocco
della griglia). I campi sono elencati in cima a `core/puzzle.lua`. Lo usano NONOGRAM, TRIPLET,
LINKS, PIPES, HANGMAN, KAKURO, HANOI e PEGS; `love tests/puzzles` controlla che ogni livello
di tutti si risolva. Per provare un livello: `love game --open pipes --screen play --level 12`.
