#!/usr/bin/env bash
# =========================================================
# tools/install-linux.sh – installa OmArcade per l'utente (Omarchy / Arch)
#
#   tools/install-linux.sh                  install (or update) from this folder
#   tools/install-linux.sh --fullscreen     ... the command always starts fullscreen
#   tools/install-linux.sh --windowed       ... the command always starts in a window
#   tools/install-linux.sh --auto           ... like last time (F11), the default
#   tools/install-linux.sh --update         show how to update (runs nothing)
#   tools/install-linux.sh --remove         uninstall (scores and settings stay)
#   tools/install-linux.sh --remove --purge uninstall and delete scores too
#   --yes                                   don't ask before installing LÖVE
#
# È il modo "da repo". Dal catalogo di Omarchy basta
#   omarchy plugin add <url-della-repo> --enable
# (icona nella barra); questo script aggiunge, se vuoi, il comando
# "omarcade" e la voce nel menu delle app. --update non scarica niente:
# stampa i comandi da lanciare tu (omarchy plugin update, o git pull).
#
# Senza sudo, tutto nella home:
#   ~/.local/share/omarcade/game/      il gioco (copia della cartella game)
#   ~/.local/bin/omarcade              il comando "omarcade"
#   ~/.local/bin/arcade                alias del vecchio nome
#   ~/.local/share/applications/omarcade.desktop   la voce nel menu (Super + Spazio)
#   ~/.local/share/icons/hicolor/512x512/apps/omarcade.png
#   ~/.local/share/love/omarcade/      i salvataggi (li crea LÖVE giocando)
# Solo LÖVE si installa con pacman (lo script chiede prima di usare sudo).
#
# Dal vecchio nome "Arcade": la prima installazione toglie la vecchia
# voce di menu e l'icona, e lascia ~/.local/share/arcade come link alla
# cartella nuova (un "RESTART" dentro il gioco ricarica da lì). I record
# li porta il gioco stesso al primo avvio (game/core/migrate.lua).
# =========================================================
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/game"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
BIN="${OMARCADE_BIN_DIR:-${ARCADE_BIN_DIR:-$HOME/.local/bin}}"
APPDIR="$DATA/omarcade"
GAME="$APPDIR/game"
CMD="$BIN/omarcade"
ALIAS="$BIN/arcade"
DESKTOP="$DATA/applications/omarcade.desktop"
ICON="$DATA/icons/hicolor/512x512/apps/omarcade.png"
SAVES="$DATA/love/omarcade"          # deve corrispondere a t.identity in conf.lua
# Il vecchio nome
OLD_APPDIR="$DATA/arcade"
OLD_DESKTOP="$DATA/applications/arcade.desktop"
OLD_ICON="$DATA/icons/hicolor/512x512/apps/arcade.png"
OLD_SAVES="$DATA/love/arcade-fabio"

# Lanciato dalla cartella di un plugin di Omarchy?
PLUGIN_ID=""
case "$ROOT" in
  */omarchy/plugins/*) PLUGIN_ID="$(basename "$ROOT")" ;;
esac

say()  { printf '%s\n' "$*"; }
die()  { printf 'Error: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '3,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# ---------------------------------------------------------
# Opzioni
# ---------------------------------------------------------
action=install mode="" purge=0 yes=0
for a in "$@"; do
  case "$a" in
    --update)     action=update ;;
    --remove|--uninstall) action=remove ;;
    --purge)      purge=1 ;;
    --fullscreen) mode="--fullscreen" ;;
    --windowed)   mode="--windowed" ;;
    --auto)       mode="auto" ;;
    --yes|-y)     yes=1 ;;
    -h|--help)    usage; exit 0 ;;
    *)            usage >&2; die "unknown option: $a" ;;
  esac
done

# ---------------------------------------------------------
# I resti del vecchio nome (Arcade): via la voce di menu e l'icona;
# la vecchia cartella diventa un link alla nuova.
# ---------------------------------------------------------
migrate_old() {
  if [ -d "$OLD_APPDIR" ] && [ ! -L "$OLD_APPDIR" ]; then
    # il modo della finestra scelto con la vecchia installazione
    if [ -z "$mode" ] && [ ! -f "$APPDIR/mode" ] && [ -f "$OLD_APPDIR/mode" ]; then
      mode="$(cat "$OLD_APPDIR/mode")"
      [ -z "$mode" ] && mode="auto"
    fi
    rm -rf "$OLD_APPDIR"
    ln -sfn "$APPDIR" "$OLD_APPDIR"
    say "Old Arcade install found: moved to OmArcade."
  fi
  rm -f "$OLD_DESKTOP" "$OLD_ICON"
}

# ---------------------------------------------------------
# Disinstallazione
# ---------------------------------------------------------
remove() {
  rm -rf "$APPDIR"
  [ -L "$OLD_APPDIR" ] && rm -f "$OLD_APPDIR"
  [ -d "$OLD_APPDIR" ] && rm -rf "$OLD_APPDIR"
  rm -f "$CMD" "$ALIAS" "$DESKTOP" "$ICON" "$OLD_DESKTOP" "$OLD_ICON"
  say "OmArcade uninstalled."
  if [ "$purge" = 1 ]; then
    rm -rf "$SAVES" "$OLD_SAVES"
    say "Scores and settings deleted too ($SAVES)."
  elif [ -d "$SAVES" ] || [ -d "$OLD_SAVES" ]; then
    say "Scores and settings stay in $SAVES (to delete them: --remove --purge)."
  fi
  if [ -n "$PLUGIN_ID" ]; then
    say "The Omarchy plugin is still there; remove it with: omarchy plugin remove $PLUGIN_ID"
  fi
}

# ---------------------------------------------------------
# LÖVE: serve la 11.x. Su Arch/Omarchy è nel repository "extra".
# ---------------------------------------------------------
ensure_love() {
  if ! command -v love >/dev/null; then
    command -v pacman >/dev/null ||
      die "LÖVE not found. Install LÖVE 11.5 with your system's package manager."
    say "LÖVE is not installed. Command: sudo pacman -S --needed love"
    if [ "$yes" != 1 ]; then
      [ -t 0 ] || die "run again with --yes, or install LÖVE first."
      read -r -p "Install it now? [Y/n] " reply
      case "$reply" in [nN]*) die "LÖVE is required: sudo pacman -S love" ;; esac
    fi
    sudo pacman -S --needed --noconfirm love
  fi
  local ver
  ver="$(love --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -n1 || true)"
  case "$ver" in
    11.*) say "LÖVE $ver found." ;;
    *)    say "Warning: LÖVE '${ver:-?}' found, OmArcade is written for 11.5." ;;
  esac
}

# ---------------------------------------------------------
# Installazione (rifarla = aggiornare: i salvataggi non si toccano)
# ---------------------------------------------------------
install() {
  [ -f "$SRC/main.lua" ] || die "can't find $SRC/main.lua (run the script from the repository)."
  migrate_old
  # Modo della finestra: se non lo dici, resta quello dell'installazione precedente
  if [ -z "$mode" ] && [ -f "$APPDIR/mode" ]; then mode="$(cat "$APPDIR/mode")"; fi
  # Il modo salvato finisce nel comando generato: si accettano solo i valori previsti
  case "$mode" in
    ""|auto|--fullscreen|--windowed) ;;
    *) say "Warning: unknown saved window mode ignored."; mode="" ;;
  esac
  [ "$mode" = auto ] && mode=""
  ensure_love
  mkdir -p "$APPDIR" "$BIN" "$(dirname "$DESKTOP")" "$(dirname "$ICON")"

  # Il gioco: copia in game.new e poi scambio, così un errore a metà
  # non lascia un'installazione rotta.
  rm -rf "$GAME.new"
  cp -R "$SRC" "$GAME.new"
  rm -rf "$GAME"
  mv "$GAME.new" "$GAME"

  local version
  version="$(git -C "$ROOT" describe --always --dirty --tags 2>/dev/null || echo "unknown")"
  printf '%s %s\n' "$version" "$(date +%F)" > "$APPDIR/version"
  # Per "CHECK FOR UPDATES" dentro il gioco (game/core/update.lua):
  # quale commit è installato e dov'è la repo da cui aggiornare
  {
    printf 'sha=%s\n' "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || true)"
    printf 'repo=%s\n' "$ROOT"
    printf 'installer=linux\n'
  } > "$GAME/VERSION"
  printf '%s\n' "$mode" > "$APPDIR/mode"

  cp "$SRC/assets/icon/omarcade.png" "$ICON"

  # Il comando "omarcade". Le variabili SDL danno alla finestra la classe
  # "omarcade": serve a Hyprland (regole finestra) e al launcher (icona giusta).
  local script
  script="$(printf '%q' "$ROOT/tools/install-linux.sh")"
  cat > "$CMD" <<EOF
#!/usr/bin/env bash
# Created by tools/install-linux.sh: don't edit, it is rewritten on update.
#   omarcade                 play (also: omarcade --open snake, --fullscreen, --windowed)
#   omarcade --version       installed version
#   omarcade --update        show how to update (runs nothing)
#   omarcade --uninstall     uninstall
set -e
export SDL_VIDEO_X11_WMCLASS=omarcade SDL_VIDEO_WAYLAND_WMCLASS=omarcade SDL_APP_ID=omarcade
case "\${1:-}" in
  --version)   exec cat $(printf '%q' "$APPDIR/version") ;;
  --update)    exec bash $script --update ;;
  --uninstall) shift; exec bash $script --remove "\$@" ;;
esac
exec love $(printf '%q' "$GAME") ${mode} "\$@"
EOF
  chmod +x "$CMD"

  # "arcade", il vecchio nome, resta come alias
  cat > "$ALIAS" <<EOF
#!/usr/bin/env bash
# Old name of OmArcade, kept as an alias (created by tools/install-linux.sh).
exec $(printf '%q' "$CMD") "\$@"
EOF
  chmod +x "$ALIAS"

  # La voce nel menu delle app (walker su Omarchy, ma anche rofi, wofi, fuzzel...)
  cat > "$DESKTOP" <<EOF
[Desktop Entry]
Type=Application
Version=1.5
Name=OmArcade
GenericName=Mini games
Comment=Pong, Tic Tac Toe, Minesweeper, 2048, Snake, Quatris
Exec="$CMD"
Icon=omarcade
Terminal=false
Categories=Game;ArcadeGame;
Keywords=arcade;games;pong;tictactoe;minesweeper;2048;snake;quatris;checkers;love;
StartupWMClass=omarcade
Actions=fullscreen;windowed;

[Desktop Action fullscreen]
Name=Fullscreen
Exec="$CMD" --fullscreen

[Desktop Action windowed]
Name=Windowed
Exec="$CMD" --windowed
EOF
  # La cache delle icone si aggiorna solo se esiste già (crearla da zero
  # nasconderebbe le icone che altre app aggiungono dopo).
  if [ -f "$DATA/icons/hicolor/icon-theme.cache" ] && command -v gtk-update-icon-cache >/dev/null; then
    gtk-update-icon-cache -q -t -f "$DATA/icons/hicolor" || true
  fi

  say "OmArcade installed (version $(cut -d' ' -f1 "$APPDIR/version"))."
  say "  Menu:     Super + Space, search \"OmArcade\""
  say "  Command:  omarcade   (the old name, arcade, still works)"
  case ":$PATH:" in
    *":$BIN:"*) ;;
    *) say "  Note: $BIN is not in your PATH; use $CMD or add it to PATH." ;;
  esac
  say "  Update:   omarcade --update     Uninstall: omarcade --uninstall"
}

case "$action" in
  install) install ;;
  update)
    # Lo script NON scarica e NON esegue niente: dice solo i comandi.
    # Così ogni aggiornamento passa da te (o dal flusso di Omarchy, che
    # rivalida il plugin) e nessun codice appena scaricato parte da solo.
    say "OmArcade never updates itself. To update:"
    if [ -n "$PLUGIN_ID" ]; then
      say "  1. omarchy plugin update $PLUGIN_ID"
      say "  2. only if you use the omarcade command / menu entry:"
      say "     bash $(printf '%q' "$ROOT/tools/install-linux.sh")"
    else
      say "  1. git -C $(printf '%q' "$ROOT") pull --ff-only"
      say "     (look at what changed, e.g. git -C $(printf '%q' "$ROOT") log -p ORIG_HEAD..)"
      say "  2. bash $(printf '%q' "$ROOT/tools/install-linux.sh")"
    fi ;;
  remove)  remove ;;
esac
