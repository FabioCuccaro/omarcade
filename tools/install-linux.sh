#!/usr/bin/env bash
# =========================================================
# tools/install-linux.sh – installa ARCADE per l'utente (Omarchy / Arch)
#
# Prima:  sudo pacman -S love      (LÖVE 11.5 è nei repo di Arch)
# Poi:    tools/install-linux.sh
#
# Copia build/arcade.love in ~/.local/share/arcade e aggiunge
# una voce "Arcade" al menu delle app (file .desktop), così lo
# trovi nel launcher di Omarchy (Super + Spazio).
# Per disinstallare: tools/install-linux.sh --remove
# =========================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
APPDIR="$DATA/arcade"
DESKTOP="$DATA/applications/arcade.desktop"

if [ "${1:-}" = "--remove" ]; then
  rm -rf "$APPDIR" "$DESKTOP"
  echo "Arcade rimosso."
  exit 0
fi

if ! command -v love >/dev/null; then
  echo "LÖVE non trovato. Su Arch/Omarchy: sudo pacman -S love" >&2
  exit 1
fi

"$ROOT/tools/build.sh" love
mkdir -p "$APPDIR" "$(dirname "$DESKTOP")"
cp "$ROOT/build/arcade.love" "$APPDIR/arcade.love"

cat > "$DESKTOP" <<DESK
[Desktop Entry]
Type=Application
Name=Arcade
Comment=Mini giochi in LÖVE (Pong, Tris, ...)
Exec=love "$APPDIR/arcade.love"
Icon=applications-games
Terminal=false
Categories=Game;
DESK

echo "Installato. Avvia da terminale con:  love \"$APPDIR/arcade.love\""
echo "oppure cerca \"Arcade\" nel menu delle applicazioni."
