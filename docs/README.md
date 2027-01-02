# Wiki di OmArcade

Benvenuto nella documentazione del progetto. Qui trovi cos'è OmArcade, come si installa,
come è fatto dentro e come aggiungere un gioco nuovo. Il [Manuale](manuale.md)
resta la guida completa dei comandi e di cosa si impara con ogni gioco; il
[README](../README.md) alla radice è la presentazione (in inglese) per il catalogo di Omarchy.

![Il launcher di OmArcade](screenshots/launcher.png)

## Cos'è

**OmArcade** è una piccola piattaforma di mini giochi scritta in **Lua** con
**[LÖVE](https://love2d.org/) 11.5**. Ha l'aspetto di un piccolo synth hardware: corpo grigio chiaro, display bianco a griglia di punti (o tutto
quasi nero col tema scuro), un solo colore di accento (arancione), scritte monospace, numeri a matrice di punti, manopole e suoni
sintetizzati nel codice. Si apre su una griglia di "cartucce": scegli il gioco con le frecce
(o il mouse) e premi Invio.

Lo scopo del progetto è doppio:

1. **imparare** a fare giochi, partendo da quelli semplici e salendo di difficoltà;
2. arrivare a **pubblicare** un gioco vero (build per Windows e Linux, pagina su itch.io).

Ogni gioco serve a imparare qualcosa di nuovo (fisica a passo fisso, minimax, flood fill,
animazioni guidate dai dati...), e tutto quello che è comune finisce nel "kit" condiviso
`core/`, così il gioco successivo costa meno.

## Le pagine

| Pagina | Di cosa parla |
|--------|---------------|
| [Giochi](giochi.md) | I giochi disponibili e i comandi principali |
| [Installazione](installazione.md) | Avvio dalla repo, Omarchy (Linux), Windows |
| [Android](android.md) | L'APK per il telefono: scaricarlo, installarlo, firmarlo, compilarlo, giocare col dito |
| [Struttura](struttura.md) | Come è organizzata la repo e come gira il motore |
| [Stile](stile.md) | Le regole visive e sonore: palette TE, testi, suoni |
| [Aggiungere un gioco](nuovo-gioco.md) | Passo per passo, dalla cartella al launcher, con i test |
| [Manuale](manuale.md) | Tutti i comandi e cosa si impara con ogni gioco |
| [Catalogo di Omarchy](marketplace.md) | OmArcade su plugins.omarchy.org: requisiti, review di sicurezza, approvazione (4/12/2026) |

## Avvio veloce

```sh
love game                 # dalla cartella del repository
love game --open tris     # apre subito un gioco: pong, tris, mines, 2048, snake, quatris, checkers, connect4, simon, reversi, breakout, solitaire, flap, codebreaker, chesspuzzles, words, invaders, haunt, drift, swarm, delve, leap, burst, gambit, crates, lights, slide, freecell, blackjack, hearts, holdem, mill, memory, battleship, sudoku, chess
```

| Tasto | Azione |
|-------|--------|
| Frecce / `WASD` + `Invio` | Scegli e conferma (anche col mouse) |
| `1`-`9` | Scelta diretta (nel launcher: i primi quadrati della pagina) |
| `PgUp` / `PgDn`, rotella | Pagine del launcher (15 giochi per pagina, senza limite) |
| `Tab` / `Shift+Tab` | Categoria dopo / prima (launcher) |
| `Esc` | Indietro: partita → menu del gioco → categoria → categorie → esci |
| `-` / `+` | Volume (la manopola arancione) |
| `F11` o `Alt`+`Invio` | Schermo intero (ricordato al prossimo avvio) |

## A che punto siamo

- **Fatti** (66 giochi, versione 0.19.0): Pong, Tic Tac Toe, Minesweeper, 2048, Snake, Quatris, Checkers, Connect 4, Simon, Reversi, Breakout, Solitaire, Flap, Codebreaker, Chess Puzzles, Words, Invaders, Haunt, Drift, Swarm, Delve, Leap, Burst, Gambit Run, Crates, Lights, Slide, FreeCell, Blackjack, Hearts, Holdem, Mill, Memory, Battleship, Sudoku, Chess, Skyguard, Touchdown, Skyhop, Crawler, Fuse, Burrow, Trails, Pinball, Spider, Pyramid, TriPeaks, Video Poker, Crazy Eights, Gin Rummy, Spades, Nonogram, Triplet, Links, Pipes, Hangman, Kakuro, Hanoi, Pegs, Backgammon, Gomoku, Dots, Mancala, Yacht, Domino, Go (Solitaire e FreeCell sul telefono solo in orizzontale). Interfaccia in inglese, finestra
  che si riempie a qualunque forma, schermo intero ricordato, record salvati, launcher a
  categorie (ARCADE, LOGIC, CARDS, BOARD) e pagine senza limite di giochi, quattro temi: LIGHT, DARK e i classici PAPER e TABLE (GRAPHICS > THEME).
- **Installazione**: plugin di Omarchy, nel
  [catalogo ufficiale](https://plugins.omarchy.org/plugin.html?id=io.github.fabiocuccaro.omarcade)
  dal 4/12/2026 (`omarchy plugin add ...`, icona nella barra), oppure
  un comando dalla repo (`tools/install-linux.sh`, poi `omarcade`);
  pacchetto `.exe` per Windows con `tools/build.sh win`; APK per Android da GitHub Actions o
  con `tools/build-android.sh` ([Android](android.md)).
- **Prossimi giochi**: da decidere.
- **Più avanti**: un platformer o uno sparatutto dall'alto (tilemap, AI, camera, pixel art),
  poi un gioco nostro con design doc, build giocabile e pagina su itch.io.
