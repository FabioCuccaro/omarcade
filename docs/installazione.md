# Installazione

[← Wiki](README.md)

Il codice usa solo percorsi relativi e `love.filesystem`, quindi è uguale su ogni sistema.
Serve **LÖVE 11.5**. I record e le impostazioni finiscono nella cartella dei salvataggi di
LÖVE, sotto il nome `omarcade` (vedi `t.identity` in `game/conf.lua`).

## Dalla repo (qualunque sistema)

```sh
love game                         # launcher
love game --open 2048             # apre subito un gioco: pong, tris, mines, 2048, snake, quatris, checkers, connect4
love game --fullscreen            # questa volta a schermo intero (anche --windowed)
```

La prima volta parte in finestra, grande circa l'80% dello schermo. `F11` (o `Alt`+`Invio`)
passa a schermo intero e lo ricorda. La finestra si ridimensiona liberamente: la grafica
riempie qualunque forma.

## Omarchy (Arch + Hyprland)

È la piattaforma principale. Serve LÖVE 11.5 (il pacchetto `love`, nel repository extra
di Arch). Due modi, che si possono anche usare insieme:

### Dal catalogo dei plugin (icona nella barra)

```sh
omarchy plugin add https://github.com/FabioCuccaro/omarcade.git --enable
```

Omarchy clona la repo in `~/.config/omarchy/plugins/io.github.fabiocuccaro.omarcade/` e
mette l'icona di OmArcade nella barra: un clic apre il gioco (o lo porta in primo piano se è
già aperto). La repo stessa è il plugin: `manifest.json` e `BarWidget.qml` alla radice,
il gioco in `game/`, il lanciatore in `bin/omarcade`.

```sh
omarchy plugin update io.github.fabiocuccaro.omarcade   # aggiorna (o UPDATES dentro il gioco)
omarchy plugin remove io.github.fabiocuccaro.omarcade   # disinstalla (i record restano)
```

`omarchy plugin add` non esegue mai codice del plugin, quindi il comando `omarcade` e la
voce nel menu delle app non ci sono: se li vuoi, lancia una volta lo script qui sotto dalla
cartella del plugin (`~/.config/omarchy/plugins/io.github.fabiocuccaro.omarcade/tools/install-linux.sh`).
Da lì `omarcade --update` usa `omarchy plugin update`.

### Dalla repo (comando e voce nel menu)

Un comando installa tutto nella home, senza sudo (tranne LÖVE stesso, se manca: lo script
chiede prima di usare `pacman`).

```sh
git clone https://github.com/FabioCuccaro/omarcade.git ~/omarcade
~/omarcade/tools/install-linux.sh
```

(Finché la repo è privata: `gh auth login` e `gh repo clone FabioCuccaro/LUA ~/LUA`.)

Poi trovi **OmArcade** con la sua icona nel menu delle app (`Super` + `Spazio`), oppure scrivi
`omarcade` nel terminale. Il vecchio comando `arcade` resta come alias.

| Comando | Cosa fa |
|---------|---------|
| `omarcade` | Gioca (anche `omarcade --open tris`) |
| `omarcade --fullscreen` / `omarcade --windowed` | Questa volta a schermo intero / in finestra |
| `omarcade --update` | `git pull` nella repo e reinstalla (i record restano) |
| `omarcade --version` | Versione installata |
| `omarcade --uninstall` | Disinstalla; i record restano |
| `omarcade --uninstall --purge` | Disinstalla e cancella anche i record |

### Dal vecchio nome (Arcade)

Chi aveva installato "Arcade" non deve fare niente di speciale: `arcade --update` (o UPDATE
dentro il gioco) scarica la versione nuova e lo script nuovo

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
| `--update` | `git pull`, poi reinstalla |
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

Su Windows i record stanno in `%APPDATA%\LOVE\omarcade\`.
Più avanti: un installer vero per Windows.

## Android (idea futura)

Per ora è solo un'idea: un **APK per uso personale** con
[love-android](https://github.com/love2d/love-android), eventualmente il Play Store in
futuro. Cosa servirà:

- **controlli touch**: 2048 e Snake si giocano già trascinando (il mouse fa da dito); per gli altri
  giochi servono tocchi sulle caselle o pulsanti a schermo;
- **finestre alte**: la grafica gestisce già le finestre strette e alte (launcher 2x3,
  griglia in alto e colonne sotto), quindi il telefono in verticale è un buon punto di partenza;
- impacchettare `omarcade.love` dentro il progetto love-android e firmare l'APK.

## Altri pacchetti in futuro

Un pacchetto per Linux (PKGBUILD o AppImage, per chi non ha la repo) e una pagina su
itch.io. L'icona si rigenera con `python3 tools/make-icon.py game/assets/icon/omarcade.png`.
