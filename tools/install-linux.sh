#!/usr/bin/env bash
# =========================================================
# tools/install-linux.sh – installa ARCADE per l'utente (Omarchy / Arch)
#
#   tools/install-linux.sh                  installa (o aggiorna) dalla repo
#   tools/install-linux.sh --fullscreen     ... e il comando parte a schermo intero
#   tools/install-linux.sh --windowed       ... e il comando parte in finestra
#   tools/install-linux.sh --auto           ... come l'ultima volta (F11), è il default
#   tools/install-linux.sh --update         git pull, poi reinstalla
#   tools/install-linux.sh --remove         disinstalla (record e impostazioni restano)
#   tools/install-linux.sh --remove --purge disinstalla e cancella anche i salvataggi
#   --yes                                   non chiedere prima di installare LÖVE
#
# Senza sudo, tutto nella home:
#   ~/.local/share/arcade/game/        il gioco (copia della cartella Arcade)
#   ~/.local/bin/arcade                il comando "arcade"
#   ~/.local/share/applications/arcade.desktop   la voce nel menu (Super + Spazio)
#   ~/.local/share/icons/hicolor/512x512/apps/arcade.png
#   ~/.local/share/love/arcade-fabio/  i salvataggi (li crea LÖVE giocando)
# Solo LÖVE si installa con pacman (lo script chiede prima di usare sudo).
# =========================================================
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/Arcade"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
BIN="${ARCADE_BIN_DIR:-$HOME/.local/bin}"
APPDIR="$DATA/arcade"
GAME="$APPDIR/game"
CMD="$BIN/arcade"
DESKTOP="$DATA/applications/arcade.desktop"
ICON="$DATA/icons/hicolor/512x512/apps/arcade.png"
SAVES="$DATA/love/arcade-fabio"   # deve corrispondere a t.identity in conf.lua

say()  { printf '%s\n' "$*"; }
die()  { printf 'Errore: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '3,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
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
    *)            usage >&2; die "opzione sconosciuta: $a" ;;
  esac
done

# ---------------------------------------------------------
# Disinstallazione
# ---------------------------------------------------------
remove() {
  rm -rf "$APPDIR"
  rm -f "$CMD" "$DESKTOP" "$ICON"
  say "Arcade disinstallato."
  if [ "$purge" = 1 ]; then
    rm -rf "$SAVES"
    say "Cancellati anche record e impostazioni ($SAVES)."
  elif [ -d "$SAVES" ]; then
    say "Record e impostazioni restano in $SAVES (per cancellarli: --remove --purge)."
  fi
}

# ---------------------------------------------------------
# LÖVE: serve la 11.x. Su Arch/Omarchy è nel repository "extra".
# ---------------------------------------------------------
ensure_love() {
  if ! command -v love >/dev/null; then
    command -v pacman >/dev/null ||
      die "LÖVE non trovato. Installa LÖVE 11.5 con il gestore pacchetti del tuo sistema."
    say "LÖVE non è installato. Comando: sudo pacman -S --needed love"
    if [ "$yes" != 1 ]; then
      [ -t 0 ] || die "lancia di nuovo con --yes, oppure installa prima LÖVE."
      read -r -p "Lo installo adesso? [S/n] " reply
      case "$reply" in [nN]*) die "serve LÖVE: sudo pacman -S love" ;; esac
    fi
    sudo pacman -S --needed --noconfirm love
  fi
  local ver
  ver="$(love --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -n1 || true)"
  case "$ver" in
    11.*) say "LÖVE $ver trovato." ;;
    *)    say "Attenzione: LÖVE '${ver:-?}' trovato, Arcade è scritto per la 11.5." ;;
  esac
}

# ---------------------------------------------------------
# Installazione (rifarla = aggiornare: i salvataggi non si toccano)
# ---------------------------------------------------------
install() {
  [ -f "$SRC/main.lua" ] || die "non trovo $SRC/main.lua (lancia lo script dalla repo)."
  # Modo della finestra: se non lo dici, resta quello dell'installazione precedente
  if [ -z "$mode" ] && [ -f "$APPDIR/mode" ]; then mode="$(cat "$APPDIR/mode")"; fi
  [ "$mode" = auto ] && mode=""
  ensure_love
  mkdir -p "$APPDIR" "$BIN" "$(dirname "$DESKTOP")" "$(dirname "$ICON")"

  # Il gioco: copia in game.new e poi scambio, così un errore a metà
  # non lascia un'installazione rotta. Gli screenshot non servono.
  rm -rf "$GAME.new"
  cp -R "$SRC" "$GAME.new"
  rm -rf "$GAME.new/screenshots"
  rm -rf "$GAME"
  mv "$GAME.new" "$GAME"
  rm -f "$APPDIR/arcade.love"          # vecchia installazione (prima versione dello script)

  local version
  version="$(git -C "$ROOT" describe --always --dirty --tags 2>/dev/null || echo "sconosciuta")"
  printf '%s %s\n' "$version" "$(date +%F)" > "$APPDIR/version"
  # Per "CHECK FOR UPDATES" dentro il gioco (Arcade/core/update.lua):
  # quale commit è installato e dov'è la repo da cui aggiornare
  {
    printf 'sha=%s\n' "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || true)"
    printf 'repo=%s\n' "$ROOT"
    printf 'installer=linux\n'
  } > "$GAME/VERSION"
  printf '%s\n' "$mode" > "$APPDIR/mode"

  cp "$SRC/assets/icon/arcade.png" "$ICON"

  # Il comando "arcade". Le variabili SDL danno alla finestra la classe
  # "arcade": serve a Hyprland (regole finestra) e al launcher (icona giusta).
  cat > "$CMD" <<EOF
#!/usr/bin/env bash
# Comando creato da tools/install-linux.sh: non modificarlo, si rigenera.
#   arcade                 gioca (anche: arcade --open tris, --fullscreen, --windowed)
#   arcade --version       versione installata
#   arcade --update        scarica gli aggiornamenti dalla repo e reinstalla
#   arcade --uninstall     disinstalla
set -e
export SDL_VIDEO_X11_WMCLASS=arcade SDL_VIDEO_WAYLAND_WMCLASS=arcade SDL_APP_ID=arcade
case "\${1:-}" in
  --version)   exec cat $(printf '%q' "$APPDIR/version") ;;
  --update)    exec bash $(printf '%q' "$ROOT/tools/install-linux.sh") --update ;;
  --uninstall) shift; exec bash $(printf '%q' "$ROOT/tools/install-linux.sh") --remove "\$@" ;;
esac
exec love $(printf '%q' "$GAME") ${mode} "\$@"
EOF
  chmod +x "$CMD"

  # La voce nel menu delle app (walker su Omarchy, ma anche rofi, wofi, fuzzel...)
  cat > "$DESKTOP" <<EOF
[Desktop Entry]
Type=Application
Version=1.5
Name=Arcade
GenericName=Mini giochi
Comment=Pong, Tris, Campo minato, 2048
Exec="$CMD"
Icon=arcade
Terminal=false
Categories=Game;ArcadeGame;
Keywords=giochi;games;pong;tris;minesweeper;2048;love;
StartupWMClass=arcade
Actions=fullscreen;windowed;

[Desktop Action fullscreen]
Name=Schermo intero
Exec="$CMD" --fullscreen

[Desktop Action windowed]
Name=In finestra
Exec="$CMD" --windowed
EOF
  # La cache delle icone si aggiorna solo se esiste già (crearla da zero
  # nasconderebbe le icone che altre app aggiungono dopo).
  if [ -f "$DATA/icons/hicolor/icon-theme.cache" ] && command -v gtk-update-icon-cache >/dev/null; then
    gtk-update-icon-cache -q -t -f "$DATA/icons/hicolor" || true
  fi

  say "Arcade installato (versione $(cut -d' ' -f1 "$APPDIR/version"))."
  say "  Menu:     Super + Spazio, cerca \"Arcade\""
  say "  Comando:  arcade"
  case ":$PATH:" in
    *":$BIN:"*) ;;
    *) say "  Nota: $BIN non è nel PATH; usa $CMD oppure aggiungilo al PATH." ;;
  esac
  say "  Aggiorna: arcade --update     Disinstalla: arcade --uninstall"
}

case "$action" in
  install) install ;;
  update)
    git -C "$ROOT" pull --ff-only || die "git pull non riuscito (modifiche locali?)."
    # riparte con lo script appena scaricato, che può essere cambiato
    args=()
    [ -n "$mode" ] && args+=("$mode")
    [ "$yes" = 1 ] && args+=(--yes)
    exec bash "$ROOT/tools/install-linux.sh" "${args[@]}" ;;
  remove)  remove ;;
esac
