# Struttura

[← Wiki](README.md)

## La repo

```
omarcade/                 -- la radice della repo è anche il plugin di Omarchy
├── manifest.json         -- il plugin: id, nome, versione, icona nella barra
├── BarWidget.qml         -- l'icona nella barra di Omarchy (avvia bin/omarcade)
├── bin/omarcade          -- lanciatore: love game/, o porta in primo piano la finestra
├── preview.png           -- immagine per il catalogo dei plugin (1920x1080)
├── README.md             -- presentazione (inglese)
├── LICENSE               -- MIT
├── docs/                 -- questa wiki (+ docs/screenshots/)
├── game/                 -- il gioco LÖVE (si avvia con: love game)
│   ├── conf.lua          -- finestra 960x540 ridimensionabile, cartella salvataggi, icona
│   ├── main.lua          -- passo fisso, scala, mouse, elenco dei giochi, opzioni di test
│   ├── core/             -- il "kit" condiviso da tutti i giochi
│   ├── launcher/         -- la griglia dei giochi, a pagine da 15 quadrati
│   ├── games/<id>/       -- un gioco per cartella
│   └── assets/           -- font JetBrains Mono, Inter e Symbols (+ licenze), icona
├── android/res/          -- icona e colori dell'app Android (copiati in love-android)
├── .github/workflows/    -- android.yml: l'APK per Android su GitHub Actions
├── tests/<id>/           -- test delle regole, senza grafica (love tests/tris)
├── tests/plugin/check.sh -- la repo è un plugin valido? (bash tests/plugin/check.sh)
└── tools/
    ├── install-linux.sh  -- comando omarcade e voce nel menu (Omarchy / Linux)
    ├── build.sh          -- crea omarcade.love e il pacchetto Windows
    ├── build-android.sh  -- crea l'APK per Android (vedi docs/android.md)
    └── make-icon.py      -- rigenera l'icona (PC, Windows, Android)
```

## Il kit `core/`

| File | Cosa fa |
|------|---------|
| `layout.lua` | Misure della tela (960x540) e del display, uguali per tutti; passo fisso `STEP = 1/60` |
| `wintitle.lua` | Titolo della finestra del gioco aperto (`OMARCADE · NOME`); il launcher rimette `OMARCADE`. L'icona è sempre il logo di OmArcade |
| `screen.lua` | Scala la tela nella finestra (nella zona sicura del telefono), converte mouse e dita (`mouse`, `down`, `touches`), `Screen.field()` dà il display allargato, ricorda lo schermo intero |
| `platform.lua` | Su cosa gira: `Platform.mobile` (telefono), `Platform.touch` (si gioca col dito), `Platform.buzz()` (vibrazione) |
| `state_manager.lua` | Lo stato corrente: `switch(stato, parametri)` chiama `leave` / `enter` e delega `update`, `draw`, tasti, mouse e rotella (`wheelmoved`) |
| `registry.lua` | `Registry.launcher` e `Registry.games`, riempiti da `main.lua` (evita i `require` circolari) |
| `ui.lua` | Palette `Ui.C`, barra in alto (`Ui.header`, pillole toccabili con `Ui.chipAt`), display (`Ui.panel`), manopole e legenda tasti o gesti (`Ui.footer`), oscilloscopio |
| `phonemenu.lua` | Il menu dei giochi sul telefono: pulsanti grandi, un tocco solo (`PhoneMenu.attach`). Sul PC non fa nulla |
| `fonts.lua` | JetBrains Mono (Inter nei temi classici), ricreato nitido a ogni scala |
| `dotfont.lua` | Testo e numeri a matrice di punti 5x7 |
| `board.lua` | Scacchiera a caselle, senza grafica: colonna/riga, passi (diagonali, ortogonali, 8 direzioni), copia, nomi `a1`..`h8` |
| `boardview.lua` | Disegno e tocco di una scacchiera: casella sotto il mouse, caselle a scacchi, coordinate, cursore, puntini, ultima mossa |
| `chess.lua` | Le regole degli scacchi senza grafica: FEN, mosse legali, scacco/matto/stallo, arrocco, en passant, promozione, notazione, risolutore "matto in n" |
| `arcade.lua` | Telaio dei giochi d'azione: menu, record, pausa, fine partita, demo, tasti da toccare (SKYGUARD... PINBALL) |
| `cardtable.lua` | Telaio dei giochi di carte nuovi: scheda, menu, pausa, carte che scivolano, tocco/trascinamento/frecce, tabellone |
| `puzzle.lua` | Telaio dei rompicapo a livelli: menu, UNDO/REDO, aiuto, demo, pausa, record |
| `tablegame.lua` | Telaio dei giochi a turni contro il computer: menu, turni, UNDO, pausa, salvataggio, record, demo |
| `chessai.lua` | Il computer di CHESS |
| `chesspieces.lua` | I pezzi degli scacchi disegnati a punti 9x9 |
| `minimax.lua` | Negamax con alpha-beta per i giochi a turni a due; può pensare "a fette" in una coroutine |
| `history.lua` | La storia delle mosse: pila di stati con `push`, `undo`, `redo`, `reset` (che si annulla), `seek`; senza `love.*` (CRATES, LIGHTS, SLIDE) |
| `dungeon.lua` | Mappe a caselle generate a caso (stanze o grotte, sempre collegate), campo visivo, distanze e strade; senza `love.*` (DELVE) |
| `rng.lua` | Caso ripetibile da un seme, con lo stato in un numero solo, che si salva (DELVE) |
| `serial.lua` | Tabella -> testo e ritorno per salvare una partita intera, senza `load()` (DELVE) |
| `levelmenu.lua` | Il menu dei giochi a livelli: PLAY / DEMO / BACK e il selettore ◀ livello ▶ con i livelli da sbloccare |
| `levelscores.lua` | Record "chiave valore" su file, più basso è meglio (minimo di passi per livello, tempo...) |
| `cards.lua` | Le carte a punti (faccia, dorso, posto vuoto), con i colori del tema (Solitaire, FreeCell, Blackjack, Hearts, Holdem, Memory) |
| `cardmenu.lua` | Il menu comune dei giochi di carte (e, con `art`, di Battleship e Sudoku): `CardMenu.new({ title, items, modes, stats, choose... })` |
| `arrange.lua` | Per i giochi a griglia: colonne ai lati e griglia ingrandita, oppure griglia sopra e colonne sotto |
| `sfx.lua` | Mini synth: `pluck`, `bell` (FM), `arp`, `click`; suoni comuni `move`, `select`, `win`, `lose` |

## Come gira

1. `conf.lua` apre la finestra; `main.lua` carica il kit, mette i giochi in
   `Registry.games` e chiama `load()` di ognuno.
2. Si apre il launcher (oppure il gioco di `--open`).
3. Ogni frame `main.lua` accumula `dt` e aggiorna lo stato corrente **a passi fissi di 1/60 s**:
   la fisica è uguale su ogni PC.
4. Si disegna sempre su una **tela virtuale di 960x540**; `Screen` calcola la scala e la
   sposta nella finestra. Se la finestra non è 16:9, lo spazio in più lo riempiono
   barra, display e manopole, così lo strumento arriva ai bordi.
5. Il gioco ragiona in **coordinate locali** del display (0,0 = angolo del rettangolo bianco).

## Dentro un gioco

Tutti i giochi seguono lo stesso schema, così chi ne conosce uno conosce gli altri:

```
games/<id>/
├── init.lua       -- la "scheda" per il launcher (id, title, info, load, start, icon)
├── registry.lua   -- tabella vuota che conterrà gli stati del gioco
├── settings.lua   -- numeri da sperimentare (velocità, livelli, tempi)
├── logic.lua      -- le regole, SENZA love.*: si provano da sole
├── tiles.lua ...  -- disegno di pezzi specifici (caselle, segni)
├── scores.lua     -- record su file (love.filesystem)
└── states/        -- menu.lua, play.lua, gameover.lua
```

`Esc` dal menu del gioco torna al launcher con
`StateManager.switch(require("core.registry").launcher)`.

## Salvataggi

`love.filesystem` scrive solo nella cartella dei salvataggi del gioco (`omarcade`):

| File | Contenuto |
|------|-----------|
| `arcade-window.txt` | Schermo intero sì/no |
| `mines-records.txt` | Tempo migliore per campo (chiavi `facile`, `medio`, `esperto`) |
| `2048-record.txt` | `best` (punteggio) e `tile` (tessera più grande) |
| `snake-record.txt` | Per `walls` e `wrap`: punti migliori e lunghezza massima |
| `quatris-record.txt` | `best` (punteggio), `lines` (più righe), `level` (livello più alto) |
| `checkers-record.txt` | Per `easy`, `medium`, `hard`: vinte, perse, patte, vittoria più veloce (mosse) |
| `connect4-record.txt` | Per `easy`, `medium`, `hard`: vinte, perse, patte, vittoria più veloce (dischi) |
| `simon-record.txt` | Per `slow`, `normal`, `fast`: sequenza più lunga e partite giocate |
| `reversi-record.txt` | Per `easy`, `medium`, `hard`: vinte, perse, patte, vittoria più larga (dischi di scarto) |
| `mill-record.txt` | Per `easy`, `medium`, `hard`: vinte, perse, patte, vittoria più larga (pedine di scarto) |
| `breakout-record.txt` | Per `slow`, `normal`, `fast`: punti migliori, livello più alto, partite giocate |
| `drift-record.txt` | Per `slow`, `normal`, `fast`: punti migliori, ondata più alta, partite giocate |
| `leap-record.txt` | Una riga per velocità: punti migliori, percorso più lontano, partite |
| `gambit-record.txt` | Per `rush` e `calm`: punti migliori, più ostacoli superati, partite |
| `burst-record.txt` | Una riga per livello: punti migliori, round più alto, partite |
| `solitaire-record.txt` | Per `draw1`, `draw3`: giocate, vinte, serie attuale e migliore, punti, tempo (s) e mosse migliori |
| `freecell-record.txt` | `played`, `won`, `streak`, `bestStreak`, `time` (s), `moves` |
| `blackjack-record.txt` | `bank` (fiches di adesso), `peak`, `hands`, `wins`, `blackjacks`, `refills` |
| `hearts-record.txt` | `games`, `wins`, `best` (punteggio più basso in una vittoria), `moons` |
| `holdem-record.txt` | Per `easy`, `normal`, `pro`: `-games`, `-wins`, `-second` (secondi posti), `-hands`, `-pot` (piatto più grande vinto) |
| `holdem-run.txt` | Il torneo in corso, mazzo compreso (`core/serial.lua`); sparisce quando finisce |
| `memory-record.txt` | Per `easy`, `normal`, `hard`: `-tries` e `-time` (da soli), `-games` e `-wins` (contro il computer) |
| `chess-record.txt` | Partite vinte dal Bianco, dal Nero, patte, e la vista scelta |
| `chess-run.txt` | La partita in corso: le mosse una dopo l'altra (`e2e4 e7e5 ...`) |
| `battleship-record.txt` | Per `easy`, `medium`, `hard`: `-games`, `-wins`, `-shots` (meno colpi in una vittoria) |
| `sudoku-record.txt` | Per `easy`, `normal`, `hard`: `-solved`, `-time` (s, solo senza aiuti) |
| `sudoku-save.txt` | Lo schema lasciato a metà: livello, tempo e aiuti, indizi, cifre, appunti |
| `<id>-record.txt` | I giochi sui telai `arcade`, `cardtable`, `puzzle` e `tablegame`: record di ogni gioco |
| `<id>-run.txt` | Giochi da tavolo (`tablegame`): la partita in corso |
| `swarm-record.txt` | Per `garden`, `crossing`, `gates`: `-games`, `-wins`, `-wave` (la più lontana), `-stars` (0-3) |

Gli id delle cartelle e le chiavi dei record restano in italiano apposta: cambiarli
farebbe perdere i record già salvati.
