# Giochi

[← Wiki](README.md)

Il launcher mostra i giochi divisi in **categorie**, sempre in vista; ogni gioco sceglie la sua con `category = "..."` nella
scheda (`games/<id>/init.lua`); un gioco senza categoria finisce in OTHER, che compare solo se serve:

| Categoria | Giochi |
|-----------|--------|
| ARCADE | Pinball, Trails, Burrow, Fuse, Crawler, Skyhop, Touchdown, Skyguard, Gambit Run, Leap, Burst, Delve, Swarm, Drift, Haunt, Pong, Snake, Quatris, Breakout, Flap, Invaders |
| LOGIC | Pegs, Hanoi, Kakuro, Hangman, Pipes, Links, Triplet, Nonogram, Sudoku, Tic Tac Toe, Minesweeper, 2048, Simon, Codebreaker, Chess Puzzles, Words, Crates, Lights, Slide |
| CARDS | Spider, Pyramid, TriPeaks, Video Poker, Crazy Eights, Gin Rummy, Spades, Holdem, Memory, Solitaire, FreeCell, Blackjack, Hearts |
| BOARD | Go, Domino, Yacht, Mancala, Dots, Gomoku, Backgammon, Chess, Battleship, Checkers, Connect 4, Reversi, Mill |

I giochi sono **quadrati** con l'anteprima e il titolo sotto: 15 per pagina su PC (5 x 3) e sul
telefono dritto (3 x 5), 12 sul telefono girato (6 x 2). Le pagine delle categorie sono in fila:
dopo l'ultima di ARCADE viene la prima di LOGIC, e non c'è un limite. Le categorie sono elencate
in `game/launcher/categories.lua`: per aggiungerne una basta una riga.
Si sfoglia trascinando, con la rotella, con `PgUp`/`PgDn` (o `Q`/`E`) o con `←`/`→` oltre il
bordo; `Tab` o un clic sul suo pulsante portano a una categoria. `Esc` (o il gesto indietro del
telefono) torna alla prima pagina, e da lì chiude.
In GRAPHICS > TILES si sceglie tra la foto della partita (PHOTO) e il disegno del gioco (ICON).
Gli id (usati da `--open` e come nomi delle cartelle in `game/games/`) sono rimasti
quelli originali, così i record già salvati non si perdono.

| Gioco | id | Cartella | Record salvato |
|-------|----|----------|----------------|
| Pong | `pong` | `games/pong/` | – |
| Tic Tac Toe | `tris` | `games/tris/` | – |
| Minesweeper | `mines` | `games/mines/` | tempo migliore per campo |
| 2048 | `2048` | `games/2048/` | punteggio e tessera più grande |
| Snake | `snake` | `games/snake/` | punti e lunghezza massima, per WALLS e per WRAP |
| Quatris | `quatris` | `games/quatris/` | punti, righe e livello più alto |
| Checkers | `checkers` | `games/checkers/` | vinte, perse, patte e vittoria più veloce, per livello |
| Connect 4 | `connect4` | `games/connect4/` | vinte, perse, patte e vittoria più veloce, per livello |
| Simon | `simon` | `games/simon/` | sequenza più lunga e partite giocate, per velocità |
| Reversi | `reversi` | `games/reversi/` | vinte, perse, patte e vittoria più larga, per livello |
| Breakout | `breakout` | `games/breakout/` | punti migliori, livello più alto e partite, per velocità |
| Solitaire | `solitaire` | `games/solitaire/` | giocate, vinte, serie, punti, tempo e mosse migliori, per DRAW 1 e DRAW 3 |
| Flap | `flap` | `games/flap/` | porte migliori e partite giocate, per velocità |
| Codebreaker | `codebreaker` | `games/codebreaker/` | giocate, vinte e meno tentativi, per livello |
| Chess Puzzles | `chesspuzzles` | `games/chesspuzzles/` | per ogni problema: soluzione vista, risolto con aiuto, risolto al primo colpo |
| Words | `words` | `games/words/` | giocate, vinte, serie attuale e migliore, vinte in 1-7 tentativi, per livello; più la parola lasciata a metà |
| Invaders | `invaders` | `games/invaders/` | punti migliori, ondata più alta e partite, per velocità |
| Haunt | `haunt` | `games/haunt/` | punti migliori, casa più lontana e partite, per velocità |
| Drift | `drift` | `games/drift/` | punti migliori, ondata più alta e partite, per velocità |
| Delve | `delve` | `games/delve/` | punti migliori, piano più profondo, partite e amuleti, per livello; più la partita in corso |
| Gambit Run | `gambit` | `games/gambit/` | punti migliori, ostacoli superati e partite, per modo |
| Leap | `leap` | `games/leap/` | punti migliori, percorso più lontano e partite, per velocità |
| Burst | `burst` | `games/burst/` | punti migliori, round più alto e partite, per livello |
| Crates | `crates` | `games/crates/` | meno passi per ogni livello finito (sblocca il successivo) |
| Lights | `lights` | `games/lights/` | meno pressioni per ogni livello finito (sblocca il successivo) |
| Slide | `slide` | `games/slide/` | meno mosse, tempo migliore e partite risolte, per misura |
| FreeCell | `freecell` | `games/freecell/` | giocate, vinte, serie attuale e migliore, tempo e mosse migliori |
| Blackjack | `blackjack` | `games/blackjack/` | le fiches (si continua la volta dopo), il massimo raggiunto, mani, vinte, blackjack, ricariche |
| Hearts | `hearts` | `games/hearts/` | partite, vinte, punteggio più basso in una vittoria, lune |
| Holdem | `holdem` | `games/holdem/` | tornei, vinti, secondi posti, mani e piatto più grande, per livello; più il torneo in corso |
| Mill | `mill` | `games/mill/` | vinte, perse, patte e vittoria più larga, per livello |
| Memory | `memory` | `games/memory/` | meno tentativi e tempo migliore da soli, partite e vinte contro il computer, per livello |
| Chess | `chess` | `games/chess/` | vinte dal Bianco, dal Nero, patte; la vista; la partita in corso |
| Battleship | `battleship` | `games/battleship/` | battaglie, vinte e meno colpi in una vittoria, per livello |
| Sudoku | `sudoku` | `games/sudoku/` | schemi risolti e tempo migliore (senza aiuti), per livello; più lo schema lasciato a metà |
| Swarm | `swarm` | `games/swarm/` | partite, vinte, ondata più lontana e stelle, per mappa |
| Skyguard | `skyguard` | `games/skyguard/` | record (`core/arcade.lua`) |
| Touchdown | `touchdown` | `games/touchdown/` | record (`core/arcade.lua`) |
| Skyhop | `skyhop` | `games/skyhop/` | record (`core/arcade.lua`) |
| Crawler | `crawler` | `games/crawler/` | record (`core/arcade.lua`) |
| Fuse | `fuse` | `games/fuse/` | record (`core/arcade.lua`) |
| Burrow | `burrow` | `games/burrow/` | record (`core/arcade.lua`) |
| Trails | `trails` | `games/trails/` | record (`core/arcade.lua`) |
| Pinball | `pinball` | `games/pinball/` | record (`core/arcade.lua`) |
| Spider | `spider` | `games/spider/` | record (`core/cardtable.lua`) |
| Pyramid | `pyramid` | `games/pyramid/` | record (`core/cardtable.lua`) |
| TriPeaks | `tripeaks` | `games/tripeaks/` | record (`core/cardtable.lua`) |
| Video Poker | `videopoker` | `games/videopoker/` | record (`core/cardtable.lua`) |
| Crazy Eights | `crazyeights` | `games/crazyeights/` | record (`core/cardtable.lua`) |
| Gin Rummy | `ginrummy` | `games/ginrummy/` | record (`core/cardtable.lua`) |
| Spades | `spades` | `games/spades/` | record (`core/cardtable.lua`) |
| Nonogram | `nonogram` | `games/nonogram/` | record per livello (`core/puzzle.lua`) |
| Triplet | `triplet` | `games/triplet/` | record per livello (`core/puzzle.lua`) |
| Links | `links` | `games/links/` | record per livello (`core/puzzle.lua`) |
| Pipes | `pipes` | `games/pipes/` | record per livello (`core/puzzle.lua`) |
| Hangman | `hangman` | `games/hangman/` | record per livello (`core/puzzle.lua`) |
| Kakuro | `kakuro` | `games/kakuro/` | record per livello (`core/puzzle.lua`) |
| Hanoi | `hanoi` | `games/hanoi/` | record per livello (`core/puzzle.lua`) |
| Pegs | `pegs` | `games/pegs/` | record per livello (`core/puzzle.lua`) |
| Backgammon | `backgammon` | `games/backgammon/` | vinte, perse, patte, partite in due; più la partita in corso |
| Gomoku | `gomoku` | `games/gomoku/` | vinte, perse, patte, partite in due; più la partita in corso |
| Dots | `dots` | `games/dots/` | vinte, perse, patte, partite in due; più la partita in corso |
| Mancala | `mancala` | `games/mancala/` | vinte, perse, patte, partite in due; più la partita in corso |
| Yacht | `yacht` | `games/yacht/` | vinte, perse, patte, partite in due; più la partita in corso |
| Domino | `domino` | `games/domino/` | vinte, perse, patte, partite in due; più la partita in corso |
| Go | `go` | `games/go/` | vinte, perse, patte, partite in due; più la partita in corso |

I comandi completi e "cosa si impara" con ogni gioco sono nel [Manuale](manuale.md).

## Pong

![Pong](screenshots/pong-play.png)

Vince chi arriva per primo a 5 punti. Modalità: contro il computer, 2 giocatori, demo.
`W` `S` muovono la racchetta sinistra (contro il computer vanno bene anche le frecce),
`↑` `↓` la destra in due giocatori, `P` mette in pausa.
In verticale (telefono dritto) il campo è girato: tu in basso, il computer o P2 in alto,
racchette che vanno a destra e sinistra (`A` `D` per P1, `←` `→` per P2). In due si mette il
telefono sul tavolo: ognuno trascina nella sua metà, e il punteggio di P2 è capovolto verso di lui.

**Si impara**: passo fisso a 60 Hz, collisioni AABB, angolo di rimbalzo, un'AI semplice e
battibile, suoni sintetizzati (pluck e campana FM), risoluzione virtuale 960x540.

## Tic Tac Toe

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/tris-menu.png) | ![partita](screenshots/tris-play.png) | ![fine](screenshots/tris-gameover.png) |

Tre in fila, al meglio di 5 round; chi inizia si alterna. Tu sei **X** (nera), il computer
è **O** (arancione). Difficoltà EASY, MEDIUM, PRO (imbattibile). Frecce o `1`-`9` per la
casella, `Invio` per segnare.

**Si impara**: gioco a turni, regole separate dalla grafica (`logic.lua` si prova da sola),
minimax, difficoltà con una probabilità, animazioni con `progress` da 0 a 1.

## Minesweeper

| Menu | Partita | Boom | Vinta |
|------|---------|------|-------|
| ![menu](screenshots/mines-menu.png) | ![partita](screenshots/mines-play.png) | ![boom](screenshots/mines-gameover.png) | ![vinta](screenshots/mines-won.png) |

Tre campi: **EASY** 9x9 con 10 mine, **MEDIUM** 16x16 con 40, **EXPERT** 30x16 con 99.
Il primo clic è sempre sicuro. Clic sinistro scopre, clic destro (o `F`) mette la
bandierina, clic su un numero fa l'"accordo", `R` ricomincia.

**Si impara**: griglia in una lista, flood fill con una coda, logica e animazione separate
(apertura "a onda"), salvataggio con `love.filesystem`, un piccolo risolutore per la demo.

## 2048

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/2048-menu.png) | ![partita](screenshots/2048-play.png) | ![fine](screenshots/2048-gameover.png) |

Frecce, `WASD` o trascinamento col mouse per far scivolare le tessere; `U`/`Z`/`Backspace`
annulla l'ultima mossa, `R` ricomincia. Le tessere usano solo grigi, arancioni e nero,
alternati; il 2048 è nero con il numero arancione.

**Si impara**: una funzione per 4 direzioni, una fusione per mossa, annulla con una copia,
animazione dai dati, swipe senza eventi nuovi, note su scala pentatonica, demo expectimax.

## Snake

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/snake-menu.png) | ![partita](screenshots/snake-play.png) | ![fine](screenshots/snake-gameover.png) |

Frecce, `WASD` o trascinamento (anche più svolte senza staccare il dito) per girare; parte alla
prima direzione. `P`/`Spazio` pausa, `R` ricomincia. Due modalità: **WALLS** (i bordi sono muri)
e **WRAP** (si rientra dal lato opposto). Ogni 5 cibi si sale di livello e si accelera.

**Si impara**: tempo a passi, il serpente come lista (crescere = non togliere la coda),
collisioni con una tabella di caselle occupate, coda delle svolte, wrap con `%`, demo con BFS
che controlla di poter ancora raggiungere la propria coda.

## Quatris

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/quatris-menu.png) | ![partita](screenshots/quatris-play.png) | ![fine](screenshots/quatris-gameover.png) |

Il nostro Tetris: pozzo 10 x 20, 7 pezzi, righe piene che spariscono, 4 in un colpo è un
**QUATRIS**. `←`/`→` sposta, `↑`/`X` ruota (`Z` al contrario), `↓` caduta veloce, `Spazio`
caduta secca, `C` HOLD, `P` pausa, `R` ricomincia. Col mouse o col dito: tocco = ruota,
trascina = sposta, lancio verso il basso = caduta secca, tocco sul riquadro HOLD = HOLD.
Ogni 10 righe si sale di livello; nel menu si sceglie il livello di partenza (1-10). Si vedono
i 3 pezzi successivi (NEXT) e il "fantasma" di dove cadrà il pezzo.

**Si impara**: rotazioni calcolate in un riquadro, wall kick SRS da una tabella, sacchetto da 7
(Fisher-Yates), gravità e lock delay dentro le regole (si provano nei test), DAS/ARR per i tasti
tenuti premuti, righe tolte in due tempi per animarle, una demo che dà un voto a ogni posizione.

## Checkers

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/checkers-menu.png) | ![partita](screenshots/checkers-play.png) | ![fine](screenshots/checkers-gameover.png) |

La dama inglese/americana 8x8: catture obbligatorie, prese multiple, promozione a dama (king).
Tu hai le **nere** (dischi pieni, in basso, muovi per primo), il computer le **bianche** (dischi
ad anello); la dama ha un punto arancione. Computer EASY, MEDIUM o HARD, 2 giocatori o demo.
Tocca una pedina e poi un puntino arancione (anche col dito), oppure frecce e `Invio`; `Tab`
passa alla prossima pedina che può muovere, `Backspace` annulla, `P` pausa.

**Si impara**: una scacchiera riusabile (`core/board.lua`, `core/boardview.lua`), prese multiple
con una ricerca in profondità, minimax con profondità limitata e voto della posizione,
alpha-beta (`core/minimax.lua`), un computer che pensa in una coroutine senza bloccare la finestra.

## Connect 4

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/connect4-menu.png) | ![partita](screenshots/connect4-play.png) | ![fine](screenshots/connect4-gameover.png) |

Il Forza 4: griglia di 7 colonne e 6 righe, il disco cade nella casella libera più bassa, vince chi
mette 4 dischi in fila (orizzontale, verticale o diagonale); griglia piena = patta. Tu hai i dischi
**neri pieni** e muovi per primo, il computer quelli **bianchi ad anello**. Computer EASY, MEDIUM o
HARD, 2 giocatori o demo. Mouse o dito sopra una colonna la scelgono, un clic/tocco fa cadere il
disco; da tastiera `←`/`→` e `Invio` (o `↓`), oppure `1`-`7` per far cadere subito. `P` pausa.

**Si impara**: gravità con una tabella delle altezze, le 69 "finestre" di 4 caselle per trovare le
file e dare il voto, la stessa `core/minimax.lua` di Checkers con le colonne centrali provate per
prime, una caduta con accelerazione e rimbalzo che suona una nota diversa per ogni riga.

## Simon

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/simon-menu.png) | ![partita](screenshots/simon-play.png) | ![fine](screenshots/simon-gameover.png) |

Quattro pad a croce, ognuno con la sua nota (sol, mi, do, sol basso) e il suo segno: arancione col
punto, nero con l'anello, grigio chiaro con la barra, grigio con la croce. Il gioco suona una
sequenza, tu la ripeti; a ogni round si allunga di un pad. Velocità SLOW, NORMAL o FAST (la
sequenza accelera anche da sola mentre cresce), e un tempo per ogni pad: l'arco attorno al
numero si consuma. **FREE** è un piccolo sequencer: suoni i pad, gli ultimi 16 passi vanno in loop
a 120 BPM. Tasti `1`-`4` o frecce, clic o tocco sui pad. `P` pausa.

**Si impara**: un gioco a fasi (mostra, ascolta, ripeti) guidato dal tempo, suoni sintetizzati
come strumenti, un passo di sequencer, colori sostituiti da posizione, tono e segno.

## Reversi

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/reversi-menu.png) | ![partita](screenshots/reversi-play.png) | ![fine](screenshots/reversi-gameover.png) |

L'Othello: scacchiera 8x8, si mette un disco in modo da chiudere in linea retta (anche in
diagonale) uno o più dischi avversari tra il nuovo e uno proprio, e quelli chiusi si girano.
Chi non ha mosse passa da solo (compare **PASS**); quando nessuno può muovere vince chi ha più
dischi. Tu hai i dischi **neri pieni** e muovi per primo, il computer quelli **bianchi ad
anello**. Le mosse legali sono **puntini grigi**; sopra un puntino si vede il disco in
trasparenza e un punto arancione sui dischi che girerebbe. Computer EASY, MEDIUM o HARD,
2 giocatori o demo. Clic sul puntino (col dito: un tocco per l'anteprima, un altro per
mettere), oppure frecce + `Invio`, `Tab` salta alla prossima mossa legale. `P` pausa.

**Si impara**: i "raggi" precalcolati delle 8 direzioni per trovare le mosse, una tabella di
valore delle caselle (angoli sì, caselle accanto agli angoli no) più la mobilità, la stessa
`core/minimax.lua` di Checkers e Connect 4 con la mossa "passo", e il finale perfetto: quando
restano poche caselle il computer conta i dischi fino all'ultima mossa.

## Breakout

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/breakout-menu.png) | ![partita](screenshots/breakout-play.png) | ![fine](screenshots/breakout-gameover.png) |

La racchetta in basso, la palla, un muro di mattoni da rompere. Tre palle, otto livelli disegnati a
pattern (ROWS, PYRAMID, CHECKER, GATES, DIAMOND, COLUMNS, WALL, SPEAKER), poi si ricomincia con la
palla più veloce. I mattoni sono in grigi: **bianco** 1 colpo, **grigio** 2, **nero** 3, **acciaio**
a righe che non si rompe; quelli **arancioni** lasciano cadere un bonus piccolo (W racchetta larga,
S palla lenta, M tre palle, L una palla in più). Più mattoni di fila senza toccare la racchetta =
**combo**: il moltiplicatore sale fino a x8 e le note salgono sulla pentatonica. Velocità SLOW,
NORMAL o FAST, demo lenta. `←`/`→` o il mouse muovono la racchetta, `Spazio` lancia; col dito si
trascina e si lancia alzando il dito. `P` pausa.

**Si impara**: movimento a passettini con rimbalzi separati in x e in y (la palla non attraversa i
mattoni), l'angolo deciso dal punto della racchetta colpito, livelli scritti come testo, una
fisica che restituisce "eventi" e la grafica che li trasforma in suoni ed effetti.

## Solitaire

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/solitaire-menu.png) | ![partita](screenshots/solitaire-play.png) | ![fine](screenshots/solitaire-gameover.png) |

Il solitario classico (Klondike): sette colonne, il mazzo da cui pescare e quattro fondazioni da
riempire dall'asso al re. Carte "dot-matrix" come il display: cuori e quadri **arancioni**, picche e
fiori **neri** (in colonna si alternano arancione e nero). **DRAW 1** o **DRAW 3**, undo illimitato,
suggerimento (`H`), auto-completamento quando tutto è scoperto, punti classici con bonus tempo, demo.
Mouse: trascina, oppure clic e clic; doppio clic o tasto destro manda in fondazione. Tastiera:
frecce, `Invio`, `Spazio` pesca, `Z` annulla. Anche col gamepad. Sul telefono gioca **solo in
orizzontale** (il telefono si gira di lato da solo): col dito si trascina o si tocca, doppio
tocco o tocco lungo mandano in fondazione.

**Si impara**: regole come dati puri con undo a "fotografie" della partita, posizioni calcolate da
una sola funzione (così ogni mossa, pesca o undo fa scivolare le carte da sola), un "bot" che è solo
il primo suggerimento, e una schermata che blocca il verso del telefono.

## Flap

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/flap-menu.png) | ![partita](screenshots/flap-play.png) | ![fine](screenshots/flap-gameover.png) |

Un tasto solo: un quadratino arancione batte le ali (`Spazio`, `↑`, `Invio`, clic o tocco ovunque
nel display) e deve passare in mezzo alle porte che scorrono. Il cielo ferma, la terra e le colonne
no. Tre velocità (**SLOW**, **NORMAL**, **FAST**: scorrimento e varco), ogni 10 porte si accelera un
poco. `P` pausa, demo. Anche in verticale sul telefono.

**Si impara**: gravità e impulso a passo fisso, porte generate a caso ma "giuste" (il varco non
salta mai troppo), una demo che gioca con una regola di una riga e sbaglia apposta.

## Codebreaker

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/codebreaker-menu.png) | ![partita](screenshots/codebreaker-play.png) | ![fine](screenshots/codebreaker-gameover.png) |

Il computer sceglie un codice segreto; hai 10 tentativi. Dopo ogni tentativo un segnalino
**arancione** = simbolo giusto al posto giusto, un **anello** = simbolo giusto al posto sbagliato.
I sei simboli si distinguono per tono (nero, grigi, arancioni, bianco) e numero, niente colori
arcobaleno. **EASY** 4 pioli senza ripetizioni, **NORMAL** 4 con ripetizioni, **HARD** 5 con
ripetizioni. Tasti `1`-`6`, `←`/`→` il posto, `↑`/`↓` cambiano il simbolo, `Backspace`, `Invio`.
Col dito o il mouse: il tastierino sotto la griglia (1-6, DEL, OK). Demo, anche in verticale.

**Si impara**: contare giusti e vicini con i simboli ripetuti, e una demo che prova sempre un
codice ancora possibile (in media 4-5 tentativi).

## Chess Puzzles

| Menu | Problema (con HINT) | Matto |
|------|---------------------|-------|
| ![menu](screenshots/chesspuzzles-menu.png) | ![partita](screenshots/chesspuzzles-play.png) | ![matto](screenshots/chesspuzzles-solved.png) |

| Tema scuro | Telefono in verticale |
|------------|-----------------------|
| ![scuro](screenshots/chesspuzzles-dark.png) | ![verticale](screenshots/chesspuzzles-tall.png) |

Problemi di scacchi: dalla posizione data, **dai matto in 1, 2 o 3 mosse** qualunque cosa risponda
l'avversario. 40 problemi in tre gruppi (16 matto in 1, 13 in 2, 11 in 3): trappole d'apertura
(Fool's mate, Légal, Kieninger, Stafford...), finali di partite famose (Opera 1858, Partita
Immortale 1851, Réti-Tartakower 1910, Teed 1896, Schulder-Boden 1853) e schemi classici
(corridoio, Anastasia, arabo, Boden, epaulette, Philidor) più qualche studio composto per OMARCADE.
Qualche problema lo risolve il Nero: la scacchiera si gira.

Nel menu tocca un gruppo (o `Tab`, `1`-`3`) e una piastrella (frecce + `Invio`): piena arancione =
risolto al primo colpo, bordo arancione = risolto con un aiuto, lineetta = soluzione vista. In
partita tocca un tuo pezzo e poi una casella (o frecce + `Invio`). La prima mossa deve essere la
"chiave" (è l'unica che funziona); l'ultima va bene se dà matto, anche se non è quella scritta; in
mezzo va bene ogni mossa che tiene il matto forzato. L'avversario risponde da solo. A destra:
**HINT** (`H`: prima il pezzo, poi la casella), **SOLUTION** (`S`: il computer finisce),
**RETRY** (`R`), **NEXT** (`N`). `P` pausa, demo (il computer risolve un problema dopo l'altro),
anche in verticale sul telefono.

Le regole degli scacchi sono in `core/chess.lua` (FEN, mosse legali, scacco, matto, stallo, arrocco,
en passant, promozione, notazione SAN e un risolutore "matto in n"), i pezzi a punti in
`core/chesspieces.lua`: li usa anche Chess, la partita a due.
`love tests/chess` confronta il generatore di mosse con i valori "perft" noti;
`love tests/chesspuzzles` controlla col risolutore che ogni problema sia vero (soluzione legale
che finisce in matto, nessun matto più corto, chiave unica).

**Si impara**: rappresentare la scacchiera, mosse pseudo-legali + "il re resta al sicuro?",
perft per scovare gli errori, e una ricerca completa con tagli (basta una difesa che regge
per scartare una mossa).

## Chess

Gli scacchi con tutte le regole: contro il computer (EASY, MEDIUM, HARD) o in due, a turno sullo stesso schermo.

| Menu | Partita | Scacco matto |
|------|---------|--------------|
| ![menu](screenshots/chess-menu.png) | ![partita](screenshots/chess-play.png) | ![matto](screenshots/chess-gameover.png) |

| PAPER, scacco | DARK, promozione | Telefono, vista FACING |
|---------------|------------------|------------------------|
| ![scacco](screenshots/chess-paper.png) | ![promozione](screenshots/chess-dark.png) | ![facing](screenshots/chess-tall.png) |

- Comandi: tocca o clicca il pezzo e poi un puntino, oppure trascinalo; frecce e `Invio`; `Z` annulla
  (quante mosse vuoi, anche dopo la fine), `V` cambia vista, `D` patta, `R` resa (due pressioni).
- **VIEW**: FIXED (il Bianco sempre in basso), TURN (la scacchiera si gira a ogni mossa: ci si passa il
  telefono), FACING (il Nero sta di fronte: i suoi pezzi e le sue scritte sono capovolti).
- La partita finisce con matto, resa o patta: stallo, materiale insufficiente, stessa posizione tre
  volte, 50 mosse senza prese né pedoni, accordo. Le patte per ripetizione e per le 50 mosse arrivano
  da sole; nei tornei invece vanno chieste.
- La partita in corso si salva a ogni mossa e si riprende da GO ON.
- La demo rigioca quattro partite celebri (l'Opera, l'Immortale, la Sempreverde, la partita del secolo).

**Cosa si impara**: una posizione non basta per arbitrare una partita, serve la *storia*
(`logic.lua` conta quante volte è uscita ogni posizione). Il salvataggio è solo l'elenco delle mosse,
rigiocate con le regole vere: un file rovinato non può creare una posizione impossibile.

## In arrivo

I prossimi giochi sono ancora da decidere.

Per aggiungerne uno vedi [Aggiungere un gioco](nuovo-gioco.md).

## Words

| Menu | Partita | Indovinata |
|------|---------|------------|
| ![menu](screenshots/words-menu.png) | ![partita](screenshots/words-play.png) | ![fine](screenshots/words-gameover.png) |

| Tema scuro | Telefono in verticale |
|------------|-----------------------|
| ![scuro](screenshots/words-dark.png) | ![verticale](screenshots/words-tall.png) |

Indovina la **parola inglese di cinque lettere**. Dopo ogni tentativo le caselle si girano:
**arancione** = lettera giusta al posto giusto, **arancio chiaro con il bordo** = lettera che c'è ma
altrove, **grigio** = lettera che non c'è. Le lettere doppie contano giuste (una E sola nel segreto
colora una E sola). La tastiera a schermo, a matrice di punti, prende gli stessi colori.
**EASY** 7 tentativi, **NORMAL** 6, **HARD** 6 e gli indizi vanno usati (una lettera arancione resta
al suo posto, una arancio chiaro deve esserci). Tasti `A`-`Z`, `Backspace`, `Invio`; `Tab` pausa
(`P` è una lettera); col dito o il mouse la tastiera sotto le caselle. Si salvano serie e
distribuzione dei tentativi per livello, e la parola lasciata a metà: `Esc` torna al menu e PLAY la
riprende (RESTART dalla pausa invece la conta persa). Demo, anche in verticale.

Le parole sono in `games/words/wordlist.lua`: 710 segreti comuni scelti a mano, più circa 4000
parole accettate come tentativo dalla lista SCOWL (licenza libera, scritta nel file).

**Si impara**: il conteggio in due passate per le lettere doppie, filtrare le parole ancora
possibili (la demo vince in media in 3-4 tentativi), salvare e riprendere una partita a metà.

## Invaders

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/invaders-menu.png) | ![partita](screenshots/invaders-play.png) | ![fine](screenshots/invaders-gameover.png) |

| Tema scuro | Telefono in verticale |
|------------|-----------------------|
| ![scuro](screenshots/invaders-dark.png) | ![verticale](screenshots/invaders-tall.png) |

Ferma le ondate di alieni prima che arrivino giù. 40 alieni in 5 file marciano a scatti, al bordo
scendono e si girano, e più ne abbatti più vanno veloci (la marcia suona quattro note che
accelerano). Un colpo alla volta, ma veloce; quattro **protezioni** che si sbriciolano (anche coi
loro colpi, e quando gli alieni ci passano sopra); la **nave misteriosa** in alto vale 50-300
punti; un cannone in più a 1500 punti. Ogni ondata parte un po' più in basso. Tre velocità
(SLOW, NORMAL, FAST). `←`/`→` (o `A`/`D`, o il mouse) muovono, `Spazio` spara (tenuto giù spara
appena può), `P` pausa. Sul telefono il cannone segue il dito (conta solo la x) e spara da solo
finché il dito è giù. Demo, anche in verticale.

**Si impara**: una formazione che si muove tutta insieme, velocità legata a quanti nemici restano,
colpi veloci controllati su tutto il tratto percorso (così non "saltano" i mattoncini da 2 px),
protezioni fatte di celle, e una demo che scansa i colpi.

## Haunt

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/haunt-menu.png) | ![partita](screenshots/haunt-play.png) | ![fine](screenshots/haunt-gameover.png) |

| PAPER | TABLE | Telefono in verticale |
|-------|-------|-----------------------|
| ![paper](screenshots/haunt-paper.png) | ![table](screenshots/haunt-table.png) | ![verticale](screenshots/haunt-tall.png) |

Una casa infestata: guidi un piccolo robot con la torcia e devi raccogliere tutte le **scintille**
del labirinto. Quattro fantasmi ti cercano, ognuno a modo suo: **HUNTER** ti segue, **SLY** ti
taglia la strada, **TWIN** arriva dal lato opposto a HUNTER, **GUARD** sta vicino alle batterie e
insegue solo chi passa di lì. Ogni tanto smettono e tornano ognuno al suo angolo: è il momento di
respirare. Una **batteria** rinforza la luce: per qualche secondo hanno paura e puoi prenderli
(100, 200, 400, 800 punti). Due volte per casa appare una **gemma** sotto la stanza al centro. Il
corridoio aperto ai lati porta dall'altra parte, e lì i fantasmi rallentano. Tre case, poi si
ricomincia con fantasmi più svelti e batterie più corte. Tre vite, una in più a 5000 punti, tre
velocità dei fantasmi. Frecce o `WASD` girano (anche in anticipo), `P` pausa; sul telefono swipe,
senza staccare il dito. Demo, anche in verticale.

**Si impara**: muoversi casella per casella (le svolte solo al centro, così non servono urti con i
muri), la "mappa delle distanze" (BFS) per trovare la strada più corta, una macchina a stati per
ogni fantasma, e come lo stesso codice dà quattro caratteri diversi cambiando solo il bersaglio
(`M.target` in `games/haunt/logic.lua`). Per disegnare un labirinto nuovo basta aggiungerlo in
`mazes.lua`: il test controlla che sia tutto collegato e senza vicoli ciechi.

## Drift

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/drift-menu.png) | ![partita](screenshots/drift-play.png) | ![fine](screenshots/drift-gameover.png) |

| DARK, l'onda | PAPER | TABLE | Telefono in verticale |
|--------------|-------|-------|-----------------------|
| ![dark](screenshots/drift-dark.png) | ![paper](screenshots/drift-paper.png) | ![table](screenshots/drift-table.png) | ![verticale](screenshots/drift-tall.png) |

Una navetta **senza freni** in un campo di rocce chiuso ad anello: chi esce da un lato rientra
dall'altro. Le rocce si spaccano in due (grande, media, piccola: 20, 50, 100 punti) e alcune hanno
dentro del minerale: rotta la piccola esce un **cristallo**, che va preso al volo prima che si
spenga. Ogni cristallo di fila vale di più (50, 100... fino a 400), e se ne perdi uno si riparte da
50. Quattro cristalli caricano la **PULSE**, un'onda che spinge via le rocce e rompe le piccole. Dalla
seconda ondata arriva il **RAIDER**, che ruba i cristalli e spara: colpito (300 punti) li restituisce.
Tre navette, una in più ogni 10000 punti, tre velocità delle rocce, demo, anche in verticale.

Comandi: `←/→` girano, `↑` motore, spazio fuoco, `↓` onda, `P` pausa. Col mouse la navetta guarda il
puntatore, tasto sinistro spara e destro spinge. **Sul telefono** bastano due pollici: il sinistro
trascina ovunque (vicino gira, lontano accende il motore, spara da sola), il destro tocca il pulsante
PULSE quando si accende (vale anche un secondo dito in qualunque punto). In orizzontale leva e
pulsante stanno ai lati, fuori dal campo; in verticale il campo sta in piedi (344x520, stessa area e
stessa difficoltà). Se giri il telefono a metà partita gira anche il campo, e il gioco va in pausa.

**Si impara**: l'inerzia (il motore cambia la velocità, la velocità cambia la posizione, girarsi non
cambia nessuna delle due), le distanze in un mondo che si richiude (`M.delta`), gli urti "sul tratto"
tra due cose che si muovono (`M.sweep`), la mira anticipata con un'equazione di secondo grado
(`M.lead`), rocce in rilievo con la luce ferma mentre girano (`art.lua`), stelle in parallasse (`space.lua`), e come una ricompensa a tempo spinge chi gioca a
muoversi invece di restare fermo a sparare.

## Delve

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/delve-menu.png) | ![partita](screenshots/delve-play.png) | ![fine](screenshots/delve-gameover.png) |

| PAPER | Si sale di livello (TABLE) | Telefono in verticale (DARK) |
|-------|----------------------------|------------------------------|
| ![paper](screenshots/delve-paper.png) | ![table](screenshots/delve-table.png) | ![verticale](screenshots/delve-tall.png) |

Un piccolo **roguelike** a turni: sei piani generati a caso, una vita sola, l'amuleto in fondo. Tu
fai una cosa, poi la fa ogni nemico. **Niente dadi**: il danno è attacco meno difesa, almeno 1, e a
destra si legge quanta vita ha e quanto fa male chi è in vista. Chi si avvicina per ultimo prende il
primo colpo, quindi spesso conviene aspettare; chi dorme prende il doppio, ma i colpi fanno rumore.
RAT e GOBLIN corrono, BAT svolazza, SLIME si divide, ARCHER mira e poi tira, OGRE carica il colpo,
GHOST passa i muri: la casella segnata sarà colpita al turno dopo, basta spostarsi. Nella borsa
(4 posti) POTION, FIRE, FREEZE, BLINK, KNIFE; SWORD e SHIELD valgono subito. A ogni livello si
sceglie un potere su tre. Frecce o `WASD`, `Spazio` aspetta, `E` esplora da solo finché non vede
qualcuno, `Invio` scende, `1`-`6` usa. Sul telefono c'è una **croce** a portata di pollice
(tenuta giù cammina, ma non attacca mai da sola; al centro WAIT, o DOWN sulle scale) e il pulsante
EXPLORE; restano anche swipe, tocco su una casella per andarci, due tocchi su un oggetto per usarlo. La partita si salva da sola; morire
la cancella. Demo, anche in verticale.

**Si impara**: mappe generate sempre collegate (`core/dungeon.lua`: stanze unite da un albero, grotte
con un automa cellulare, campo visivo, strade), un caso ripetibile da un seme (`core/rng.lua`),
salvare uno stato intero senza mai eseguire il file (`core/serial.lua`), e regole che raccontano
cosa è successo con una lista di eventi, così grafica, test e computer usano lo stesso codice. Il
bilanciamento sta tutto in `settings.lua`, e `love tests/delve --sim 200` fa giocare il computer e
dice quanto vince e dove muore.

## Gambit Run

Sopra un esploratore scappa nella giungla, sotto c'è una piccola scacchiera: la mossa giusta lo salva
da quello che lo insegue. Ha disegni tutti suoi e sta a tutto schermo, ma segue i quattro temi: grigi e
arancione in LIGHT e DARK, seppia e sole rosso in PAPER, verde e oro in TABLE.

| Menu (LIGHT) | Corsa (DARK) | Salto (PAPER) | Portone (TABLE) |
|------|-------|-------|---------|
| ![menu](screenshots/gambit-menu.png) | ![corsa](screenshots/gambit-tall.png) | ![salto](screenshots/gambit-jump.png) | ![portone](screenshots/gambit-mate.png) |

- **Giaguaro**: cattura il pezzo che nessuno difende. **Masso**: vai nell'unica casella sicura.
  **Portone**, ogni cinque ostacoli: scacco matto in una mossa.
- **Rush** ha una miccia che brucia (da 20 a 9 secondi, 50 al portone) e un errore la accorcia;
  **Calm** non ha tempo, ma ogni errore costa una vita.
- Comandi: tocca il pezzo e poi la casella, o trascinalo; frecce e Invio da tastiera.
- In verticale la corsa sta sopra e la scacchiera sotto; in una finestra larga stanno affiancate.
- Per aggiungere un tipo di problema: `logic.lua` (la posizione), `run.lua` e i testi in `states/play.lua`.
- I colori: `art/style.lua` (attori, pezzi, scacchiera, scritte) e `art/palette.lua` (le cinque ore del
  giorno), una tabella per tema. `Style.OWN = true` ridà i colori originali in ogni tema.

**Cosa si impara**: la *parallasse* (`art/scenery.lua`) e il trucco di disegnare in grigio e colorare
dopo con uno shader (`Kit.tint`): gli stessi alberi valgono per alba, pioggia e notte. Le gambe sono
*cinematica inversa* a due ossa (`art/actors.lua`): si decide dove va il piede, il ginocchio si calcola.
I problemi si generano a caso e si tengono solo quelli con una soluzione sola (`Logic.generate`).

## Leap

Il gioco della rana che attraversa la strada. Cinque corsie di traffico, un'isola, cinque file di
tronchi e tartarughe, cinque tane da riempire prima che scada il tempo.

| Menu | Partita | Fiume | Verticale |
|------|---------|-------|-----------|
| ![menu](screenshots/leap-menu.png) | ![partita](screenshots/leap-play.png) | ![fiume](screenshots/leap-paper.png) | ![verticale](screenshots/leap-tall.png) |

- Comandi: frecce o WASD (una pressione, un salto), clic verso dove saltare; sul telefono un tocco
  ovunque salta avanti e uno swipe di lato o indietro. Si può tamburellare con due pollici.
- Alcune tartarughe si immergono (prima si vedono i cerchi); sul coccodrillo si sale sulla schiena,
  mai sulle fauci. Davanti alla sponda, o a una tana piena, la rana rimbalza e non muore.
- Punti: 10 ogni riga nuova, 50 a tana più 10 per secondo rimasto, lucciola 200, piccolo da portare
  a casa 200, tutte e cinque 1000. Una vita ogni 10000.
- I percorsi sono tabelle in `settings.lua` (`S.STAGES`): dopo il quinto ricominciano, più veloci.

**Cosa si impara**: la posizione di auto e tronchi è una *formula del tempo* (`Logic.itemX`), non una
variabile da aggiornare. Così il computer può chiedere "cosa ci sarà lì tra due secondi?" e cercare la
strada nello spazio e nel tempo insieme (un A*, `Logic.findPlan`). Lo stesso A* nel test dimostra che
ogni percorso, a ogni velocità, si può attraversare senza perdere una rana.

## Burst

Le bolle da scoppiare: se ne spara una alla volta, tre uguali vicine scoppiano e quelle rimaste senza
appiglio cadono. Il round finisce a campo vuoto; troppi tiri a vuoto e la pressa scende di una fila.

| Menu | Partita | PAPER | Verticale, con la bomba |
|------|---------|-------|-------------------------|
| ![menu](screenshots/burst-menu.png) | ![partita](screenshots/burst-play.png) | ![paper](screenshots/burst-paper.png) | ![verticale](screenshots/burst-tall.png) |

- Comandi: `←`/`→` mirano (piano all'inizio, per la mira fine), spazio spara, `↓` scambia con la
  prossima; mouse: puntatore, clic, tasto destro. Sul telefono si trascina per mirare e si alza il dito
  per sparare; tornando giù al lanciatore si annulla, un tocco sul lanciatore scambia.
- Le sei bolle si distinguono dal **segno** (anello, triangolo, quadrato, croce, rombo, barre) oltre che
  dal tono, quindi si gioca anche senza distinguere i colori.
- EASY, NORMAL e PRO cambiano quante forme ci sono (4, 5, 6), i tiri a vuoto concessi (7, 5, 4) e
  quanto è lunga la linea di mira.
- Punti: 10 a bolla scoppiata; ogni bolla caduta vale 20 per quante ne cadono insieme. Quattro scoppi di
  fila danno una bomba. Meno tiri, più bonus a fine round.

**Cosa si impara**: la griglia esagonale (`Logic.neighbors`), il *flood fill* usato due volte (il gruppo
uguale, e chi è ancora appeso) e un tiro calcolato tutto alla partenza (`Logic.trace`): la linea di mira,
la bolla in volo e il computer usano la stessa funzione, quindi non possono mai essere in disaccordo.

## I tre giochi "a mosse": Crates, Lights, Slide

Tre rompicapi della categoria LOGIC che hanno in comune una cosa: si gioca a mosse, e **ogni mossa
si può annullare senza limiti**. La storia sta in `core/history.lua`: una pila di "fotografie"
dello stato con un cursore, `push` dopo ogni mossa, `undo` e `redo` per muoversi, `reset` che torna
all'inizio ma come mossa nuova (quindi anche il RESET si annulla). Una mossa nuova dopo qualche UNDO
butta via il "futuro", come in un editor. È il primo pezzo riusabile per un gioco col riavvolgimento
del tempo: la barra HISTORY a destra mostra quanti passi ci sono indietro e avanti.

In tutti e tre: pillole UNDO / REDO / RESET in alto (toccabili), tasti `U` (o `Z`, `Backspace`),
`Y`, `R`; `P` pausa; demo; tema chiaro e scuro; disegno verticale per il telefono. Il menu è lo
stesso per i tre (`core/levelmenu.lua`), e anche i record (`core/levelscores.lua`).

Il requisito più importante: **ogni livello si prova risolvibile in automatico** nei test, con un
risolutore vero.

### Crates

| Menu | Partita | Finito |
|------|---------|--------|
| ![menu](screenshots/crates-menu.png) | ![partita](screenshots/crates-play.png) | ![fine](screenshots/crates-gameover.png) |

| Tema scuro | Telefono in verticale |
|------------|-----------------------|
| ![scuro](screenshots/crates-dark.png) | ![verticale](screenshots/crates-tall.png) |

Spingi tutte le casse sui bersagli (i cerchi arancio). Si spinge e basta, non si tira, e due casse in
fila non si muovono: una cassa in un angolo è persa, ma UNDO rimedia. 14 livelli scritti a mano in
`games/crates/levels.lua` (formato XSB: `#` muro, `.` bersaglio, `$` cassa, `@` giocatore), dal
tutorial da 2 passi a uno da 59. Si sblocca un livello alla volta. Frecce/WASD (tenute giù
ripetono); col dito o il mouse un tocco su una casella ci cammina per la strada più corta, un tocco
su una cassa vicina la spinge, uno swipe fa un passo. Il record è il minimo di passi; il **par** è il
minimo possibile, e chi lo raggiunge vede PERFECT. La demo segue la soluzione più corta.

**Si impara**: stato piccolo (giocatore + casse) separato dal livello fisso, BFS per la strada del
tocco, BFS sugli stati come risolutore (con le caselle "morte" calcolate al contrario per tagliare le
spinte inutili). `love tests/crates` rifà la ricerca per ogni livello e controlla che il par scritto
sia davvero il minimo.

### Lights

| Menu | Partita | Finito |
|------|---------|--------|
| ![menu](screenshots/lights-menu.png) | ![partita](screenshots/lights-play.png) | ![fine](screenshots/lights-gameover.png) |

| Tema scuro | Telefono in verticale |
|------------|-----------------------|
| ![scuro](screenshots/lights-dark.png) | ![verticale](screenshots/lights-tall.png) |

Una griglia 5x5 di tasti: premerne uno cambia lui e i quattro vicini. Si vince spegnendo tutto. 50
livelli, uguali per tutti, costruiti al contrario (dalla griglia spenta si "premono" alcune caselle a
caso), quindi sempre risolvibili; più si sale più pressioni servono. `H` (o la pillola HINT) mostra
un tasto della soluzione più corta da dove sei. Frecce + `Invio`, oppure tocco.

**Si impara**: il gioco è un sistema di equazioni XOR (ogni tasto si preme 0 o 1 volte, l'ordine
non conta) e lo risolve l'eliminazione di Gauss modulo 2; nel 5x5 ci sono sempre 4 soluzioni e si
tiene la più corta (il par). Un generatore di numeri casuali scritto a mano tiene i livelli uguali su
ogni PC.

### Slide

| Menu | Partita | Risolto |
|------|---------|---------|
| ![menu](screenshots/slide-menu.png) | ![partita](screenshots/slide-play.png) | ![fine](screenshots/slide-gameover.png) |

| Tema scuro | Telefono in verticale |
|------------|-----------------------|
| ![scuro](screenshots/slide-dark.png) | ![verticale](screenshots/slide-tall.png) |

Le tessere scorrevoli: rimettile in ordine facendole scivolare nel buco. 3x3, **4x4** (il classico
gioco del quindici) o 5x5. Le frecce spingono nel buco la tessera vicina; col dito si tocca una
tessera della riga o colonna del buco (scivolano anche quelle in mezzo) o si fa uno swipe. Contano
mosse e tempo; il punto arancio dice che una tessera è al suo posto. La demo mescola con poche mosse
e poi trova la strada più corta.

**Si impara**: metà delle disposizioni sono impossibili, e una regola di parità (inversioni, più la
riga del buco nelle griglie pari) dice quali: il mescolamento ne sceglie una a caso e, se è
impossibile, scambia due tessere. Il risolutore è IDA* con la distanza Manhattan e i conflitti in
linea.

## I giochi di carte: FreeCell, Blackjack, Hearts, Holdem

Tutti e quattro usano le carte a punti di Solitaire (`core/cards.lua`) e lo stesso menu
(`core/cardmenu.lua`: titolo, ventagli di carte, PLAY / DEMO / RULES / BACK, pillole della
modalità, record). I record stanno in un file "chiave valore" (`core/levelscores.lua`, scritto
con `core/save.lua`). Solo Lua: niente rete, niente comandi esterni.

### FreeCell

| Menu | Partita | Risolto | Tema scuro |
|------|---------|---------|------------|
| ![menu](screenshots/freecell-menu.png) | ![partita](screenshots/freecell-play.png) | ![fine](screenshots/freecell-won.png) | ![scuro](screenshots/freecell-dark.png) |

Tutte le carte scoperte in 8 colonne, 4 celle libere in alto a sinistra e 4 fondazioni a destra.
Le smazzate sono numerate da 1 a 32000 e sono **le stesse del FreeCell storico** (stesso
generatore di numeri: la #1 comincia con JD 2D 9H JC...). Una fila ordinata si sposta tutta
insieme se c'è posto: (celle libere + 1) x 2 per ogni colonna vuota. Le carte "sicure" (che
nessuno può più usare) salgono da sole in fondazione; UNDO le rimette giù insieme alla mossa.
Comandi come Solitaire (trascina, doppio clic, tasto destro, tocco lungo) più `C` per la cella.
Sul telefono solo in orizzontale.

**Si impara**: un risolutore vero. La demo cerca in profondità (le mosse in ordine di "voto":
carte in fondazione, celle e colonne libere, quanto sono sepolte le prossime carte), senza mai
tornare in una posizione già vista; gira in una coroutine, un pezzetto per frame, così lo schermo
non si blocca. Risolve 11 delle prime 12 smazzate in un paio di secondi.

### Blackjack

| Puntata | Partita | Risultato | Verticale (scuro) |
|---------|---------|-----------|-------------------|
| ![puntata](screenshots/blackjack-bet.png) | ![partita](screenshots/blackjack-play.png) | ![fine](screenshots/blackjack-result.png) | ![verticale](screenshots/blackjack-tall.png) |

Sabot di 6 mazzi (si rimescola quando ne resta un quarto), il banco sta fermo su ogni 17,
blackjack paga 3:2, raddoppio su due carte, split fino a 4 mani (gli assi divisi prendono una carta
sola). Si parte con 1000 fiches e si continua la volta dopo; a zero, REFILL ne ridà 1000 (e conta
le ricariche). LEARN (o `T`, o la pillola TIP) incornicia la mossa della **strategia di base**.
Pulsanti grandi HIT / STAND / DOUBLE / SPLIT, anche in verticale.

**Si impara**: il "soft" (un asso che vale 11 finché non si sballa), una coda di passi a tempo per
dare le carte una alla volta, e la strategia di base scritta come tabella di regole.

### Hearts

| Passaggio | Partita | Fine mano | Verticale |
|-----------|---------|-----------|-----------|
| ![passaggio](screenshots/hearts-pass.png) | ![partita](screenshots/hearts-play.png) | ![mano](screenshots/hearts-round.png) | ![verticale](screenshots/hearts-tall.png) |

Tu (sotto) contro OVEST, NORD ed EST. Prima di ogni mano si passano 3 carte (a sinistra, a destra,
di fronte, poi niente); apre il 2 di fiori; si risponde al seme; niente punti alla prima presa;
i cuori si aprono solo dopo che qualcuno ne ha scaricato uno. Ogni cuori 1 punto, la donna di picche
13; chi li prende tutti "spara alla luna" e dà 26 agli altri. A 100 punti vince chi ne ha meno.
Le carte che non puoi giocare sono sbiadite, quelle ricevute hanno un punto arancio. CPU EASY (a
caso) o NORMAL: passa le carte pericolose, sta sotto quando può, scarica la donna appena può (nei
test vince 25 partite su 30 contro tre EASY).

**Si impara**: un gioco a prese a quattro, con le regole "che cosa posso giocare adesso" in una
funzione sola (`legal`), e un avversario a regole semplici che si prova facendo giocare 30 partite
intere nei test.

### Holdem

| Menu | Partita | Mani scoperte | Fine |
|------|---------|---------------|------|
| ![menu](screenshots/holdem-menu.png) | ![partita](screenshots/holdem-play.png) | ![mani](screenshots/holdem-showdown.png) | ![fine](screenshots/holdem-over.png) |

| Tema scuro | TABLE | Telefono in verticale |
|------------|-------|-----------------------|
| ![scuro](screenshots/holdem-dark.png) | ![table](screenshots/holdem-table.png) | ![verticale](screenshots/holdem-tall.png) |

Il poker **Texas Hold'em** senza limiti, come un piccolo torneo: tu contro IVY, OTTO, NINA e REX,
1500 fiches a testa, i bui salgono ogni 8 mani, chi resta senza fiches esce e vince l'ultimo. Due
carte a testa, poi 3 + 1 + 1 comuni, con un giro di puntate prima e dopo ogni passo. `F` passa, `C`
vede (o CHECK), `R` rilancia; `←/→` cambiano la cifra e `1`-`4` la portano a MIN, mezzo piatto,
piatto, ALL IN. Se passi, `Invio` (SKIP) salta alla fine della mano. ODDS (o `O`) mostra **WIN**,
quanto spesso vinci contro carte a caso, e **NEED**, quanto spesso devi vincere perché vedere
convenga. Il torneo si salva a ogni mossa: GO ON lo riprende con lo stesso mazzo, quindi uscire non
annulla una mano persa. Tre livelli, demo, anche in verticale con pulsanti grandi.

**Si impara**: dare a una mano un numero solo, così il confronto è un `>`; i piatti a parte quando
qualcuno è ALL IN con poche fiches; stimare una probabilità giocando centinaia di mani a caso
(metodo Monte Carlo) e confrontarla con il prezzo ("pot odds"). Il computer vede solo le sue carte
(un test cambia quelle degli altri e controlla che la mossa resti uguale). EASY vede quasi tutto,
NORMAL aspetta le carte buone, PRO tiene conto di chi ha rilanciato, della posizione e bluffa. Il
poker resta anche fortuna: in `love tests/holdem --sim 500` un NORMAL vince il 43% dei tornei contro
quattro EASY e il 15% contro quattro PRO (il 20% sarebbe la parità).

## Mill

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/mill-menu.png) | ![partita](screenshots/mill-play.png) | ![fine](screenshots/mill-gameover.png) |

| Tema scuro | Telefono in verticale |
|------------|-----------------------|
| ![scuro](screenshots/mill-dark.png) | ![verticale](screenshots/mill-tall.png) |

Il **Mulino** (Nine Men's Morris): 24 punti su tre quadrati. Prima si **posano** 9 pedine a testa,
poi si **muovono** lungo le linee verso un punto vicino libero; chi resta con 3 pedine **vola** su
qualunque punto. Tre in fila su una linea sono un **mulino**: si toglie una pedina avversaria (non
una che sta in un mulino, se ce ne sono altre). Perde chi resta con 2 pedine o senza mosse; 50
mezze mosse senza mulini (dopo la posa) sono patta. Computer EASY, MEDIUM o HARD, 2 giocatori o
demo. Clic/tocco su un punto per posare, su una tua pedina e poi sul punto acceso per muovere; con
un mulino le pedine che si possono prendere hanno un anello arancio. Frecce + `Invio`, `Tab` salta
al prossimo punto utile, `Backspace` annulla la pedina scelta. `P` pausa.

**Si impara**: un tavoliere che non è una griglia (punti, vicini e mulini in tre tabelle
costruite una volta), una mossa in due tempi (dove vado + chi tolgo) che per il minimax è una
mossa sola, e la stessa `core/minimax.lua` di Checkers e Reversi con un voto fatto di pedine,
"quasi mulini" e libertà.

## Memory

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/memory-menu.png) | ![partita](screenshots/memory-play.png) | ![fine](screenshots/memory-gameover.png) |

| Contro il computer (TABLE) | Telefono in verticale (DARK) |
|----------------------------|------------------------------|
| ![tavolo](screenshots/memory-table.png) | ![verticale](screenshots/memory-tall.png) |

Le coppie da ritrovare, con le carte di Solitaire: due carte fanno coppia se hanno lo stesso
**numero** e lo stesso **colore** (7 di cuori e 7 di quadri). 9, 12 o 18 coppie; con 18 qualche
numero c'è in rosso e in nero, e bisogna guardare anche il seme. Si gioca da soli (contano i
tentativi e il tempo), contro il computer o in due: chi fa coppia gioca ancora. Clic, tocco o
frecce + `Invio`; `P` pausa. Due carte diverse si ricoprono da sole dopo un secondo, o subito se
si gioca la carta dopo.

**Si impara**: un avversario che sbaglia in modo credibile. Il computer ha una sua "memoria": una
carta girata ci entra con una certa probabilità, e a ogni turno può dimenticarne una. Non guarda
mai le carte coperte, e i test lo controllano.

## Battleship

| Le navi | Battaglia | Fine |
|---------|-----------|------|
| ![navi](screenshots/battleship-place.png) | ![battaglia](screenshots/battleship-play.png) | ![fine](screenshots/battleship-gameover.png) |

| Tema PAPER | Telefono in verticale (DARK) |
|------------|------------------------------|
| ![carta](screenshots/battleship-paper.png) | ![verticale](screenshots/battleship-tall.png) |

La **battaglia navale** contro il computer: mare 10 x 10, navi da 5, 4, 3, 3 e 2, un colpo a testa,
cominci tu. Prima si mettono le navi: si trascinano, un clic (o un tocco) le gira, SHUFFLE le
mescola, START comincia. Poi si spara: clic, oppure sul telefono si preme, si scorre per mirare e si
lascia; uscire dal mare annulla. Da tastiera frecce + `Invio`, `R` gira, `S` mescola, `Spazio`
comincia. Puntino = acqua, tondo con la croce = colpita, quadrati = affondata.

**Si impara**: un computer che ragiona con le probabilità. EASY spara quasi a caso, MEDIUM a
scacchiera e poi finisce le navi trovate, HARD conta in quanti modi le navi rimaste possono stare su
ogni casella e sceglie quella con più possibilità. Per affondare tutto servono in media 64, 50 e 43
colpi. Vede solo l'esito dei suoi colpi, come te.

## Sudoku

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](screenshots/sudoku-menu.png) | ![partita](screenshots/sudoku-play.png) | ![fine](screenshots/sudoku-gameover.png) |

| Appunti e contrasti (PAPER) | Telefono in verticale (DARK) |
|-----------------------------|------------------------------|
| ![appunti](screenshots/sudoku-notes.png) | ![verticale](screenshots/sudoku-tall.png) |

Schemi creati al momento, **sempre con una soluzione sola** e senza mai dover tirare a indovinare.
EASY si risolve cercando l'unico posto di una cifra, NORMAL anche guardando le caselle con una sola
scelta, HARD chiede coppie e cifre allineate. Frecce e `1`-`9`, `0` cancella, `N` appunti (si
puliscono da soli), `U`/`Y` undo e redo, `H` aiuto: mostra un errore, se c'è, oppure scrive una
cifra e dice perché va lì. Sul telefono si tocca la casella e poi il tastierino, che dice anche
quante ne mancano per ogni cifra. Uscendo lo schema resta salvato: GO ON nel menu lo riprende. Il
tempo migliore vale solo senza aiuti.

**Si impara**: un generatore che si controlla da solo. Riempie una griglia, toglie le cifre a coppie
simmetriche e ogni volta un risolutore (la casella con meno candidati per prima, i candidati come
bit di un numero) verifica che la soluzione resti una; poi un secondo risolutore, che ragiona come
una persona, misura la difficoltà.

## Swarm

| Menu | Partita | La scheda di una torre |
|------|---------|------------------------|
| ![menu](screenshots/swarm-menu.png) | ![partita](screenshots/swarm-play.png) | ![torre](screenshots/swarm-tower.png) |

| Due ingressi (PAPER) | TABLE | Telefono in verticale (DARK) |
|----------------------|-------|------------------------------|
| ![carta](screenshots/swarm-paper.png) | ![tavolo](screenshots/swarm-table.png) | ![verticale](screenshots/swarm-tall.png) |

Un piccolo **tower defense**: gli insetti marciano lungo il sentiero verso il core, tu costruisci
torri nelle caselle libere e resisti 15 ondate, su tre mappe sempre più difficili. DART è veloce ma
la corazza degli scarabei lo ferma, BLAST prende i gruppi ma non chi vola, CHILL rallenta, LANCE
arriva lontano e ignora la corazza. Ogni torre ha tre livelli e si rivende al 70%. I soldi messi da
parte rendono il 10% a fine ondata (al massimo 30); chiamare un'ondata in anticipo ne paga 15.

`1`-`4` sceglie la torre, frecce + `Invio` o un clic la costruisce, `U` potenzia, `X` vende, `N`
chiama l'ondata, `F` cambia velocità, `P` pausa. Col dito si tocca o si trascina per mirare, poi BUILD
(o un altro tocco sulla casella) costruisce; velocità e ondata hanno un pulsante vicino al pollice.

**Si impara**: un gioco guidato dai dati. Torri, insetti, ondate e mappe sono tabelle in
`settings.lua`; un insetto è solo la distanza che ha percorso, e la logica racconta eventi che lo
schermo trasforma in suoni ed effetti. `bot.lua` gioca da solo partite intere:
`love tests/swarm --balance` prova una dozzina di strategie in pochi secondi e dice quali vincono,
così le torri si bilanciano con i numeri e non a occhio.
