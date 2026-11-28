# LUA – Esercizi con LÖVE

Progetto di apprendimento di Lua con il framework [LÖVE (Love2D)](https://love2d.org/).
Il codice è organizzato in **stati** (schermate) gestiti da un piccolo State Manager.

> 📖 La documentazione del progetto (scopo, installazione, struttura, stile, come aggiungere un gioco) è nella [wiki in `docs/`](docs/README.md).

## Requisiti

- [LÖVE](https://love2d.org/) 11.x

## Avvio

Dalla cartella del repository:

```sh
love "Hello World"
```

Su Windows (esempio):

```sh
love "C:\percorso\del\repo\LUA\Hello World"
```

La console è abilitata in `conf.lua`, così i messaggi di `print` sono visibili durante l'esecuzione.

## Struttura

```
Hello World/
├── conf.lua           -- configurazione finestra e console
├── main.lua           -- callback LÖVE, tasti globali, stato iniziale
├── state_manager.lua  -- gestione stato corrente (switch/enter/leave + delega)
└── states/
    ├── hello.lua      -- schermata "Hello World"
    ├── timer.lua      -- timer basato su dt
    └── movement.lua   -- player con accelerazione, attrito e debug vettori
```

Ogni stato è una tabella che può definire `enter`, `leave`, `update`, `draw` e `keypressed`;
lo State Manager chiama solo le funzioni presenti.

## Comandi

### Globali

| Tasto | Azione |
|-------|--------|
| `1`   | Stato Hello |
| `2`   | Stato Timer |
| `3`   | Stato Movement (stato iniziale) |

### Timer

| Tasto | Azione |
|-------|--------|
| `R`   | Azzera il timer |

### Movement

| Tasto            | Azione |
|------------------|--------|
| `WASD` / frecce  | Muove il player |
| `+` / `-`        | Aumenta / diminuisce la velocità massima (minimo 50) |
| `V`              | Mostra / nasconde i vettori velocità |
| `R`              | Reset di timer, posizione, velocità e debug |

## Lo stato Movement

- **Direzione normalizzata**: in diagonale non si va più veloci.
- **Accelerazione** (1500 px/s²) finché si tiene premuto un tasto, con velocità limitata a `speed`.
- **Attrito** esponenziale quando non c'è input: il player scivola e si ferma gradualmente.
- **Clamp ai bordi**: il player resta sempre dentro la finestra.
- **Timer** in basso a destra, che avanza solo mentre ci si muove.
- **Debug vettori**: velocità (rosso), componente X (blu), componente Y (verde).

---

# Arcade – la piattaforma di mini giochi

Tutti i giochi vivono in un'unica app, **Arcade**, con l'aspetto di un piccolo strumento
elettronico: corpo grigio chiaro, display bianco a griglia di punti, un solo colore di accento
(arancione), scritte monospace, numeri a matrice di punti, manopole e suoni da mini synth.
Si apre su una griglia di "cartucce": scegli il gioco con le frecce (o il mouse) e premi Invio.

```sh
love Arcade                 # dalla cartella del repository
love Arcade --open tris     # apre subito un gioco (pong, tris, mines, 2048, snake, quatris)
```

| Launcher | Pong | Tic Tac Toe | Minesweeper | 2048 | Snake | Quatris |
|----------|------|------|--------------|------|-------|---------|
| ![launcher](Arcade/screenshots/launcher.png) | ![pong](Arcade/screenshots/pong-play.png) | ![tris](Arcade/screenshots/tris-play.png) | ![mine](Arcade/screenshots/mines-play.png) | ![2048](Arcade/screenshots/2048-play.png) | ![snake](Arcade/screenshots/snake-play.png) | ![quatris](Arcade/screenshots/quatris-play.png) |

Giochi disponibili: **Pong**, **Tic Tac Toe** (il tris), **Minesweeper** (il campo minato), **2048**, **Snake**
e **Quatris** (il nostro Tetris). Gli id per `--open` (e le cartelle in `games/`) sono `pong`, `tris`,
`mines`, `2048`, `snake`, `quatris`, così i record già salvati non si perdono. I testi dei giochi sono in inglese.

### Le pagine del launcher

I giochi stanno in **pagine da 6 slot** (3 x 2, oppure 2 x 3 se la finestra è alta), messe in fila
come su un nastro: c'è sempre almeno uno slot libero, e quando i giochi riempiono una pagina ne
compare una nuova da sola. Sotto la griglia un indicatore a punti (la pagina attuale è la "pillola"
arancione) e `PAGE 01 / 02`; ai lati due frecce a punti, spente se da quella parte non c'è niente.

| Pagina 1 | Pagina 2 |
|----------|----------|
| ![pagina 1](Arcade/screenshots/launcher.png) | ![pagina 2](Arcade/screenshots/launcher-page2.png) |

| Comando | Azione |
|---------|--------|
| `PgUp` / `PgDn` (o `Q` / `E`, `[` / `]`) | Pagina prima / dopo |
| `←` / `→` oltre il bordo della griglia | Passa alla pagina vicina (e dall'ultima torna alla prima) |
| Rotella del mouse / due dita sul touchpad | Sfoglia le pagine |
| Clic sulle frecce ai lati | Sfoglia le pagine |
| Trascina di lato (mouse o dito) | Sfoglia le pagine; un tocco fermo su una carta la apre |
| `1`-`6` | Apre lo slot della pagina che stai guardando |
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
| `F11` o `Alt`+`Invio` | Schermo intero (ricordato al prossimo avvio) |

La finestra parte grande circa l'80% dello schermo e si può ridimensionare: tutto scala in
proporzione (16:9), con il testo che resta nitido.

## Struttura

```
Arcade/
├── conf.lua              -- finestra 960x540, console, hook errori per i test
├── main.lua              -- passo fisso, scala, mouse, elenco dei giochi, opzioni di test
├── core/                 -- il "kit" condiviso da tutti i giochi
│   ├── layout.lua        -- misure della tela e del display (uguali per tutti)
│   ├── screen.lua        -- scala la tela 960x540 nella finestra, converte il mouse
│   ├── state_manager.lua -- come in Hello World, + parametri, mouse e rotella
│   ├── registry.lua      -- launcher + lista dei giochi (evita require circolari)
│   ├── fonts.lua         -- JetBrains Mono, ricreato nitido a ogni scala
│   ├── dotfont.lua       -- testo a matrice di punti 5x7
│   ├── ui.lua            -- palette, display, manopole, oscilloscopio, legenda tasti
│   ├── sfx.lua           -- mini synth: strumenti (pluck, campana FM, arpeggi, click)
│   ├── update.lua        -- controlla e installa gli aggiornamenti (via git)
│   └── update_thread.lua -- ...in un thread, così la finestra non si blocca
├── launcher/launcher.lua -- la griglia dei giochi, a pagine da 6
├── launcher/updates.lua  -- la schermata UPDATES ("check for updates")
├── games/
│   ├── pong/             -- init.lua (scheda) + settings + states/ (menu, play, gameover)
│   ├── tris/             -- init.lua + settings + logic.lua + marks.lua + states/
│   ├── mines/            -- init.lua + settings + logic.lua + tiles.lua + scores.lua + states/
│   ├── 2048/             -- init.lua + settings + logic.lua + tiles.lua + scores.lua + states/
│   ├── snake/            -- init.lua + settings + logic.lua + scores.lua + states/ (menu, play)
│   └── quatris/          -- init.lua + settings + logic.lua + tiles.lua + scores.lua + states/ (menu, play)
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

Esperimenti: cambia i valori in `Arcade/games/pong/settings.lua` (`CPU_SPEED`, `BALL_SPEEDUP`,
`MAX_BOUNCE_ANGLE`, `WIN_SCORE`) oppure `Ui.C.accent` in `core/ui.lua`: cambia colore a
tutta la piattaforma.

---

## Tic Tac Toe

Tre in fila, a round: vince la partita chi vince per primo 3 round (al meglio di 5).
Chi inizia si alterna a ogni round. Tu sei **X** (nera), il computer è **O** (arancione).

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](Arcade/screenshots/tris-menu.png) | ![partita](Arcade/screenshots/tris-play.png) | ![fine](Arcade/screenshots/tris-gameover.png) |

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

Esperimenti: in `Arcade/games/tris/settings.lua` cambia `LEVELS` (es. `best = 0.5`),
`ROUNDS`, `CPU_DELAY`, oppure `CELL` per una griglia più grande.

---

## Minesweeper

Scopri tutte le caselle senza mine. Ogni numero dice quante mine ci sono nelle 8 caselle
intorno. Il primo clic è sempre sicuro e apre una zona vuota. Tre campi: **EASY** 9x9 con 10
mine, **MEDIUM** 16x16 con 40, **EXPERT** 30x16 con 99. Il record (tempo migliore) di ogni
campo viene salvato.

| Menu | Partita | Boom | Vinta |
|------|---------|------|-------|
| ![menu](Arcade/screenshots/mines-menu.png) | ![partita](Arcade/screenshots/mines-play.png) | ![boom](Arcade/screenshots/mines-gameover.png) | ![vinta](Arcade/screenshots/mines-won.png) |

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
  nella cartella dei salvataggi del gioco (`arcade-fabio`).
- **Un piccolo risolutore**: la DEMO applica le due regole di base del gioco (`Logic.hint`) e
  tira a indovinare quando non basta, come una persona.

Esperimenti: in `Arcade/games/mines/settings.lua` aggiungi un campo a `LEVELS` (es. 20x12 con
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
| ![menu](Arcade/screenshots/2048-menu.png) | ![partita](Arcade/screenshots/2048-play.png) | ![fine](Arcade/screenshots/2048-gameover.png) |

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

Esperimenti: in `Arcade/games/2048/settings.lua` cambia `SLIDE_TIME` (animazioni più lente),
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
| ![menu](Arcade/screenshots/snake-menu.png) | ![partita](Arcade/screenshots/snake-play.png) | ![fine](Arcade/screenshots/snake-gameover.png) |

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

Esperimenti: in `Arcade/games/snake/settings.lua` cambia `COLS`/`ROWS` (campo più grande o più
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
| ![menu](Arcade/screenshots/quatris-menu.png) | ![partita](Arcade/screenshots/quatris-play.png) | ![fine](Arcade/screenshots/quatris-gameover.png) |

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

Esperimenti: in `Arcade/games/quatris/settings.lua` cambia `LOCK_DELAY`, `DAS` e `ARR` (la
sensazione dei controlli), `LINES_PER_LEVEL`, `NEXT_COUNT` (quanti pezzi vedi in anticipo) o
`ROWS` (un pozzo più alto).

---

## Test automatico

```sh
love Arcade --frames 120 --shot launcher.png                 # apre, salva uno screenshot, esce
love Arcade --frames 600 --open pong --demo                  # Pong computer contro computer
love Arcade --frames 1200 --open tris --demo                 # Tic Tac Toe computer contro computer
love Arcade --frames 90 --open tris --screen gameover --shot fine.png
love Arcade --frames 60 --size 1920x1080 --shot grande.png   # prova la scala
love tests/tris                                              # regole e minimax di Tic Tac Toe
love Arcade --frames 2400 --open mines --demo                # Minesweeper giocato dal computer
love Arcade --frames 90 --open mines --screen gameover --shot boom.png   # anche: play, won
love tests/mines                                             # regole di Minesweeper
love Arcade --frames 1500 --open 2048 --demo                 # 2048 giocato dal computer
love Arcade --frames 60 --open 2048 --screen gameover --shot fine.png    # anche: play
love tests/2048                                              # regole di 2048 e demo
love Arcade --frames 3000 --open snake --demo                # Snake giocato dal computer
love Arcade --frames 60 --open snake --screen gameover --shot fine.png   # anche: play, pause
love tests/snake                                             # regole di Snake e demo
love Arcade --frames 3000 --open quatris --demo              # Quatris giocato dal computer
love Arcade --frames 30 --open quatris --screen gameover --shot fine.png # anche: play, pause
love tests/quatris                                           # regole di Quatris (SRS, righe, punti) e demo
love Arcade --frames 60 --page 2 --shot pagina2.png          # il launcher sulla seconda pagina
love Arcade --frames 90 --press pagedown@20,right@40 --shot t.png        # "preme" tasti a certi frame
love tests/update                                            # check for updates (con una repo git finta, senza rete)
love Arcade --frames 30 --open updates --update-status available --shot upd.png   # anche: idle, uptodate, offline, updated, failed
```

Gli screenshot finiscono nella cartella dei salvataggi di LÖVE (`arcade-fabio`).
(Si usa `--open` e non `--game` perché `--game` è già un'opzione di LÖVE.)

---

## Installare su Omarchy e su Windows

Il codice usa solo percorsi relativi e `love.filesystem`, quindi è uguale su ogni sistema.

### Omarchy (Arch + Hyprland)

```sh
gh auth login                          # la repo è privata: una volta sola
gh repo clone FabioCuccaro/LUA ~/LUA   # (se manca gh: sudo pacman -S github-cli)
~/LUA/tools/install-linux.sh
```

Se LÖVE manca, lo script propone `sudo pacman -S --needed love` (è l'unico passo con sudo).
Poi trovi **Arcade** con la sua icona nel menu delle app (Super + Spazio), oppure scrivi
`arcade` nel terminale. Tutto il resto resta nella tua home:

| Cosa | Dove |
|------|------|
| Il gioco | `~/.local/share/arcade/game/` |
| Il comando `arcade` | `~/.local/bin/arcade` |
| Voce del menu e icona | `~/.local/share/applications/arcade.desktop`, `~/.local/share/icons/hicolor/512x512/apps/arcade.png` |
| Record e impostazioni | `~/.local/share/love/arcade-fabio/` (li crea il gioco) |

| Comando | Cosa fa |
|---------|---------|
| `arcade` | Gioca (anche `arcade --open tris`) |
| `arcade --fullscreen` / `arcade --windowed` | Questa volta a schermo intero / in finestra |
| `arcade --update` | `git pull` nella repo e reinstalla (i record restano) |
| `arcade --version` | Versione installata |
| `arcade --uninstall` | Disinstalla; i record restano (`--uninstall --purge` cancella anche quelli) |

**La finestra su Hyprland.** Di default Hyprland affianca Arcade alle altre finestre (tiling):
va benissimo, la grafica riempie qualunque forma. `F11` passa a schermo intero e lo ricorda.
Se vuoi che parta sempre in un modo, installa con `tools/install-linux.sh --fullscreen`
(oppure `--windowed`; `--auto` torna al default). Nel menu, sulla voce Arcade, ci sono anche le
azioni "Schermo intero" e "In finestra". Per una regola di Hyprland (es. finestra flottante) la
classe della finestra è `arcade`: copia la sintassi da un file in
`~/.local/share/omarchy/default/hypr/apps/`, perché cambia tra le versioni di Hyprland.

Rilanciare `tools/install-linux.sh` equivale ad aggiornare. Lo stesso aggiornamento si fa
anche dentro il gioco, dalla schermata UPDATES (vedi sotto). Funziona anche su altre distribuzioni
Linux, basta installare LÖVE 11.5 prima.

### Check for updates (dentro il gioco)

![updates](Arcade/screenshots/updates.png)

Nel launcher premi `U` (o clicca **UPDATES** in alto), poi `Invio` su **CHECK**. Arcade chiede
a GitHub se sul ramo `main` ci sono commit che non hai e risponde **UP TO DATE**,
**NEW VERSION** (quanti cambiamenti, ultimo commit), **OFFLINE** o **SIGN IN**. Non controlla
niente da solo: solo quando lo chiedi (oppure `arcade --check-updates` per controllare all'avvio).
Se c'è una versione nuova, **UPDATE** la installa e **RESTART** riavvia Arcade già aggiornato.

Come funziona: LÖVE non sa fare richieste HTTPS, e la repo è privata (l'API pubblica di GitHub
non la vede). Ma Arcade viene sempre da un `git clone`, e git sa già entrare con le tue
credenziali di `gh`. Quindi il gioco esegue, in un thread, `git fetch origin main` e conta i
commit nuovi (`git rev-list`). Niente librerie in più, la finestra non si blocca, e git non
chiede mai la password (se manca il login dice **SIGN IN**: `gh auth login`).

| Da dove giochi | Versione che hai | UPDATE fa |
|----------------|------------------|-----------|
| Installato con `tools/install-linux.sh` | il file `VERSION` nella copia del gioco (sha + percorso della repo) | `arcade --update` (git pull + reinstalla) |
| `love Arcade` dalla repo (anche Windows) | `HEAD` della repo | `git pull --ff-only origin main`, solo se sei sul ramo `main` |
| `arcade.exe` / `.love` (niente repo) | non si sa | niente: dice dove scaricare la versione nuova |

Se l'aggiornamento non riesce (es. modifiche locali nella repo) mostra **FAILED** con il
messaggio di git e il comando da lanciare a mano. Il ramo controllato e la pagina del progetto
sono `Update.BRANCH` e `Update.PAGE` in `Arcade/core/update.lua`.

### Windows

Un gioco LÖVE si distribuisce come file **`.love`**: uno ZIP della cartella `Arcade`
(`tools/build.sh love` crea `build/arcade.love`). Per Windows scarica `love-11.5-win64.zip` da [love2d.org](https://love2d.org/) e scompattalo,
poi (da Git Bash, WSL o Linux):

```sh
tools/build.sh win /percorso/love-11.5-win64   # crea build/arcade-win64.zip con arcade.exe
```

Dentro lo ZIP c'è `arcade.exe` (LÖVE "fuso" con il gioco) più le DLL: si copia la cartella
dove si vuole e si avvia con doppio clic, senza installare LÖVE.

Passi futuri, quando i giochi saranno pronti: un installer per Windows, un pacchetto per Linux
(PKGBUILD o AppImage, utile per chi non ha la repo) e una pagina su itch.io.
L'icona si rigenera con `python3 tools/make-icon.py Arcade/assets/icon/arcade.png`.
