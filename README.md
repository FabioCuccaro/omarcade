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
