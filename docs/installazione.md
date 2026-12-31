# Installazione

[← Wiki](README.md)

Il codice usa solo percorsi relativi e `love.filesystem`, quindi è uguale su ogni sistema.
Serve **LÖVE 11.5**. I record e le impostazioni finiscono nella cartella dei salvataggi di
LÖVE, sotto il nome `omarcade` (vedi `t.identity` in `game/conf.lua`).

## Dalla repo (qualunque sistema)

```sh
love game                         # launcher
love game --open 2048             # apre subito un gioco: pong, tris, mines, 2048, snake, quatris, checkers, connect4, simon, reversi, breakout, solitaire, flap, codebreaker, chesspuzzles, words, invaders, haunt, drift, swarm, delve, leap, burst, gambit, crates, lights, slide, freecell, blackjack, hearts, holdem, mill, memory, battleship, sudoku, chess
love game --fullscreen            # questa volta a schermo intero (anche --windowed)
```

La prima volta parte in finestra, grande circa l'80% dello schermo. `F11` (o `Alt`+`Invio`)
passa a schermo intero e lo ricorda. La finestra si ridimensiona liberamente: la grafica
riempie qualunque forma.

## Omarchy (Arch + Hyprland)

È la piattaforma principale. **LÖVE 11.5 va installato a mano** (il plugin non lo
installa): è il pacchetto `love` nel repository extra di Arch.

```sh
sudo pacman -S love      # una volta sola
love --version           # deve dire LOVE 11.5
```

Senza LÖVE l'icona nella barra mostra una notifica ("OmArcade needs LÖVE 11.5").
Due modi di installare OmArcade, che si possono anche usare insieme:

### Dal catalogo dei plugin (icona nella barra)

OmArcade è nel [catalogo dei plugin di Omarchy](https://plugins.omarchy.org/plugin.html?id=io.github.fabiocuccaro.omarcade)
dal 4/12/2026 (id `io.github.fabiocuccaro.omarcade`; altri plugin del catalogo hanno lo
stesso nome). La pagina dice **Manual setup** e non dà un comando da copiare, perché prima
va installato LÖVE (sopra). Poi:

```sh
omarchy plugin add https://github.com/FabioCuccaro/omarcade.git --enable
```

Il comando prende il `main` attuale; la verifica del catalogo vale per il commit che mostra la
pagina (dettagli in [Catalogo di Omarchy](marketplace.md)).

Omarchy clona la repo in `~/.config/omarchy/plugins/io.github.fabiocuccaro.omarcade/` e
mette l'icona di OmArcade nella barra: un clic apre il gioco (o lo porta in primo piano se è
già aperto). La repo stessa è il plugin: `manifest.json` e `BarWidget.qml` alla radice,
il gioco in `game/`, il lanciatore in `bin/omarcade`.

```sh
omarchy plugin update io.github.fabiocuccaro.omarcade   # aggiorna (UPDATES nel gioco dice solo se serve)
omarchy plugin remove io.github.fabiocuccaro.omarcade   # disinstalla (i record restano)
```

`omarchy plugin add` non esegue mai codice del plugin, quindi il comando `omarcade` e la
voce nel menu delle app non ci sono: se li vuoi, lancia una volta lo script qui sotto dalla
cartella del plugin (`~/.config/omarchy/plugins/io.github.fabiocuccaro.omarcade/tools/install-linux.sh`).
Dopo ogni `omarchy plugin update` rilancia lo script, se vuoi che anche il comando
`omarcade` usi la versione nuova (`omarcade --update` ti ricorda questi due passi).

### Dalla repo (comando e voce nel menu)

Un comando installa tutto nella home, senza sudo (tranne LÖVE stesso, se manca: lo script
chiede prima di usare `pacman`).

```sh
git clone https://github.com/FabioCuccaro/omarcade.git ~/omarcade
~/omarcade/tools/install-linux.sh
```

Poi trovi **OmArcade** con la sua icona nel menu delle app (`Super` + `Spazio`), oppure scrivi
`omarcade` nel terminale. Il vecchio comando `arcade` resta come alias.

| Comando | Cosa fa |
|---------|---------|
| `omarcade` | Gioca (anche `omarcade --open tris`) |
| `omarcade --fullscreen` / `omarcade --windowed` | Questa volta a schermo intero / in finestra |
| `omarcade --update` | Stampa i comandi per aggiornare (non scarica e non esegue niente) |
| `omarcade --version` | Versione installata |
| `omarcade --uninstall` | Disinstalla; i record restano |
| `omarcade --uninstall --purge` | Disinstalla e cancella anche i record |

### Aggiornare (e perché il gioco non si aggiorna da solo)

La schermata **UPDATES** (tasto `U` nel launcher) fa solo un **controllo**: `git fetch origin
main` e il confronto dei commit. `git fetch` scarica i commit dentro `.git` ma non cambia i
file del gioco e non esegue niente. Se c'è una versione nuova, la schermata dice il comando
da lanciare tu in un terminale. **COPY** (o tasto `C`, o clic sul comando) lo copia negli
appunti; il gioco non lo esegue mai:

| Come l'hai installato | Comando |
|-----------------------|---------|
| Plugin di Omarchy | `omarchy plugin update io.github.fabiocuccaro.omarcade` (rivalida il plugin) |
| Script dalla repo | `git pull --ff-only` nella repo, poi `tools/install-linux.sh` |
| `love game` dalla repo | `git pull` |
| Android | un APK nuovo (vedi [android.md](android.md)) |

Fino al 30/11/2026 il pulsante UPDATE installava da solo (`git pull`, oppure lo script appena
scaricato, oppure `omarchy plugin update --yes`). La review di sicurezza del catalogo
(1/12/2026) l'ha segnalato: il gioco eseguiva codice preso da `main` senza un controllo. Ora
ogni aggiornamento passa da un comando lanciato da te.

### Dal vecchio nome (Arcade)

Chi aveva installato "Arcade" non deve fare niente di speciale: `git pull` nella repo e poi
`tools/install-linux.sh`. Lo script nuovo

- installa `omarcade` e lascia `arcade` come alias;
- toglie la vecchia voce di menu (`arcade.desktop`) e la vecchia icona;
- riprende il modo della finestra scelto prima;
- lascia `~/.local/share/arcade` come link a `~/.local/share/omarcade`, così il RESTART dopo
  l'aggiornamento (che ricarica dal vecchio percorso) funziona.

I record li sposta il gioco al primo avvio (`game/core/migrate.lua`): se la cartella nuova
`omarcade` è vuota, copia tutto da `arcade-fabio`, che resta come backup (`--purge` le
cancella entrambe). Funziona anche su Windows.

Opzioni dello script di installazione:

| Opzione | Effetto |
|---------|---------|
| `--fullscreen` / `--windowed` | Il comando `omarcade` parte sempre in quel modo |
| `--auto` | Come l'ultima volta (`F11`), è il default |
| `--update` | Stampa i comandi per aggiornare (non scarica e non esegue niente) |
| `--remove` (`--purge`) | Disinstalla (e cancella i salvataggi) |
| `--yes` | Non chiede conferma prima di installare LÖVE |

Dove finisce ogni cosa:

| Cosa | Dove |
|------|------|
| Il gioco | `~/.local/share/omarcade/game/` |
| Il comando `omarcade` (e l'alias `arcade`) | `~/.local/bin/omarcade`, `~/.local/bin/arcade` |
| Voce del menu e icona | `~/.local/share/applications/omarcade.desktop`, `~/.local/share/icons/hicolor/512x512/apps/omarcade.png` |
| Record e impostazioni | `~/.local/share/love/omarcade/` (prima: `arcade-fabio/`) |

**Hyprland.** Di default OmArcade viene affiancato alle altre finestre (tiling), e va bene così.
Per una regola di Hyprland (es. finestra flottante) la classe della finestra è `omarcade`;
copia la sintassi da un file in `~/.local/share/omarchy/default/hypr/apps/`, perché cambia
tra le versioni. Lo script funziona anche su altre distribuzioni, basta installare LÖVE 11.5.

## Windows

Un gioco LÖVE si distribuisce come file **`.love`**, cioè uno ZIP della cartella `game`.

1. Scarica `love-11.5-win64.zip` da [love2d.org](https://love2d.org/) e scompattalo.
2. Da Git Bash, WSL o Linux:

   ```sh
   tools/build.sh love                            # crea build/omarcade.love
   tools/build.sh win /percorso/love-11.5-win64   # crea build/omarcade-win64.zip
   ```

3. Dentro `omarcade-win64.zip` c'è `omarcade.exe` (LÖVE "fuso" con il gioco) più le DLL:
   copia la cartella dove vuoi e avvia con doppio clic, senza installare LÖVE.
   L'exe ha l'icona di OmArcade (anche nella barra di Windows): lo script usa
   [rcedit](https://github.com/electron/rcedit)    e lo scarica da solo se manca (la copia
      scaricata si usa solo se il suo sha256 è quello atteso); da Linux serve `wine`. Senza rcedit l'exe funziona lo stesso, con il cuore di LÖVE.
   Lanciato con `love game` dal terminale, la barra mostra sempre l'icona di `love.exe`.

Su Windows i record stanno in `%APPDATA%\LOVE\omarcade\`.
Più avanti: un installer vero per Windows.

## Android

APK per uso personale, costruito su GitHub (Actions → Android APK → Artifacts) o sul PC con
`tools/build-android.sh`. Come scaricarlo, installarlo, firmarlo e giocare col dito:
[Android](android.md).

## Altri pacchetti in futuro

Un pacchetto per Linux (PKGBUILD o AppImage, per chi non ha la repo) e una pagina su
itch.io. L'icona si rigenera con `python3 tools/make-icon.py` (PC, Windows e Android insieme).
