# Manuale di OmArcade

Tutti i giochi vivono in un'unica app, **OmArcade**, con l'aspetto di un piccolo strumento
elettronico: corpo grigio chiaro, display bianco a griglia di punti (o quasi nero, col tema
scuro di GRAPHICS > THEME), un solo colore di accento (arancione), scritte monospace, numeri a
matrice di punti, manopole e suoni da mini synth.
Si apre su una griglia di "cartucce": scegli il gioco con le frecce (o il mouse) e premi Invio.

```sh
love game                 # dalla cartella del repository
love game --open tris     # apre subito un gioco (pong, tris, mines, 2048, snake, quatris, checkers, connect4, simon, reversi, breakout, solitaire, flap, codebreaker, chesspuzzles, words, invaders, haunt, drift, swarm, delve, leap, burst, gambit, crates, lights, slide, freecell, blackjack, hearts, holdem, mill, memory, battleship, sudoku, chess, skyguard, touchdown, skyhop, crawler, fuse, burrow, trails, pinball, spider, pyramid, tripeaks, videopoker, crazyeights, ginrummy, spades, nonogram, triplet, links, pipes, hangman, kakuro, hanoi, pegs, backgammon, gomoku, dots, mancala, yacht, domino, go)
```

| Launcher | Pong | Tic Tac Toe | Minesweeper | 2048 | Snake | Quatris | Checkers | Connect 4 | Simon | Reversi | Breakout | Solitaire | Flap | Codebreaker | Chess Puzzles | Words | Invaders | Haunt | Drift | Swarm | Delve | Leap | Burst | Crates | Lights | Slide | FreeCell | Blackjack | Hearts | Holdem | Mill | Memory | Battleship | Sudoku | Chess |
|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|------|---|--------|------|------|---|
| ![launcher](screenshots/launcher.png) | ![pong](screenshots/pong-play.png) | ![tris](screenshots/tris-play.png) | ![mine](screenshots/mines-play.png) | ![2048](screenshots/2048-play.png) | ![snake](screenshots/snake-play.png) | ![quatris](screenshots/quatris-play.png) | ![checkers](screenshots/checkers-play.png) | ![connect4](screenshots/connect4-play.png) | ![simon](screenshots/simon-play.png) | ![reversi](screenshots/reversi-play.png) | ![breakout](screenshots/breakout-play.png) | ![solitaire](screenshots/solitaire-play.png) | ![flap](screenshots/flap-play.png) | ![codebreaker](screenshots/codebreaker-play.png) | ![chesspuzzles](screenshots/chesspuzzles-play.png) | ![words](screenshots/words-play.png) | ![invaders](screenshots/invaders-play.png) | ![haunt](screenshots/haunt-play.png) | ![drift](screenshots/drift-play.png) | ![swarm](screenshots/swarm-play.png) | ![delve](screenshots/delve-play.png) | ![leap](screenshots/leap-play.png) | ![burst](screenshots/burst-play.png) | ![crates](screenshots/crates-play.png) | ![lights](screenshots/lights-play.png) | ![slide](screenshots/slide-play.png) | ![freecell](screenshots/freecell-play.png) | ![blackjack](screenshots/blackjack-play.png) | ![hearts](screenshots/hearts-play.png) | ![holdem](screenshots/holdem-play.png) | ![mill](screenshots/mill-play.png) | ![memory](screenshots/memory-play.png) | ![battleship](screenshots/battleship-play.png) | ![sudoku](screenshots/sudoku-play.png) | ![chess](screenshots/chess-play.png) |

Giochi disponibili: **Pong**, **Tic Tac Toe** (il tris), **Minesweeper** (il campo minato), **2048**, **Snake**,
**Quatris** (il nostro Tetris), **Checkers** (la dama), **Connect 4** (il Forza 4), **Simon** (memoria di suoni), **Reversi** (l'Othello), **Breakout** (il muro di mattoni) **Solitaire** (il solitario Klondike; sul telefono solo in orizzontale), **Flap** (un tasto solo, passa tra le porte), **Codebreaker** (indovina il codice), **Chess Puzzles** (problemi di scacchi: matto in 1, 2, 3), **Words** (indovina la parola), **Invaders** (le ondate di alieni), **Haunt** (il labirinto con quattro fantasmi), **Drift** (la navetta senza freni tra le rocce), **Swarm** (il tower defense), **Delve** (il roguelike a turni), **Leap** (la rana che attraversa strada e fiume), **Burst** (le bolle da scoppiare a tre a tre), **Crates** (spingi le casse sui bersagli), **Lights** (spegni tutte le luci), **Slide** (le tessere scorrevoli, il gioco del quindici), **FreeCell** (il solitario a carte scoperte con quattro celle; sul telefono solo in orizzontale), **Blackjack** (contro il banco), **Hearts** (tu contro tre CPU), **Holdem** (il poker Texas Hold'em, tu contro quattro CPU), **Mill** (il Mulino), **Memory** (le coppie di carte), **Battleship** (la battaglia navale) e **Sudoku**. Gli id per `--open` (e le cartelle in `games/`) sono `pong`, `tris`,
`mines`, `2048`, `snake`, `quatris`, `checkers`, `connect4`, `simon`, `reversi`, `breakout`, `solitaire`, `flap`, `codebreaker`, `chesspuzzles`, `words`, `invaders`, `haunt`, `drift`, `swarm`, `delve`, `leap`, `burst`, `gambit`, `crates`, `lights`, `slide`, `freecell`, `blackjack`, `hearts`, `holdem`, `mill`, `memory`, `battleship`, `sudoku`, `chess`, così i record già salvati non si perdono. I testi dei giochi sono in inglese.

### Le categorie e le pagine del launcher

Il launcher si apre sulle **categorie** (ARCADE, LOGIC, CARDS, BOARD), in una sola pagina 2 x 2
senza slot vuoti (in verticale una colonna): ogni cartuccia
mostra le icone dei primi quattro giochi e quanti ne ha. `Invio` (o un tocco) la apre, `Esc`
(BACK sul telefono, `Backspace` o il tasto destro) torna alle categorie. Tornando da una partita
si resta nella categoria da cui si è partiti.

| Categorie | ARCADE | Verticale, tema scuro |
|-----------|--------|-----------------------|
| ![categorie](screenshots/launcher.png) | ![arcade](screenshots/launcher-category.png) | ![verticale](screenshots/launcher-portrait-dark.png) |

Dentro una categoria i giochi stanno in **pagine da 6 slot** (3 x 2, oppure 2 x 3 se la finestra è alta), messe in fila
come su un nastro: c'è sempre almeno uno slot libero, e quando i giochi riempiono una pagina ne
compare una nuova da sola. Sotto la griglia un indicatore a punti (la pagina attuale è la "pillola"
arancione) e `PAGE 01 / 02`; ai lati due frecce a punti, spente se da quella parte non c'è niente.

| Comando | Azione |
|---------|--------|
| `PgUp` / `PgDn` (o `Q` / `E`, `[` / `]`) | Pagina prima / dopo |
| `←` / `→` oltre il bordo della griglia | Passa alla pagina vicina (e dall'ultima torna alla prima) |
| Rotella del mouse / due dita sul touchpad | Sfoglia le pagine |
| Clic sulle frecce ai lati | Sfoglia le pagine |
| Trascina di lato (mouse o dito) | Sfoglia le pagine; un tocco fermo su una carta la apre |
| `1`-`6` | Apre lo slot (o la categoria) della pagina che stai guardando |
| `Esc`, `Backspace`, tasto destro | Da una categoria torna alle categorie |
| `Home` / `End` | Primo gioco / ultimo gioco |

## Comandi comuni

| Tasto | Azione |
|-------|--------|
| Frecce / `WASD` + `Invio` | Scegli e conferma (anche col mouse) |
| `1`-`9` | Scelta diretta (slot della pagina nel launcher, voce nel menu) |
| `PgUp` / `PgDn`, rotella | Pagine del launcher |
| `Esc` | Indietro: partita → menu del gioco → launcher → esci |
| `-` / `+` | Volume (la manopola arancione) |
| `U` | Nel launcher: schermata **UPDATES** ("check for updates", anche clic sulla pillola in alto) |
| `G` | Nel launcher: schermata **GRAPHICS** (impostazioni grafiche, anche clic sulla pillola in alto) |
| `F11` o `Alt`+`Invio` | Schermo intero (ricordato al prossimo avvio) |

La finestra parte grande circa l'80% dello schermo e si può ridimensionare: tutto scala in
proporzione (16:9), con il testo che resta nitido.

## Struttura

```
game/
├── conf.lua              -- finestra 960x540, console, hook errori per i test
├── main.lua              -- passo fisso, scala, mouse, elenco dei giochi, opzioni di test
├── core/                 -- il "kit" condiviso da tutti i giochi
│   ├── layout.lua        -- misure della tela e del display (uguali per tutti)
│   ├── screen.lua        -- scala la tela 960x540 nella finestra, converte il mouse
│   ├── state_manager.lua -- lo stato corrente, + parametri, mouse e rotella
│   ├── registry.lua      -- launcher + lista dei giochi (evita require circolari)
│   ├── fonts.lua         -- JetBrains Mono, ricreato nitido a ogni scala
│   ├── dotfont.lua       -- testo a matrice di punti 5x7
│   ├── ui.lua            -- display, manopole, oscilloscopio, legenda tasti
│   ├── theme.lua         -- i colori: LIGHT, DARK, PAPER, TABLE (Ui.C è la stessa tabella)
│   ├── sfx.lua           -- mini synth: strumenti (pluck, campana FM, arpeggi, click)
│   ├── board.lua         -- scacchiera a caselle (dati), per Checkers e i giochi da tavolo
│   ├── boardview.lua     -- scacchiera: misure, tocco, caselle, cursore, puntini
│   ├── minimax.lua       -- negamax con alpha-beta per i giochi a turni a due
│   ├── display.lua       -- impostazioni grafiche salvate: vsync, limite FPS, antialias
│   ├── update.lua        -- controlla gli aggiornamenti (git fetch; non installa mai niente)
│   └── update_thread.lua -- ...in un thread, così la finestra non si blocca
├── launcher/launcher.lua -- la griglia dei giochi, a pagine da 6
├── launcher/updates.lua  -- la schermata UPDATES ("check for updates")
├── launcher/graphics.lua -- la schermata GRAPHICS (impostazioni grafiche)
├── games/
│   ├── pong/             -- init.lua (scheda) + settings + states/ (menu, play, gameover)
│   ├── tris/             -- init.lua + settings + logic.lua + marks.lua + states/
│   ├── mines/            -- init.lua + settings + logic.lua + tiles.lua + scores.lua + states/
│   ├── 2048/             -- init.lua + settings + logic.lua + tiles.lua + scores.lua + states/
│   ├── snake/            -- init.lua + settings + logic.lua + scores.lua + states/ (menu, play)
│   ├── quatris/          -- init.lua + settings + logic.lua + tiles.lua + scores.lua + states/ (menu, play)
│   ├── checkers/         -- init.lua + settings + logic.lua + pieces.lua + scores.lua + states/ (menu, play)
│   ├── connect4/         -- init.lua + settings + logic.lua + discs.lua + scores.lua + states/ (menu, play)
│   ├── simon/            -- init.lua + settings + logic.lua + pads.lua + scores.lua + states/ (menu, play)
│   ├── reversi/          -- init.lua + settings + logic.lua + discs.lua + scores.lua + states/ (menu, play)
│   └── breakout/         -- init.lua + settings + stages.lua + logic.lua + bricks.lua + scores.lua + states/
├── assets/fonts/         -- font + licenza
└── screenshots/
```

### Come si aggiunge un gioco

Ogni gioco è una cartella in `games/` con un `init.lua` che restituisce una "scheda":

```lua
local Game = { id = "snake", title = "SNAKE", info = "MANGIA · 1P" }
function Game.load() ... end          -- una volta all'avvio: stati e suoni
function Game.start(opts) ... end     -- il launcher lo apre (di solito: vai al menu)
function Game.icon(x, y, w, h) ... end -- disegna l'icona nella cartuccia
return Game
```

Poi si aggiunge `require("games.snake")` alla lista in `main.lua`: il launcher crea da solo
le pagine che servono, non c'è un numero massimo di giochi. Dentro la cartella il gioco
usa il kit (`core.ui`, `core.sfx`, ...) e i suoi stati; `Esc` dal suo menu torna al launcher
con `StateManager.switch(require("core.registry").launcher)`.

---

## Pong

Vince chi arriva per primo a 5 punti. Menu: contro il computer, 2 giocatori, demo.

| Tasto | Azione |
|-------|--------|
| `W` `S` | Racchetta sinistra (contro il computer vanno bene anche le frecce) |
| `↑` `↓` | Racchetta destra (in modalità due giocatori) |
| `P` | Pausa |
| `Invio` (fine partita) | Rigioca |

### Cosa si impara con Pong

- **Passo fisso**: `main.lua` accumula `dt` e aggiorna il gioco sempre a passi di 1/60 s, così la
  fisica è uguale su ogni PC e la palla non attraversa le racchette se il gioco rallenta.
- **Collisione AABB**: due rettangoli si toccano se si sovrappongono sia in X sia in Y (`overlaps`).
- **Angolo di rimbalzo**: più la palla colpisce vicino al bordo della racchetta, più esce angolata
  (`bounceOff`). La palla accelera del 6% a ogni colpo.
- **AI semplice**: il computer insegue la palla quando arriva e torna al centro quando si allontana.
  È più lento del giocatore, quindi è battibile.
- **Stati con parametri**: `StateManager.switch(Registry.gameover, { winner = 1, ... })`.
- **Coordinate locali**: la partita ragiona nel sistema del display (0,0 = angolo del rettangolo
  bianco) e `love.graphics.translate` lo sposta nella finestra.
- **Sintesi sonora**: ogni suono è una funzione `t -> campione`. Oscillatore + inviluppo
  esponenziale + pitch che scende = "pluck"; un seno che modula un altro seno = campana FM.
  La nota della racchetta sale con la velocità della palla.
- **Juice sobrio**: scia della palla, lampo arancione sulla racchetta, onde quadrate ai rimbalzi,
  cursore del menu che scivola con `1 - exp(-dt * k)`. Solo grafica: la fisica non cambia.
- **Risoluzione virtuale**: il gioco disegna sempre su una tela di 960x540; `main.lua` calcola
  `scala = min(larghezza / 960, altezza / 540)` e applica `translate` + `scale`. I font vengono
  ricreati a `dimensione * scala` e disegnati a `1 / scala`, altrimenti ingranditi sarebbero sfocati.
- **Tutta la finestra**: se la finestra non è 16:9 avanza spazio; `Screen.mx`/`Screen.my` dicono quanto
  (in pixel della tela) e `Screen.field()` dà il display allargato. `core/ui.lua` ci disegna display,
  barra e manopole, così lo strumento arriva ai bordi; i giochi restano centrati e non cambiano.
  Il launcher passa da 3x2 a 2x3 carte se la finestra è alta e stretta e ingrandisce le carte (fino a 2x)
  per riempire il display, con font ricreati alla nuova scala (`Fonts.use`); Pong mostra i bordi del campo.
  Tic Tac Toe, Minesweeper e 2048 usano `core/arrange.lua`: colonne ai lati e griglia ingrandita nel mezzo,
  oppure (finestre alte) griglia in alto e colonne sotto; sceglie il modo con la griglia più grande.
- **Stile visivo con poche regole**: palette in `core/ui.lua` (`Ui.C`), griglia di 16 px, un accento.

Esperimenti: cambia i valori in `game/games/pong/settings.lua` (`CPU_SPEED`, `BALL_SPEEDUP`,
`MAX_BOUNCE_ANGLE`, `WIN_SCORE`) oppure `Ui.C.accent` in `core/ui.lua`: cambia colore a
tutta la piattaforma.

---

## Tic Tac Toe

Tre in fila, a round: vince la partita chi vince per primo 3 round (al meglio di 5).
Chi inizia si alterna a ogni round. Tu sei **X** (nera), il computer è **O** (arancione).

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/tris-menu.png) | ![partita](screenshots/tris-play.png) | ![fine](screenshots/tris-gameover.png) |

| Tasto | Azione |
|-------|--------|
| Frecce / `WASD` | Sposta il cursore |
| `Invio` / `Spazio` / clic | Metti il segno |
| `1`-`9` | Casella diretta (1 2 3 in alto; il tastierino numerico segue la sua forma) |
| `←` `→` (menu) | Difficoltà del computer: EASY, MEDIUM, PRO |
| `Invio` (fine round) | Round successivo |

### Cosa si impara con Tic Tac Toe

- **Gioco a turni**: niente fisica; lo stato è "di chi è il turno" e "il round è finito?".
- **Regole separate dalla grafica**: `logic.lua` non usa `love.*`, quindi si prova da sola
  (`love tests/tris` dalla cartella del repository).
- **Minimax**: il computer prova ogni mossa e immagina tutte le risposte fino alla fine;
  sceglie il massimo per sé, supponendo che tu scelga il minimo per lui. Vincere presto vale
  di più (`10 - profondità`). Il livello PRO è imbattibile: al massimo pareggi.
- **Difficoltà con una probabilità**: a EASY e MEDIUM a volte sceglie una casella a caso.
- **Finto "pensiero"**: il calcolo è istantaneo, ma aspetta 0,45 s per sembrare umano.
- **Animazioni con `progress` da 0 a 1**: X e O si tracciano come con una penna, la linea
  vincente si allunga, i segni che non contano si sbiadiscono.

Esperimenti: in `game/games/tris/settings.lua` cambia `LEVELS` (es. `best = 0.5`),
`ROUNDS`, `CPU_DELAY`, oppure `CELL` per una griglia più grande.

---

## Minesweeper

Scopri tutte le caselle senza mine. Ogni numero dice quante mine ci sono nelle 8 caselle
intorno. Il primo clic è sempre sicuro e apre una zona vuota. Tre campi: **EASY** 9x9 con 10
mine, **MEDIUM** 16x16 con 40, **EXPERT** 30x16 con 99. Il record (tempo migliore) di ogni
campo viene salvato.

| Menu | Partita | Boom | Vinta |
|------|---------|------|-------|
| ![menu](screenshots/mines-menu.png) | ![partita](screenshots/mines-play.png) | ![boom](screenshots/mines-gameover.png) | ![vinta](screenshots/mines-won.png) |

| Comando | Azione |
|---------|--------|
| Clic sinistro / `Spazio` / `Invio` | Scopri la casella |
| Clic destro / `F` (o `E`) | Metti o togli la bandierina |
| Clic (o tasto centrale) su un numero | "Accordo": se intorno ci sono già tante bandierine quanto il numero, apre le altre vicine |
| Doppio clic su una bandierina (o `Spazio` sopra) | Accordo su tutti i numeri intorno alla bandierina: apre le caselle che lei rende sicure |
| Frecce / `WASD` | Sposta il cursore (si ferma ai bordi) |
| `R` | Nuova partita sullo stesso campo |
| `Invio` / clic (a fine partita) | Nuova partita |

### Cosa si impara con Minesweeper

- **Griglia in una lista**: le caselle sono una lista semplice; da indice a colonna e riga si
  passa con `%` e `math.floor` (vedi l'inizio di `logic.lua`), e `neighbours` trova le 8 vicine
  saltando quelle fuori dal campo.
- **Primo clic sicuro**: le mine si mettono solo AL primo clic, lontano dalla casella cliccata e
  dalle sue vicine.
- **Flood fill con una coda**: una casella con 0 mine intorno apre le vicine, e da ogni nuovo 0
  si continua. Si usa una lista "da visitare" invece della ricorsione.
- **Logica e animazione separate**: `logic.lua` apre tutto subito; la grafica mostra le caselle a
  "onda", ognuna in ritardo in base alla distanza dal clic (`WAVE_STEP`).
- **Salvare dati**: `scores.lua` scrive un file di testo con `love.filesystem`, che scrive solo
  nella cartella dei salvataggi del gioco (`omarcade`).
- **Un piccolo risolutore**: la DEMO applica le due regole di base del gioco (`Logic.hint`) e
  tira a indovinare quando non basta, come una persona.

Esperimenti: in `game/games/mines/settings.lua` aggiungi un campo a `LEVELS` (es. 20x12 con
50 mine), oppure cambia `WAVE_STEP` per un'onda più lenta.

---

## 2048

Fai scivolare tutte le tessere in una direzione: due tessere uguali che si toccano si
fondono in una sola, che vale il doppio (e quel valore va nei punti). Dopo ogni mossa
compare una tessera nuova (un 2, a volte un 4). Obiettivo: arrivare alla tessera **2048**,
poi si può continuare. La partita finisce quando la griglia è piena e non ci sono più fusioni.
Il record (punteggio migliore e tessera più grande) viene salvato.
Le tessere usano solo i colori della piattaforma (grigi, arancioni, nero), alternati così che
valori vicini non si confondano; il 2048 è nero con il numero arancione. La palette è in `tiles.lua`.

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/2048-menu.png) | ![partita](screenshots/2048-play.png) | ![fine](screenshots/2048-gameover.png) |

| Comando | Azione |
|---------|--------|
| Frecce / `WASD` | Muovi le tessere |
| Trascina col mouse (o col dito) | Muovi nella direzione del trascinamento |
| `U` / `Z` / `Backspace` | Annulla l'ultima mossa (una sola) |
| `R` | Nuova partita |
| `Invio` / clic (a fine partita) | Nuova partita |

### Cosa si impara con 2048

- **Una funzione per 4 direzioni**: ogni mossa lavora su 4 "linee" di caselle, elencate dal
  bordo verso cui le tessere scivolano (`Logic.lines`). Così sinistra, destra, su e giù usano
  lo stesso codice che compatta una linea.
- **Una fusione per mossa**: con `2 2 4` verso sinistra esce `4 4`, non `8`. Basta ricordare se
  l'ultima tessera messa si è già fusa (`last.merged` in `Logic.move`).
- **Annulla con una copia**: prima di ogni mossa si salva `Logic.copy(board)`; annullare vuol
  dire rimettere la copia. Attenzione a copiare la lista, non solo il riferimento!
- **Animazione dai dati**: `Logic.move` restituisce l'elenco dei movimenti (da quale casella a
  quale). La grafica fa scivolare le tessere lungo quell'elenco, poi gonfia le fusioni e fa
  crescere la tessera nuova. Le regole non aspettano l'animazione.
- **Swipe senza eventi nuovi**: il clic segna il punto di partenza; in `update` si guarda quanto
  si è spostato il mouse mentre il tasto è giù, e oltre 30 px è una mossa.
- **Note che salgono**: la fusione suona una nota su una scala pentatonica, più alta per valori
  più grandi. Il pitch di LÖVE è un moltiplicatore: un semitono vale `2^(1/12)`.
- **Una demo che "pensa avanti"** (expectimax): il computer prova ogni direzione su una copia,
  immagina la tessera nuova in ogni casella vuota (media) e la sua mossa migliore dopo
  (massimo). Dà un voto alle griglie che tengono le tessere grandi in un angolo "a serpente".
  Arriva spesso a 1024 e a volte a 2048.

Esperimenti: in `game/games/2048/settings.lua` cambia `SLIDE_TIME` (animazioni più lente),
`GOAL` (es. 256 per una partita breve) o `DEMO_DELAY`; in `logic.lua` cambia la probabilità
del 4 in `addRandom`, oppure i pesi `WEIGHTS` della demo e guarda come gioca.

---

## Snake

Guida il serpente verso il cibo arancione: ogni boccone lo allunga di una casella. Non sbattere
contro i bordi e non morderti. Ogni 5 cibi si sale di livello: il serpente accelera (da 6,7 a
18 passi al secondo) e ogni cibo vale di più (10 punti per il livello). Due modalità:
**WALLS** (i bordi sono muri, il classico) e **WRAP** (esci da un lato e rientri da quello
opposto; il bordo a trattini lo ricorda). Ognuna ha il suo record (punti e lunghezza massima).
La partita parte alla prima direzione.

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/snake-menu.png) | ![partita](screenshots/snake-play.png) | ![fine](screenshots/snake-gameover.png) |

| Comando | Azione |
|---------|--------|
| Frecce / `WASD` | Gira (anche per partire) |
| Trascina col mouse (o col dito) | Gira nella direzione del trascinamento; senza staccare si fanno più svolte di fila |
| `P` / `Spazio` | Pausa (un clic o un tocco riprende) |
| `R` | Nuova partita |
| `Invio` / clic (a fine partita) | Nuova partita |

### Cosa si impara con Snake

- **Tempo a passi**: il serpente non si muove a pixel ma a caselle. `play.lua` accumula `dt` e,
  quando supera l'intervallo del livello, fa UN passo (`Logic.interval`): è lo stesso trucco del
  passo fisso di `main.lua`, con un passo più lungo che si accorcia giocando.
- **Il serpente è una lista**: `snake[1]` è la testa. A ogni passo si aggiunge una testa nuova e
  si toglie la coda; per crescere basta NON togliere la coda per un passo (`grow`).
- **Collisioni con una tabella**: `occ[y * colonne + x]` dice subito se una casella è occupata.
  La coda si sposta nello stesso passo, quindi inseguirla è permesso (tranne mentre si cresce).
- **Svolte in coda**: se premi su e poi sinistra velocissimo, le due svolte vanno in una coda
  (massimo 2) e si fanno nei due passi successivi, invece di perderne una o di girarti addosso.
  La retromarcia viene rifiutata confrontando con l'ULTIMA svolta in coda, non con la direzione attuale.
- **Wrap con `%`**: `x % colonne` riporta -1 a destra e `colonne` a sinistra, in Lua anche con i negativi.
- **Note che salgono**: ogni cibo suona la nota successiva di una scala pentatonica (due ottave,
  poi ricomincia); salire di livello suona un arpeggio.
- **Swipe a catena**: come in 2048 il trascinamento oltre 24 px è una svolta, ma qui il punto di
  partenza si sposta dove sei arrivato, così col dito si può guidare senza staccarlo
  (LÖVE trasforma i tocchi in eventi del mouse: è già pronto per Android).
- **Una demo prudente**: il computer cerca la strada più corta verso il cibo (BFS, una "macchia
  d'olio" che si allarga di una casella alla volta), la percorre PER FINTA su una copia e la
  segue solo se dopo aver mangiato vede ancora la propria coda (cioè non si è chiuso in trappola).
  Altrimenti prende la mossa sicura con più spazio libero. Arriva spesso a 70-100 cibi.

Esperimenti: in `game/games/snake/settings.lua` cambia `COLS`/`ROWS` (campo più grande o più
piccolo), `BASE_STEP` e `MIN_STEP` (velocità), `FOOD_PER_LEVEL` o `START_LEN`.

---

## Quatris

Il nostro Tetris: 7 pezzi da 4 quadretti ("quattro", da cui il nome) cadono nel pozzo 10 x 20.
Spostali e ruotali, riempi righe intere e spariscono. Quattro righe in un colpo solo sono un
**QUATRIS**. Ogni 10 righe si sale di livello e i pezzi cadono più in fretta (da 1 riga al
secondo al livello 1 fino a quasi istantaneo, "20G", dopo il 15). Nel menu si sceglie il livello
di partenza (1-10). Il record salva punteggio, righe e livello più alto (`quatris-record.txt`).

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/quatris-menu.png) | ![partita](screenshots/quatris-play.png) | ![fine](screenshots/quatris-gameover.png) |

I pezzi non hanno colori: si riconoscono da **tono e segno**, come i led di un display.
I è arancione (il pezzo dei QUATRIS), O nero pieno, T nero con un foro, J nero ad anello,
S grigio scuro pieno, Z grigio scuro con foro, L grigio. Il "fantasma" (dove cadrà il pezzo)
è solo un contorno.

| Comando | Azione |
|---------|--------|
| `←` `→` / `A` `D` | Sposta (tenuto premuto: dopo un attimo scivola da solo) |
| `↑` / `X` / `W` | Ruota in senso orario |
| `Z` / `Ctrl` | Ruota in senso antiorario |
| `↓` / `S` | Caduta veloce (1 punto a riga) |
| `Spazio` | Caduta secca (2 punti a riga) |
| `C` / `Shift` | HOLD: metti da parte il pezzo (una volta per pezzo) |
| `P` (o clic sulla pillola PAUSE) | Pausa: il pozzo e i NEXT si coprono |
| `R` | Nuova partita |
| Tocco / clic sul pozzo | Ruota |
| Trascina di lato | Sposta di una colonna ogni casella di trascinamento |
| Trascina giù piano / "lancia" giù | Caduta veloce / caduta secca |
| Tocco sul riquadro HOLD | HOLD |

Punti: SINGLE 100, DOUBLE 300, TRIPLE 500, QUATRIS 800, tutti per il livello. Due QUATRIS di
fila ("back to back") valgono una volta e mezza; righe fatte con pezzi consecutivi danno una
combo (50 x combo x livello).

### Cosa si impara con Quatris

- **Rotazione in un riquadro**: ogni pezzo sta in un quadrato n x n (4 per la I, 3 per gli altri).
  Girare di 90° porta la casella `(x, y)` in `(n-1-y, x)`: le 4 rotazioni si calcolano all'avvio
  da una sola forma, non si scrivono a mano.
- **Wall kick (SRS)**: se la rotazione urta un muro o un altro pezzo, si provano fino a 5 piccoli
  spostamenti presi da una tabella (diversa per la I). Così una I appoggiata al muro riesce a
  girare, e si possono fare gli incastri "impossibili".
- **Sacchetto da 7**: i 7 pezzi in ordine casuale (mescolati con Fisher-Yates), poi un sacchetto
  nuovo. Il caso è "giusto": mai 3 S di fila, mai più di 12 pezzi senza una I.
- **Il tempo dentro le regole**: `Logic.tick(s, dt, soft)` fa cadere il pezzo con la velocità del
  livello e gestisce il **lock delay** (mezzo secondo per sistemare un pezzo appoggiato, rinviato
  da ogni mossa fino a 15 volte). Così anche il tempo si prova nei test, senza grafica.
- **DAS / ARR**: tieni premuto `←` e dopo 0,16 s il pezzo scivola da solo di una colonna ogni
  0,045 s. Lo fa `play.lua` con `love.keyboard.isDown`, perché la ripetizione dei tasti del
  sistema operativo è lenta e diversa su ogni PC.
- **Righe in due tempi**: `lock` segna le righe piene, `play.lua` le anima (lampo arancione,
  poi si spengono dal centro ai lati) e solo dopo `finish` le toglie e fa nascere il pezzo nuovo.
- **Una demo che "pensa"**: per ogni rotazione e colonna fa cadere il pezzo per finta e dà un
  voto alla griglia con 4 numeri: altezza totale, righe fatte, buchi coperti, "scalini" tra le
  colonne (pesi trovati da Yiyuan Lee con un algoritmo genetico). Prova anche il pezzo di HOLD.
  Poi esegue il piano una mossa alla volta, come un giocatore. Fa circa 160 righe ogni 400 pezzi.

Esperimenti: in `game/games/quatris/settings.lua` cambia `LOCK_DELAY`, `DAS` e `ARR` (la
sensazione dei controlli), `LINES_PER_LEVEL`, `NEXT_COUNT` (quanti pezzi vedi in anticipo) o
`ROWS` (un pozzo più alto).

---

## Checkers

La dama nelle regole inglesi/americane, le più diffuse: scacchiera 8x8, 12 pedine a testa
sulle caselle scure. Le **nere (DARK)** stanno in basso e muovono per prime; contro il computer
sei sempre tu. La pedina va avanti in diagonale di una casella e mangia saltando una pedina
avversaria vicina. **Mangiare è obbligatorio**, e dopo un salto si salta ancora finché si può
(presa multipla: se ci sono più catene si sceglie, anche la più corta). In fondo alla scacchiera
la pedina diventa **dama** (king): va anche indietro, sempre di una casella. Perde chi non può
più muovere; 40 mosse a testa senza catture e senza pedine mosse sono patta.

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/checkers-menu.png) | ![partita](screenshots/checkers-play.png) | ![fine](screenshots/checkers-gameover.png) |

Modalità: **CPU** (EASY, MEDIUM, HARD), **2P** a turno sullo stesso schermo, **DEMO** (computer
contro computer, lenta per seguirla). Le pedine non hanno colori: le nere sono dischi neri
pieni, le bianche dischi bianchi con un anello grigio scuro; la dama ha un punto arancione al
centro. L'arancione segna solo l'aiuto: le pedine che possono muovere (un anello sottile, che
lampeggia se c'è una presa obbligatoria), la pedina scelta, i puntini dove può andare e, in
arancio chiaro, l'ultima mossa (una crocetta dove c'erano le pedine mangiate).

| Comando | Azione |
|---------|--------|
| Clic / tocco su una tua pedina | La sceglie (si solleva), compaiono i puntini |
| Clic / tocco su un puntino | La pedina ci va; nelle prese multiple un puntino alla volta |
| Frecce / `WASD` + `Invio` | Lo stesso con il cursore |
| `Tab` | La prossima pedina che può muovere |
| `Backspace` / clic destro | Annulla la scelta (anche a metà di una presa) |
| `P` (o clic sulla pillola PAUSE) | Pausa, la scacchiera si copre |
| `Invio` / tocco a fine partita | Nuova partita |

Le statistiche (`checkers-record.txt`) contano per ogni livello partite vinte, perse e patte, e
la vittoria più veloce in mosse; il menu le mostra per il livello scelto. 2P e demo non contano.

### Cosa si impara con Checkers

- **Una scacchiera riusabile**: `core/board.lua` tiene le caselle in una lista e sa fare i conti
  di tutti i giochi da tavolo (colonna/riga, passi in diagonale, copia, nomi `a1`..`h8`);
  `core/boardview.lua` disegna caselle, coordinate, cursore e puntini e trasforma il mouse in
  una casella. Checkers ci mette solo le sue regole e le sue pedine: Reversi userà gli stessi file.
- **Prese multiple con una ricerca in profondità**: da ogni pedina si provano i salti, e da ogni
  atterraggio si riprova (ricorsione), segnando le pedine già saltate. Solo le catene finite
  diventano mosse; se c'è almeno una presa, le mosse semplici spariscono.
- **Minimax che non guarda fino in fondo**: come nel Tris, ma la dama ha troppe partite. Il
  computer guarda avanti 2 (EASY), 4 (MEDIUM) o 7 (HARD) mezze mosse e lì dà un **voto** alla
  posizione: materiale (dama 1,65 pedine), pedine avanzate, centro, difesa della riga di casa; in
  vantaggio conviene cambiare pezzi e avvicinare le dame all'avversario.
- **Alpha-beta**: se una mossa si rivela peggiore di una già vista, smette di esplorarla. Stesso
  risultato, molte meno posizioni (all'inizio HARD ne guarda circa 40.000 invece di milioni).
  Il voto non si dà mai a metà di uno scambio: se c'è una presa obbligatoria si guarda ancora.
- **Pensare senza bloccare la finestra**: la ricerca gira in una **coroutine** e ogni 1000
  posizioni cede il passo (`coroutine.yield`); `play.lua` la riprende un pezzo per frame, e
  intanto i tre puntini "pensano".
- **Logica e animazione separate**: la scacchiera vera cambia solo a mossa finita; mentre la
  pedina salta si disegna la posizione di prima, con la pedina in volo e quelle mangiate che
  svaniscono.

Esperimenti: in `game/games/checkers/settings.lua` cambia `depth` e `blunder` dei livelli,
`DRAW_PLIES` (quando è patta), `DEMO_DELAY` e `DEMO_HOP` (velocità della demo); in
`logic.lua` i pesi del voto (`MAN`, `KING`, `ADVANCE`, `CENTER`, `BACK`).

---

## Connect 4

Il Forza 4: una griglia verticale di **7 colonne e 6 righe**, 21 dischi a testa. A turno si sceglie
una colonna e il disco **cade** nella casella libera più bassa; una colonna piena non si può usare.
Vince chi mette **4 dischi in fila**, in orizzontale, in verticale o in diagonale (la fila si
accende d'arancione, con una linea che la attraversa); griglia piena senza file = **patta**.
I dischi **neri pieni (DARK)** muovono per primi; contro il computer sei sempre tu.

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/connect4-menu.png) | ![partita](screenshots/connect4-play.png) | ![fine](screenshots/connect4-gameover.png) |

Modalità: **CPU** (EASY, MEDIUM, HARD), **2P** a turno sullo stesso schermo, **DEMO** (computer
contro computer, lenta per seguirla). I dischi non hanno colori: neri pieni contro bianchi con un
anello grigio scuro. L'arancione segna solo l'aiuto: la colonna scelta (velo arancio chiaro), la
freccina sotto il disco che aspetta, l'anello tratteggiato dove cadrà, il trattino sotto l'ultimo
disco e la fila vincente.

| Comando | Azione |
|---------|--------|
| Mouse / dito sopra una colonna | La sceglie (il disco ci scivola sopra) |
| Clic / tocco su una colonna | Fa cadere il disco |
| `←` / `→` (o `A` / `D`), `Home` / `End` | Sceglie la colonna |
| `Invio` / `Spazio` / `↓` | Fa cadere il disco |
| `1`-`7` | Fa cadere subito nella colonna con quel numero |
| `P` (o clic sulla pillola PAUSE) | Pausa, la griglia si copre |
| `Invio` / tocco a fine partita | Nuova partita |

Le statistiche (`connect4-record.txt`) contano per ogni livello partite vinte, perse e patte, e
la vittoria più veloce in dischi tuoi; il menu le mostra per il livello scelto. 2P e demo non
contano. Ai lati c'è anche il conto delle vittorie di questa sessione.

### Cosa si impara con Connect 4

- **Gravità con una tabella**: `heights[c]` dice quanti dischi ci sono nella colonna c, quindi la
  riga di arrivo è `6 - heights[c]` senza cercare. La griglia è la stessa `core/board.lua` di Checkers.
- **Cercare le file solo dove serve**: dopo una mossa basta guardare le 4 direzioni che passano
  dal disco appena messo, contando i dischi uguali avanti e indietro. Le file da più di 4 (o due
  file insieme, a croce) si accendono tutte.
- **Le 69 finestre**: tutte le file possibili di 4 caselle, calcolate una volta. Il **voto** di una
  posizione le conta: 3 miei + 1 vuota è una minaccia (50 punti), 2 + 2 vale 6, più un premio per
  la colonna centrale; lo stesso in negativo per l'avversario.
- **Lo stesso cervello di Checkers**: `core/minimax.lua` (negamax + alpha-beta, in coroutine).
  EASY guarda 2 mezze mosse e si distrae spesso, MEDIUM 4, HARD 8. Le colonne centrali si provano
  per prime: con alpha-beta "le mosse buone prima" vuol dire molti più tagli (HARD guarda circa
  13.000 posizioni alla prima mossa). Una vittoria immediata non se la lascia mai sfuggire.
- **Una caduta fisica**: velocità che cresce con la gravità, un piccolo rimbalzo, e solo quando il
  disco si ferma la mossa entra nella griglia. Ogni riga ha la sua nota (pentatonica): più in alto
  si ferma il disco, più è acuta.

Esperimenti: in `game/games/connect4/settings.lua` cambia `depth` e `blunder` dei livelli,
`GRAVITY` e `BOUNCE` (la caduta), `DEMO_DELAY` e `DEMO_GRAVITY` (velocità della demo), `NOTES`
(la scala); in `logic.lua` i pesi del voto (`W3`, `W2`, `CENTER`).

---

## Simon

Il gioco di memoria con i suoni: quattro **pad** a croce, ognuno con la sua nota. Il gioco
accende e suona una sequenza, tu la ripeti nello stesso ordine; se è giusta si aggiunge un pad e
si ricomincia. Un pad sbagliato (o troppo tempo) chiude la partita: il pad giusto lampeggia,
quello sbagliato ha una croce arancione. Il punteggio è la **sequenza più lunga** ripetuta.

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/simon-menu.png) | ![partita](screenshots/simon-play.png) | ![fine](screenshots/simon-gameover.png) |

I pad non hanno colori arcobaleno: si riconoscono dalla **posizione**, dalla **nota** e dal
**segno**.

| Pad | Tasti | Aspetto | Nota |
|-----|-------|---------|------|
| Su | `1`, `↑`, `W` | arancione, punto pieno | SOL4 (392 Hz) |
| Destra | `2`, `→`, `D` | nero, anello | MI4 (330 Hz) |
| Giù | `3`, `↓`, `S` | grigio chiaro, barra | DO4 (262 Hz) |
| Sinistra | `4`, `←`, `A` | grigio, croce | SOL3 (196 Hz) |

Acceso, un pad diventa più chiaro, si abbassa di 2 px e prende un alone arancione.

Modalità:

- **CLASSIC**, a tre velocità: SLOW, NORMAL, FAST. Cambiano quanto resta acceso ogni pad e il
  tempo per rispondere (5, 4 e 3 secondi per pad). Come nel Simon originale la sequenza
  accelera da sola dopo 6, 10 e 14 pad. Al centro c'è la lunghezza, e mentre tocca a te un arco
  si consuma (diventa arancione quando manca poco). A sinistra la sequenza come una fila di led da
  sequencer: fatti, quello da premere (arancione), da fare.
- **FREE**: un piccolo sequencer. I pad suonano e si registrano, gli ultimi 16 passi vanno in
  loop a 120 BPM (un passo = un ottavo). `Invio` (o un tocco al centro, o la pillola PLAY) fa
  partire e fermare il loop, `C` (o la pillola CLEAR) cancella.
- **DEMO**: il computer gioca piano, a velocità SLOW, e prima o poi sbaglia apposta, così si vede
  anche la fine.

| Comando | Azione |
|---------|--------|
| `1`-`4`, frecce o WASD | Premono i pad |
| Clic / tocco su un pad | Lo preme |
| `Invio` / tocco al centro all'inizio | Parte la prima sequenza (va bene anche un pad) |
| `P` / `Spazio` (o la pillola PAUSE) | Pausa: RESUME / RESTART / MENU; riprendendo, la sequenza si rivede da capo |
| `R` | Nuova partita |
| `Invio` / tocco a fine partita | Nuova partita |

I record (`simon-record.txt`) tengono, per ogni velocità, la sequenza più lunga e le partite
giocate; FREE e demo non contano. Anche in verticale: i pad in alto, ingranditi, sotto
lunghezza e record.

### Cosa si impara con Simon

- **Un gioco a fasi guidato dal tempo**: `ready` → `show` (il gioco suona la sequenza) →
  `input` (la ripeti) → `good` → `show`... finché sbagli (`over`). Ogni fase ha il suo pezzo di
  `update(dt)`; le regole pure (sequenza, pad giusto o sbagliato) stanno in `logic.lua`.
- **Un timer che conta a passi**: mentre mostra la sequenza, `showTime` cresce e ogni
  `on + gap` secondi si passa alla nota dopo; la nota si accende quando `showTime` passa lo zero
  (un `LEAD` negativo fa da silenzio iniziale).
- **Note di un accordo**: sol, mi, do e sol basso sono un accordo di do maggiore, quindi qualsiasi
  sequenza suona bene. Sono dei `pluck` con onda triangolare di `core/sfx.lua`, come gli altri suoni.
- **Il passo di un sequencer**: in FREE un orologio avanza di `60 / BPM / 2` secondi per passo e
  `Logic.nextStep` gira in tondo sul pattern.
- **Accessibilità senza colori**: posizione, tono e segno dicono quale pad è, anche a chi non
  distingue i colori (e nello stile OmArcade c'è un solo arancione).

Esperimenti: in `game/games/simon/settings.lua` cambia `NOTES` (prova una pentatonica),
`SPEEDS` (`on`, `gap`, `answer`), `SPEEDUP`, `MAX_REPEAT`, `BPM` e `PATTERN`; `DEMO_PRESS` e
`DEMO_FAIL` per la demo.

---

## Reversi

L'**Othello**: scacchiera 8x8, all'inizio 4 dischi a croce al centro. A turno si mette un disco
in una casella vuota, ma solo se **chiude** in linea retta (orizzontale, verticale o diagonale)
uno o più dischi avversari fra il nuovo e un disco proprio: tutti i dischi chiusi si **girano**.
Chi non ha mosse legali **passa** (lo fa il gioco da solo: compare PASS per un attimo); quando
nessuno dei due può muovere la partita è finita e vince chi ha più dischi.

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/reversi-menu.png) | ![partita](screenshots/reversi-play.png) | ![fine](screenshots/reversi-gameover.png) |

Tu hai i dischi **neri pieni** e muovi per primo; il computer (o P2) quelli **bianchi ad anello**,
come in Checkers e Connect 4. Le mosse legali sono **puntini grigi** discreti. Sul puntino sotto
il cursore si vede il disco in trasparenza e un **punto arancione** sui dischi che girerebbe. I
dischi girati fanno un'onda che parte dal disco nuovo, con un tic che sale di tono; un angolo
preso suona una campana. Ai lati: dischi di ognuno, una barra con la quota della scacchiera e le
mosse possibili (la "mobilità").

| Comando | Azione |
|---------|--------|
| Clic su un puntino | Mette il disco |
| Tocco su un puntino | Primo tocco: anteprima; secondo tocco: lo mette |
| Frecce / WASD + `Invio` | Cursore e disco |
| `Tab` (`Shift+Tab`) | Il cursore salta alla prossima (precedente) mossa legale |
| `P` (o la pillola PAUSE) | Pausa: RESUME / RESTART / MENU |
| `Invio` / tocco a fine partita | Nuova partita |

Computer: **EASY** (guarda 1 mossa avanti e si distrae spesso, ma non regala mai un angolo che
può prendere), **MEDIUM** (3 mezze mosse, finale perfetto da 6 caselle vuote), **HARD** (5 mezze
mosse, finale perfetto da 10). La demo è MEDIUM contro MEDIUM, lenta. I record
(`reversi-record.txt`) tengono per livello vinte, perse, patte e la **vittoria più larga** (dischi
di scarto). Anche in verticale: scacchiera in alto, le due colonne sotto.

### Cosa si impara con Reversi

- **Raggi precalcolati**: per ogni casella, una volta sola, le 8 liste di caselle fino al bordo.
  Trovare le mosse diventa scorrere liste, abbastanza veloce per il minimax in Lua.
- **La mossa "passo"** dentro il minimax: `moves` restituisce `{ PASS }` quando chi muove è
  bloccato ma l'altro no, e una lista vuota solo a partita finita.
- **Un voto con due idee**: la tabella del valore delle caselle (gli angoli non si girano più,
  le caselle accanto li regalano) e la **mobilità** (chi ha più mosse costringe l'altro a
  sceglierne di brutte). Se un angolo è già preso, le sue caselle vicine non contano più.
- **Il finale perfetto**: con poche caselle vuote il computer non dà più un voto alla posizione,
  conta i dischi fino all'ultima mossa (`exactRules`).
- **Ordine delle mosse**: si provano prima angoli e bordi, e alpha-beta taglia molto di più.

Esperimenti: in `game/games/reversi/settings.lua` cambia `LEVELS` (`depth`, `blunder`, `exact`),
`FLIP_TIME` e `FLIP_STEP` (l'onda), `PASS_TIME`; in `logic.lua` la tabella `W8` e il peso `MOB`.

---

## Breakout

La racchetta in basso, una palla e un muro di mattoni: rompili tutti per passare al livello dopo.
Si parte con **tre palle**; una palla che cade sotto la racchetta è persa.

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/breakout-menu.png) | ![partita](screenshots/breakout-play.png) | ![fine](screenshots/breakout-gameover.png) |

I mattoni non hanno colori arcobaleno: più sono **scuri**, più sono duri.

| Mattone | Aspetto | Colpi | Punti |
|---------|---------|-------|-------|
| `1` | bianco con bordo grigio | 1 | 10 |
| `2` | grigio chiaro | 2 | 20 |
| `3` | quasi nero | 3 | 30 |
| `P` | arancione con un punto | 1 | 50, e lascia cadere un bonus |
| `#` | acciaio, grigio a righe | mai | – (non serve per finire il livello) |

Un mattone colpito ma non rotto schiarisce e mostra con dei puntini i colpi che restano.

- **Combo**: i mattoni rotti di fila senza toccare la racchetta. Il moltiplicatore dei punti sale
  di 1 ogni due mattoni, fino a **x8**; ogni mattone suona la nota dopo su una pentatonica, quindi
  una bella combo "sale". Toccando la racchetta si riparte da x1.
- **Bonus** (capsule arancioni con una lettera, da prendere con la racchetta): **W** racchetta
  larga e **S** palla lenta per 12 secondi, **M** tre palle, **L** una palla in più (fino a 5).
- **Livelli**: otto, scritti come testo in `stages.lua` (ROWS, PYRAMID, CHECKER, GATES, DIAMOND,
  COLUMNS, WALL, SPEAKER). Finire un livello vale 500 punti per ogni palla rimasta. Dopo l'ottavo
  si ricomincia dal primo con la palla più veloce del 10%; la palla accelera anche un poco ogni 6
  mattoni.
- **Velocità** della palla scelta nel menu: SLOW, NORMAL, FAST. I record
  (`breakout-record.txt`) tengono per ogni velocità punti migliori, livello più alto e partite.
- **Demo**: il computer gioca a velocità SLOW con una mano "umana" (non troppo veloce, e ogni
  tanto si distrae), quindi prima o poi perde e ricomincia.

| Comando | Azione |
|---------|--------|
| `←`/`→` o `A`/`D` | Muovono la racchetta |
| Mouse | La racchetta segue il puntatore |
| Dito | Trascina (anche sotto il campo, così non copri la palla) |
| `Spazio`, `Invio`, `↑`, clic, dito che si alza | Lancia la palla (dopo 4 secondi parte da sola) |
| `P` (o la pillola PAUSE) | Pausa: RESUME / RESTART / MENU |
| `Invio` / tocco a fine partita | Nuova partita |

Anche in verticale: il campo in alto, ingrandito, e sotto punti, combo, livello e palle.

### Cosa si impara con Breakout

- **Movimento a passettini**: a ogni passo la palla avanza al massimo di 2 pixel, prima in x e poi
  in y. Se tocca qualcosa muovendosi in x rimbalza di lato, in y in alto o in basso: niente palle
  che attraversano i mattoni e niente conti difficili sugli angoli.
- **L'angolo dalla racchetta**: dove la palla colpisce decide dove va (al centro dritta, sui
  bordi fino a 62 gradi), come nel Pong.
- **Livelli come testo**: un livello è una lista di righe di 10 caratteri; cambiarlo o
  aggiungerne uno è scrivere una stringa.
- **Fisica che restituisce eventi**: `Logic.update` non suona e non disegna, restituisce cose come
  `{ "brick", mattone, rotto, combo }`; `play.lua` le trasforma in note, lampi e scritte. Così
  la fisica si prova da sola in `tests/breakout`, anche facendo giocare la demo per minuti.

Esperimenti: in `game/games/breakout/settings.lua` cambia `SPEEDS`, `MAX_ANGLE`, `SPEEDUP`,
`POWERS` (più L?), `COMBO_NOTES`, `DEMO_PADDLE` e `DEMO_SLIP`; in `stages.lua` disegna un livello tuo.


---

## Solitaire

Il solitario classico (**Klondike**). Sette colonne con 1-7 carte (solo l'ultima scoperta), il
mazzo coperto e quattro **fondazioni**, una per seme, da riempire dall'asso al re. Nelle colonne
si scende di uno alternando i colori; su una colonna vuota va solo un re; si sposta anche un blocco
di carte scoperte. Sul telefono gioca **solo in orizzontale**: entrando nel solitario il telefono
si gira di lato da solo, uscendo torna come da GRAPHICS > ORIENTATION.

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/solitaire-menu.png) | ![partita](screenshots/solitaire-play.png) | ![fine](screenshots/solitaire-gameover.png) |

Il tavolo è quello classico: in alto mazzo, scarti e le quattro fondazioni in fila, sotto le sette
colonne (in `settings.lua`, `LAYOUT = "side"` rimette mazzo a sinistra e fondazioni a destra). Con la finestra grande le carte crescono, fino a 1.7x.
Le carte sono **dot-matrix** come il display: numero e seme fatti di punti. Niente rosso: cuori e
quadri sono **arancioni**, picche e fiori **neri**, quindi la regola dei colori alterni resta quella di
sempre. Le figure (J, Q, K) sono una lettera grande in una cornice; il dorso è grigio chiaro a punti
con un rombo arancione.

- **DRAW 1 / DRAW 3**, scelto nel menu: quante carte si girano dal mazzo. Giri del mazzo illimitati.
- **Punti**: scarti → colonna +5, qualsiasi carta in fondazione +10, carta scoperta +5,
  fondazione → colonna −15, rigirare il mazzo −100 (DRAW 1) o −20 (DRAW 3); alla vittoria un bonus
  tempo di 700 meno i secondi. Il tempo parte alla prima mossa.
- **Undo** illimitato (`Z`, `Backspace` o la pillola UNDO), anche dei punti.
- **Suggerimento** (`H` o la pillola HINT): la carta da spostare lampeggia e la destinazione ha il
  contorno arancione; premuto di nuovo mostra il prossimo. Se non resta nulla: NO MORE MOVES.
- **Auto-completamento**: quando mazzo e scarti sono vuoti e tutto è scoperto, le carte salgono da
  sole sulle fondazioni, con note sempre più acute.
- **Record** (`solitaire-record.txt`), per DRAW 1 e DRAW 3: giocate, vinte, serie di vittorie
  (attuale e migliore), punti migliori, tempo migliore, meno mosse. Lasciare una partita a metà
  azzera la serie.
- **Demo**: il computer gioca a DRAW 1, una mossa ogni 0,6 secondi, usando i suggerimenti.
- **RESTART** (in pausa) rigioca la stessa smazzata, **NEW GAME** ne dà una nuova: il numero è in pausa e a fine partita.

| Comando | Azione |
|---------|--------|
| Trascinare | Sposta una carta o un blocco di carte scoperte |
| Clic, poi clic | Sceglie una carta, poi la destinazione |
| Doppio clic / tasto destro | Manda la carta nel posto migliore / in fondazione |
| Dito | Come il mouse; doppio tocco = posto migliore, **tocco lungo** = in fondazione; UNDO, HINT, PAUSE in alto; *indietro* = pausa |
| Clic sul mazzo | Pesca (mazzo vuoto: lo rigira) |
| `←`/`→` | Scelgono la pila; `↑`/`↓` quante carte della colonna |
| `Invio` | Prende e posa; `Spazio` pesca; `F` manda in fondazione |
| `Z` / `H` / `P` | Annulla / suggerimento / pausa |
| Gamepad | Croce = frecce, A = Invio, B = indietro, X pesca, Y fondazione, LB annulla, RB suggerimento, START pausa |

### Cosa si impara con Solitaire

- **Undo a fotografie**: prima di ogni mossa `logic.lua` copia le liste delle pile (non le carte):
  annullare è rimettere l'ultima copia. Niente da "calcolare al contrario".
- **Una sola funzione per le posizioni**: `layoutCards()` dice dove sta ogni carta. Prima e dopo una
  mossa si confrontano le posizioni e le carte spostate scivolano: funziona da solo per mosse,
  pesca, undo e auto-completamento.
- **Un bot che è un suggerimento**: la demo gioca sempre il primo suggerimento. I suggerimenti
  evitano le mosse "avanti e indietro", quindi la demo non gira mai in tondo (`tests/solitaire`
  lo prova su 60 smazzate).
- **Una schermata solo orizzontale**: `menu.lua` e `play.lua` hanno `landscape = true`; a ogni
  cambio di schermata `main.lua` chiama `Display.applyOrientation("landscape")` (sul telefono
  blocca il verso), e tornando al launcher rimette la scelta di GRAPHICS.

- **Due disposizioni, una scelta sola**: `geom()` calcola quanto possono crescere le carte in "top" e
  in "side" e sul telefono usa quella che le fa più grandi. Il resto del gioco non se ne accorge.

Esperimenti: in `game/games/solitaire/settings.lua` cambia `CARD_W`/`CARD_H`, `FAN_UP`, i punti
(`SCORE_*`, `TIME_BONUS`) o la velocità della demo (`DEMO_STEP`).
---

## Test automatico

```sh
love game --frames 120 --shot launcher.png                 # apre, salva uno screenshot, esce
love game --frames 600 --open pong --demo                  # Pong computer contro computer
love game --frames 1200 --open tris --demo                 # Tic Tac Toe computer contro computer
love game --frames 90 --open tris --screen gameover --shot fine.png
love game --frames 60 --size 1920x1080 --shot grande.png   # prova la scala
love tests/tris                                              # regole e minimax di Tic Tac Toe
love game --frames 2400 --open mines --demo                # Minesweeper giocato dal computer
love game --frames 90 --open mines --screen gameover --shot boom.png   # anche: play, won
love tests/mines                                             # regole di Minesweeper
love game --frames 1500 --open 2048 --demo                 # 2048 giocato dal computer
love game --frames 60 --open 2048 --screen gameover --shot fine.png    # anche: play
love tests/2048                                              # regole di 2048 e demo
love game --frames 3000 --open snake --demo                # Snake giocato dal computer
love game --frames 60 --open snake --screen gameover --shot fine.png   # anche: play, pause
love tests/snake                                             # regole di Snake e demo
love game --frames 3000 --open quatris --demo              # Quatris giocato dal computer
love game --frames 30 --open quatris --screen gameover --shot fine.png # anche: play, pause
love tests/quatris                                           # regole di Quatris (SRS, righe, punti) e demo
love game --frames 1500 --open checkers --demo             # Checkers computer contro computer
love game --frames 40 --open checkers --screen gameover --shot fine.png # anche: play, pause
love tests/checkers                                          # regole di Checkers e livelli del computer
love game --frames 1500 --open connect4 --demo             # Connect 4 computer contro computer
love game --frames 120 --open connect4 --screen gameover --shot fine.png # anche: play, pause
love tests/connect4                                          # regole di Connect 4 e livelli del computer
love game --frames 6000 --open simon --demo                # Simon giocato dal computer (lento)
love game --frames 60 --open simon --screen gameover --shot fine.png  # anche: play, pause, free
love tests/simon                                             # regole di Simon, tempi e pattern del free play
love game --frames 3000 --open reversi --demo              # Reversi computer contro computer (lento)
love game --frames 60 --open reversi --screen gameover --shot fine.png # anche: play, pause
love tests/reversi                                           # regole di Reversi, pass, finale e livelli del computer
love game --frames 3000 --open breakout --demo             # Breakout giocato dal computer (lento)
love game --frames 60 --open breakout --screen gameover --shot fine.png # anche: play, pause, clear
love tests/breakout                                          # mattoni, rimbalzi, combo, vite, bonus, livelli e demo
love game --frames 3000 --open solitaire --demo            # Solitaire giocato dal computer (lento)
love game --frames 60 --open solitaire --screen won --shot fine.png    # anche: play, pause, stuck
love tests/solitaire                                         # regole, punti, undo, pesca 1 e 3, suggerimenti, auto e demo
love game --frames 3000 --open chesspuzzles --demo         # Chess Puzzles risolti dal computer
love game --frames 60 --open chesspuzzles --screen solved --shot fine.png # anche: play, hint, pause
love tests/chess                                             # regole degli scacchi (perft, notazione, matto, risolutore)
love tests/chesspuzzles                                      # i 40 problemi sono veri, e la logica di un problema
love game --frames 1500 --open words --demo                # Words giocato dal computer
love game --frames 60 --open words --screen gameover --shot fine.png   # anche: play, lost, pause
love tests/words                                             # liste di parole, colori con le doppie, HARD, salvataggio, demo
love game --frames 3000 --open invaders --demo             # Invaders giocato dal computer
love game --frames 60 --open invaders --screen gameover --shot fine.png # anche: play, clear, pause
love tests/invaders                                          # marcia, colpi sul tratto, protezioni, vite, ondate, nave, demo
love game --frames 3000 --open haunt --demo                # Haunt giocato dal computer
love game --frames 60 --open haunt --screen power --shot luce.png # anche: play, pause, clear, gameover
love tests/haunt                                             # labirinti, svolte, batteria, caratteri dei fantasmi, demo
love game --frames 3000 --open drift --demo                # Drift giocato dal computer
love game --frames 60 --open drift --screen pulse --shot onda.png # anche: play, pause, raider, gameover
love tests/drift                                             # inerzia, bordi, urti sul tratto, catena, onda, ladro, demo
love game --frames 3000 --open delve --demo                # Delve: il computer scende
love game --frames 60 --open delve --screen deep --shot giu.png        # anche: play, levelup, pause, gameover, won
love tests/delve                                             # mappe collegate, regole, salvataggio a metà partita, 40 partite intere
love tests/delve --sim 200 normal                            # bilanciamento: quante ne vince il computer, dove e per mano di chi muore
love game --frames 3000 --open gambit --demo               # Gambit Run giocato dal computer
love game --frames 5 --open gambit --screen jump --shot salto.png      # anche: take, flee, mate, dash, burst, gate, dark, wrong, crash, night, pause, gameover
love tests/gambit                                            # problemi con una sola soluzione, matti, corsa, dito, tastiera
love game --frames 3000 --open leap --demo                 # Leap giocato dal computer
love game --frames 60 --open leap --screen river --shot fiume.png      # anche: play, pause, gameover
love tests/leap                                              # ogni percorso attraversabile, urti, fiume, tane, dita e mouse
love game --frames 3000 --open burst --demo                # Burst giocato dal computer
love game --frames 60 --open burst --screen bomb --shot bomba.png      # anche: play, pause, gameover
love tests/burst                                             # alveare, scoppi, rimbalzi, pressa, bomba, dita e mouse
love game --frames 3000 --open crates --demo               # Crates: la strada più corta, livello dopo livello
love game --frames 60 --open crates --screen gameover --shot fine.png  # anche: play, pause
love tests/crates                                            # passi e spinte, tocco, storia, OGNI livello risolto dal BFS (par = minimo)
love game --frames 3000 --open lights --demo               # Lights risolto con l'eliminazione di Gauss
love tests/lights                                            # la croce, il risolutore, i 50 livelli spegnibili davvero
love game --frames 2500 --open slide --demo                # Slide: mescola poco e risolve con IDA*
love game --frames 3000 --open mill --demo                 # Mill: il Mulino, computer contro computer (lento)
love tests/mill                                              # tavoliere, mulini, cattura, volo, blocco, patta e livelli del computer
love tests/slide                                             # scorrere, parità, mescolamento sempre risolvibile, IDA* sul 3x3
love game --frames 3000 --open freecell --demo             # FreeCell: il risolutore trova la strada, poi gioca
love tests/freecell                                          # smazzata #1 classica, file di carte, celle, carte sicure, risolutore
love game --frames 2000 --open blackjack --demo            # Blackjack con la strategia di base
love tests/blackjack                                         # totali soft/hard, banco, pagamenti, split/double, strategia
love game --frames 3000 --open hearts --demo               # Hearts: quattro CPU
love tests/hearts                                            # passaggio, regole delle prese, luna, 30 partite intere fra CPU
love game --frames 3000 --open holdem --demo               # Holdem: cinque CPU
love game --frames 60 --open holdem --screen showdown --shot mano.png  # anche: play, deal, folded, pause, over, won
love tests/holdem                                            # valore delle mani, puntate, piatti a parte, tornei interi, salvataggio
love tests/holdem --sim 200                                  # quanto vince un livello del computer contro un altro
love game --frames 3000 --open memory --demo               # Memory giocato dal computer
love game --frames 60 --open memory --screen versus --shot sfida.png   # anche: play, pause, gameover
love tests/memory                                            # coppie, turni, e il computer che ricorda solo ciò che ha visto
love game --frames 3000 --open chess --demo                # Chess: quattro partite celebri
love game --frames 60 --open chess --screen promo --shot promozione.png # anche: play, check, facing, pause, gameover, draw
love tests/chessgame                                         # matto, patte, resa, UNDO, salvataggio, le partite della demo
love tests/chessplay                                         # la stessa partita con dita, mouse e tasti finti
love game --frames 3000 --open battleship --demo           # Battleship: due computer
love game --frames 60 --open battleship --screen place --shot navi.png # anche: play, pause, gameover, lost
love tests/battleship                                        # piazzare, girare, sparare, e i tre livelli del computer
love game --frames 3000 --open sudoku --demo               # Sudoku risolto e spiegato dal computer
love game --frames 60 --open sudoku --screen notes --shot appunti.png  # anche: play, pause, gameover
love tests/sudoku                                            # una sola soluzione, difficoltà, suggerimenti, salvataggio
love game --frames 3000 --open swarm --demo                # Swarm difeso dal computer
love game --frames 60 --open swarm --screen tower --shot torre.png      # anche: play, gates, pause, gameover, lost
love tests/swarm                                             # sentieri, soldi, torri, ondate; con --balance confronta le strategie
love tests/history                                           # core/history.lua: undo, redo, reset, limite
love game --frames 60 --page 2 --shot pagina2.png          # il launcher sulla seconda pagina
love game --frames 90 --press pagedown@20,right@40 --shot t.png        # "preme" tasti a certi frame
love tests/update                                            # check for updates (con una repo git finta, senza rete)
love game --frames 30 --open updates --update-status available --shot upd.png   # anche: idle, uptodate, offline, error, plugin, apk
```

Gli screenshot finiscono nella cartella dei salvataggi di LÖVE (`omarcade`).
(Si usa `--open` e non `--game` perché `--game` è già un'opzione di LÖVE.)

---

## Grafica nitida a ogni dimensione (anche 4K)

OmArcade non disegna su una tela piccola poi ingrandita: forme e font vengono disegnati
direttamente ai pixel veri della finestra (`core/screen.lua` scala tutto, `core/fonts.lua`
crea i font alla dimensione in pixel giusta). Per questo non servono opzioni tipo
FIT / INTEGER / STRETCH o filtri SHARP / SMOOTH.

- **Windows con scala 150-200%** (tipico su 4K): LÖVE 11 di suo non si dichiara "DPI aware",
  e Windows ingrandiva la finestra come una foto (sfocata). `conf.lua` ora lo dichiara prima
  di aprire la finestra (`SetProcessDpiAwarenessContext`), così arrivano i pixel veri.
- **Ridimensionamento**: i font sono in cache per dimensione in pixel e il file `.ttf` si legge
  una volta sola, quindi trascinare il bordo non ricrea più tutti i font a ogni passo.
- **Limite noto di Windows**: mentre tieni premuto il mouse sulla barra del titolo o sul bordo,
  Windows ferma il programma finché non molli (succede a tutti i giochi LÖVE 11 / SDL2).

### Schermata GRAPHICS

Dal launcher: tasto `G` o pillola **GRAPHICS** in alto. `↑/↓` scelgono, `←/→`, `Invio`, clic o
tocco cambiano il valore; si salva subito in `arcade-graphics.txt` (cartella dei salvataggi).

La stessa lista si apre anche **durante una partita**: pausa, poi **OPTIONS**. La partita resta ferma
sotto e BACK riporta alla pausa. In cima ci sono le opzioni del gioco, se la sua scheda ha
`options` (oggi Holdem, con ODDS). 2048, Minesweeper e Tic Tac Toe non hanno la pausa, quindi lì no.

![Le opzioni dalla pausa](screenshots/pause-options.png)

| Riga | Valori | Default |
|------|--------|---------|
| THEME | LIGHT / DARK / PAPER / TABLE: l'aspetto di tutto (launcher e giochi), vedi `core/theme.lua`. DEFAULTS non lo cambia | LIGHT |
| ORIENTATION | AUTO / PORTRAIT / LANDSCAPE (solo col dito: telefono e tablet; LANDSCAPE non usa mai il disegno verticale; Solitaire resta sempre in orizzontale) | AUTO |
| DISPLAY | WINDOW / FULLSCREEN (come `F11`) | come l'ultima volta |
| VSYNC | ON / OFF | ON |
| FPS LIMIT | 60 / 120 / 144 / 240 / OFF (vale solo con VSYNC OFF) | OFF |
| ANTIALIAS | OFF / 2X / 4X / 8X (MSAA: bordi lisci; su 4K più alto = più lento) | 2X |
| DEFAULTS | rimette i valori consigliati | |

Il tema scuro rovescia i ruoli, non i nomi: `Ui.C.white` è la superficie in rilievo (tasti,
carte, caselle chiare), che al buio diventa grigio scuro; `Ui.C.ink` è il segno sopra, che
diventa quasi bianco. Le pedine di Checkers, Connect 4 e Reversi invece restano DARK scure e
LIGHT chiare (`Ui.C.stoneDark`, `stoneLight`), così le scritte "YOU (DARK)" restano vere.
Un colore nuovo va aggiunto in tutti e quattro i temi di `core/theme.lua`, mai scritto a mano nel gioco.
Fa eccezione Gambit Run, che ha i suoi quattro gruppi di colori in `games/gambit/art/style.lua` e `palette.lua`.

#### I temi classici: PAPER e TABLE

![PAPER](screenshots/launcher-paper.png)
![TABLE](screenshots/freecell-table.png)

PAPER (avorio e rosso scuro) e TABLE (panno verde e oro) sono pensati per leggere bene. Oltre ai
colori cambiano il disegno; il codice lo chiede con `Theme.classic`:

- `Dot.draw` scrive con il font Inter invece dei punti, alto uguale e mai più largo: i giochi non
  devono fare niente.
- Le carte hanno semi lisci, rossi e neri; le scacchiere sono di legno e i pezzi degli scacchi
  sono quelli dei libri. Niente oscilloscopio, e al posto delle manopole solo nome e valore.
- `Theme.hue("red")` dà le tinte in più (Quatris, Simon, Codebreaker, Words, i numeri di
  Minesweeper) e `Theme.onHue(c)` il colore della scritta sopra.
- I segni **sopra** una scacchiera usano `Ui.C.mark`, non `accent`: l'oro sul legno non si vede.
- Un testo che nomina un colore si scrive con la parola chiave, es. `"Eat the {accent} food"`:
  `Theme.words` mette orange, red o gold. Nelle RULES è automatico.

Per gli screenshot: `love game --frames 60 --open graphics --size 3840x2160 --shot g.png`.

---

## Installare

Come si installa (catalogo di Omarchy, script dalla repo, Windows) e come funziona
"CHECK FOR UPDATES": vedi [Installazione](installazione.md).
