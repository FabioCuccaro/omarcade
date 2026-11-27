#!/usr/bin/env bash
# =========================================================
# tools/build.sh – impacchetta ARCADE
#
#   tools/build.sh love                 -> build/arcade.love
#   tools/build.sh win  <cartella-love> -> build/arcade-win64.zip
#
# Cos'è un .love: è semplicemente uno ZIP della cartella Arcade
# (con main.lua alla radice). Chi ha LÖVE installato lo avvia con
#   love arcade.love
#
# Windows: si "fonde" love.exe con il .love (copy /b love.exe+arcade.love)
# e si mettono accanto le DLL di LÖVE. Serve la cartella di LÖVE 11.5
# per Windows 64 bit (love-11.5-win64.zip da https://love2d.org).
# Lo script funziona da Linux, macOS o Git Bash su Windows.
# =========================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build"
mkdir -p "$OUT"

make_love() {
  rm -f "$OUT/arcade.love"
  # -9 massima compressione, -r ricorsivo, -X niente metadati del sistema
  (cd "$ROOT/Arcade" && zip -9 -r -X -q "$OUT/arcade.love" . -x "screenshots/*")
  echo "Creato $OUT/arcade.love"
}

make_win() {
  local lovedir="${1:-}"
  if [ ! -f "$lovedir/love.exe" ]; then
    echo "Uso: tools/build.sh win <cartella con love.exe> (LÖVE 11.5 win64)" >&2
    exit 1
  fi
  make_love
  local dist="$OUT/arcade-win64"
  rm -rf "$dist" && mkdir -p "$dist"
  cat "$lovedir/love.exe" "$OUT/arcade.love" > "$dist/arcade.exe"
  cp "$lovedir"/*.dll "$dist/"
  cp "$lovedir/license.txt" "$dist/license-love.txt" 2>/dev/null || true
  cp "$ROOT/Arcade/assets/fonts/LICENSE-JetBrainsMono.txt" "$dist/"
  rm -f "$OUT/arcade-win64.zip"
  (cd "$OUT" && zip -9 -r -q arcade-win64.zip arcade-win64)
  echo "Creato $OUT/arcade-win64.zip (dentro: arcade.exe + DLL)"
}

case "${1:-love}" in
  love) make_love ;;
  win)  make_win "${2:-}" ;;
  *)    echo "Uso: tools/build.sh love | win <cartella-love>" >&2; exit 1 ;;
esac
