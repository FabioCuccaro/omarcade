# LUA – Esercizi con LÖVE

Progetto di apprendimento di Lua con il framework [LÖVE (Love2D)](https://love2d.org/).
Il codice è organizzato in **stati** (schermate) gestiti da un piccolo State Manager.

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

# Pong

Primo gioco completo del percorso, con l'aspetto di un piccolo strumento elettronico:
corpo grigio chiaro, display bianco a griglia di punti, un solo colore di accento (arancione),
scritte monospace, numeri a matrice di punti, manopole e suoni da mini synth.
Avvio dalla cartella del repository:

```sh
love Pong
```

| Menu | Partita | Fine |
|------|---------|------|
| ![menu](Pong/screenshots/menu.png) | ![partita](Pong/screenshots/play.png) | ![fine](Pong/screenshots/gameover.png) |

## Comandi

| Tasto | Azione |
|-------|--------|
| `↑` `↓` + `Invio` (menu) | Scegli la modalità (oppure `1`-`4` direttamente) |
| `W` `S` | Racchetta sinistra (contro il computer vanno bene anche le frecce) |
| `↑` `↓` | Racchetta destra (in modalità due giocatori) |
| `P` | Pausa |
| `Esc` | Torna al menu (dal menu: esci) |
| `Invio` (game over) | Rigioca |
| `-` / `+` | Volume (la manopola arancione) |
| `F11` o `Alt`+`Invio` | Schermo intero |

La finestra parte grande circa l'80% dello schermo e si può ridimensionare: tutto scala in
proporzione (16:9), con il testo che resta nitido.

Vince chi arriva per primo a 5 punti.

## Struttura

```
Pong/
├── conf.lua           -- finestra 960x540, console, hook errori per i test
├── main.lua           -- passo fisso a 60 Hz, registra gli stati, opzioni di test
├── settings.lua       -- tutti i numeri del gioco (velocità, dimensioni, punti)
├── registry.lua       -- elenco condiviso degli stati (evita require circolari)
├── state_manager.lua  -- come in Hello World, ma switch() passa anche dei parametri
├── fonts.lua          -- font monospace (JetBrains Mono) creati una volta sola
├── dotfont.lua        -- testo a matrice di punti 5x7, disegnato a mano nel codice
├── ui.lua             -- palette, display, manopole, oscilloscopio, legenda tasti
├── sfx.lua            -- mini synth: pluck, campana FM, arpeggi, click di rumore
├── assets/fonts/      -- font + licenza
└── states/
    ├── menu.lua       -- scelta della modalità
    ├── play.lua       -- la partita: racchette, palla, collisioni, punteggio, AI
    └── gameover.lua   -- vincitore e rivincita
```

## Cosa si impara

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
- **Stile visivo con poche regole**: palette in `ui.lua` (`Ui.C`), griglia di 16 px, un accento.

## Esperimenti da provare

Cambia i valori in `settings.lua` e rilancia: `CPU_SPEED` per la difficoltà, `BALL_SPEEDUP` per
partite più frenetiche, `MAX_BOUNCE_ANGLE` per tiri più angolati, `WIN_SCORE` per partite più lunghe.
Per lo stile: cambia `Ui.C.accent` in `ui.lua` (es. un blu) e tutto il gioco cambia colore;
in `sfx.lua` prova altre note o un'altra forma d'onda per la racchetta.

## Test automatico

```sh
love Pong --demo                          # computer contro computer
love Pong --frames 600 --demo --shot a.png  # gira 600 frame, salva uno screenshot ed esce
love Pong --frames 90 --screen gameover --shot b.png  # screenshot della schermata finale
love Pong --frames 90 --size 1920x1080 --shot c.png   # prova la scala con un'altra finestra
```

Lo screenshot finisce nella cartella dei salvataggi di LÖVE (`pong-fabio`).
