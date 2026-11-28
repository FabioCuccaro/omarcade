# Giochi

[← Wiki](README.md)

Ci sono 6 slot nel launcher: 5 sono occupati, l'ultimo aspetta il prossimo gioco.
Gli id (usati da `--open` e come nomi delle cartelle in `Arcade/games/`) sono rimasti
quelli originali, così i record già salvati non si perdono.

| Gioco | id | Cartella | Record salvato |
|-------|----|----------|----------------|
| Pong | `pong` | `games/pong/` | – |
| Tic Tac Toe | `tris` | `games/tris/` | – |
| Minesweeper | `mines` | `games/mines/` | tempo migliore per campo |
| 2048 | `2048` | `games/2048/` | punteggio e tessera più grande |
| Snake | `snake` | `games/snake/` | punti e lunghezza massima, per WALLS e per WRAP |

I comandi completi e "cosa si impara" con ogni gioco sono nel [README](../README.md).

## Pong

![Pong](../Arcade/screenshots/pong-play.png)

Vince chi arriva per primo a 5 punti. Modalità: contro il computer, 2 giocatori, demo.
`W` `S` muovono la racchetta sinistra (contro il computer vanno bene anche le frecce),
`↑` `↓` la destra in due giocatori, `P` mette in pausa.

**Si impara**: passo fisso a 60 Hz, collisioni AABB, angolo di rimbalzo, un'AI semplice e
battibile, suoni sintetizzati (pluck e campana FM), risoluzione virtuale 960x540.

## Tic Tac Toe

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](../Arcade/screenshots/tris-menu.png) | ![partita](../Arcade/screenshots/tris-play.png) | ![fine](../Arcade/screenshots/tris-gameover.png) |

Tre in fila, al meglio di 5 round; chi inizia si alterna. Tu sei **X** (nera), il computer
è **O** (arancione). Difficoltà EASY, MEDIUM, PRO (imbattibile). Frecce o `1`-`9` per la
casella, `Invio` per segnare.

**Si impara**: gioco a turni, regole separate dalla grafica (`logic.lua` si prova da sola),
minimax, difficoltà con una probabilità, animazioni con `progress` da 0 a 1.

## Minesweeper

| Menu | Partita | Boom | Vinta |
|------|---------|------|-------|
| ![menu](../Arcade/screenshots/mines-menu.png) | ![partita](../Arcade/screenshots/mines-play.png) | ![boom](../Arcade/screenshots/mines-gameover.png) | ![vinta](../Arcade/screenshots/mines-won.png) |

Tre campi: **EASY** 9x9 con 10 mine, **MEDIUM** 16x16 con 40, **EXPERT** 30x16 con 99.
Il primo clic è sempre sicuro. Clic sinistro scopre, clic destro (o `F`) mette la
bandierina, clic su un numero fa l'"accordo", `R` ricomincia.

**Si impara**: griglia in una lista, flood fill con una coda, logica e animazione separate
(apertura "a onda"), salvataggio con `love.filesystem`, un piccolo risolutore per la demo.

## 2048

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](../Arcade/screenshots/2048-menu.png) | ![partita](../Arcade/screenshots/2048-play.png) | ![fine](../Arcade/screenshots/2048-gameover.png) |

Frecce, `WASD` o trascinamento col mouse per far scivolare le tessere; `U`/`Z`/`Backspace`
annulla l'ultima mossa, `R` ricomincia. Le tessere usano solo grigi, arancioni e nero,
alternati; il 2048 è nero con il numero arancione.

**Si impara**: una funzione per 4 direzioni, una fusione per mossa, annulla con una copia,
animazione dai dati, swipe senza eventi nuovi, note su scala pentatonica, demo expectimax.

## Snake

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](../Arcade/screenshots/snake-menu.png) | ![partita](../Arcade/screenshots/snake-play.png) | ![fine](../Arcade/screenshots/snake-gameover.png) |

Frecce, `WASD` o trascinamento (anche più svolte senza staccare il dito) per girare; parte alla
prima direzione. `P`/`Spazio` pausa, `R` ricomincia. Due modalità: **WALLS** (i bordi sono muri)
e **WRAP** (si rientra dal lato opposto). Ogni 5 cibi si sale di livello e si accelera.

**Si impara**: tempo a passi, il serpente come lista (crescere = non togliere la coda),
collisioni con una tabella di caselle occupate, coda delle svolte, wrap con `%`, demo con BFS
che controlla di poter ancora raggiungere la propria coda.

## In arrivo

- Candidati: **Simon/Memory**, **Breakout**, **Forza 4**.

Per aggiungerne uno vedi [Aggiungere un gioco](nuovo-gioco.md).
