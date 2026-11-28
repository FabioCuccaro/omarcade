# Installazione

[← Wiki](README.md)

Il codice usa solo percorsi relativi e `love.filesystem`, quindi è uguale su ogni sistema.
Serve **LÖVE 11.5**. I record e le impostazioni finiscono nella cartella dei salvataggi di
LÖVE, sotto il nome `arcade-fabio` (vedi `t.identity` in `Arcade/conf.lua`).

## Dalla repo (qualunque sistema)

```sh
love Arcade                         # launcher
love Arcade --open 2048             # apre subito un gioco: pong, tris, mines, 2048, snake, quatris
love Arcade --fullscreen            # questa volta a schermo intero (anche --windowed)
```

La prima volta parte in finestra, grande circa l'80% dello schermo. `F11` (o `Alt`+`Invio`)
passa a schermo intero e lo ricorda. La finestra si ridimensiona liberamente: la grafica
riempie qualunque forma.

## Omarchy (Arch + Hyprland)

È la piattaforma principale. Un comando installa tutto nella home, senza sudo
(tranne LÖVE stesso, se manca: lo script chiede prima di usare `pacman`).

```sh
gh auth login                          # la repo è privata: una volta sola
gh repo clone FabioCuccaro/LUA ~/LUA   # (se manca gh: sudo pacman -S github-cli)
~/LUA/tools/install-linux.sh
```

Poi trovi **Arcade** con la sua icona nel menu delle app (`Super` + `Spazio`), oppure scrivi
`arcade` nel terminale.

| Comando | Cosa fa |
|---------|---------|
| `arcade` | Gioca (anche `arcade --open tris`) |
| `arcade --fullscreen` / `arcade --windowed` | Questa volta a schermo intero / in finestra |
| `arcade --update` | `git pull` nella repo e reinstalla (i record restano) |
| `arcade --version` | Versione installata |
| `arcade --uninstall` | Disinstalla; i record restano |
| `arcade --uninstall --purge` | Disinstalla e cancella anche i record |

Opzioni dello script di installazione:

| Opzione | Effetto |
|---------|---------|
| `--fullscreen` / `--windowed` | Il comando `arcade` parte sempre in quel modo |
| `--auto` | Come l'ultima volta (`F11`), è il default |
| `--update` | `git pull`, poi reinstalla |
| `--remove` (`--purge`) | Disinstalla (e cancella i salvataggi) |
| `--yes` | Non chiede conferma prima di installare LÖVE |

Dove finisce ogni cosa:

| Cosa | Dove |
|------|------|
| Il gioco | `~/.local/share/arcade/game/` |
| Il comando `arcade` | `~/.local/bin/arcade` |
| Voce del menu e icona | `~/.local/share/applications/arcade.desktop`, `~/.local/share/icons/hicolor/512x512/apps/arcade.png` |
| Record e impostazioni | `~/.local/share/love/arcade-fabio/` |

**Hyprland.** Di default Arcade viene affiancato alle altre finestre (tiling), e va bene così.
Per una regola di Hyprland (es. finestra flottante) la classe della finestra è `arcade`;
copia la sintassi da un file in `~/.local/share/omarchy/default/hypr/apps/`, perché cambia
tra le versioni. Lo script funziona anche su altre distribuzioni, basta installare LÖVE 11.5.

## Windows

Un gioco LÖVE si distribuisce come file **`.love`**, cioè uno ZIP della cartella `Arcade`.

1. Scarica `love-11.5-win64.zip` da [love2d.org](https://love2d.org/) e scompattalo.
2. Da Git Bash, WSL o Linux:

   ```sh
   tools/build.sh love                            # crea build/arcade.love
   tools/build.sh win /percorso/love-11.5-win64   # crea build/arcade-win64.zip
   ```

3. Dentro `arcade-win64.zip` c'è `arcade.exe` (LÖVE "fuso" con il gioco) più le DLL:
   copia la cartella dove vuoi e avvia con doppio clic, senza installare LÖVE.

Su Windows i record stanno in `%APPDATA%\LOVE\arcade-fabio\`.
Più avanti: un installer vero per Windows.

## Android (idea futura)

Per ora è solo un'idea: un **APK per uso personale** con
[love-android](https://github.com/love2d/love-android), eventualmente il Play Store in
futuro. Cosa servirà:

- **controlli touch**: 2048 e Snake si giocano già trascinando (il mouse fa da dito); per gli altri
  giochi servono tocchi sulle caselle o pulsanti a schermo;
- **finestre alte**: la grafica gestisce già le finestre strette e alte (launcher 2x3,
  griglia in alto e colonne sotto), quindi il telefono in verticale è un buon punto di partenza;
- impacchettare `arcade.love` dentro il progetto love-android e firmare l'APK.

## Altri pacchetti in futuro

Un pacchetto per Linux (PKGBUILD o AppImage, per chi non ha la repo) e una pagina su
itch.io. L'icona si rigenera con `python3 tools/make-icon.py Arcade/assets/icon/arcade.png`.
