#!/usr/bin/env bash
# =========================================================
# tools/android-key.sh – crea UNA volta la chiave Android di OmArcade
# e la mette nei secret di GitHub, così APK di GitHub e APK del PC
# hanno la stessa firma e si aggiornano uno sopra l'altro.
#
#   tools/android-key.sh            crea la chiave (se manca) e, se c'è gh
#                                   collegato, carica i 4 secret sulla repo
#   tools/android-key.sh --secrets  ricarica solo i secret (chiave già fatta)
#
# Dove finisce (solo sul tuo PC, MAI nella repo):
#   ~/.config/omarcade/android/omarcade.jks   la chiave
#   ~/.config/omarcade/android/key.env        password e alias (permessi 600)
# Fanne una copia (gestore di password, chiavetta): se la perdi, il prossimo
# APK non si installa sopra il vecchio.
# tools/build-android.sh la trova da sola: niente variabili da scrivere.
# =========================================================
set -euo pipefail

DIR="${OMARCADE_KEY_DIR:-$HOME/.config/omarcade/android}"
KS="$DIR/omarcade.jks"
ENVF="$DIR/key.env"
ALIAS="omarcade"
REPO="${OMARCADE_REPO:-FabioCuccaro/omarcade}"

say() { printf '\033[1;33m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERRORE:\033[0m %s\n' "$*" >&2; exit 1; }

ONLY_SECRETS=0
case "${1:-}" in
  "") ;;
  --secrets) ONLY_SECRETS=1 ;;
  -h|--help) sed -n '2,19p' "$0"; exit 0 ;;
  *) die "Uso: tools/android-key.sh [--secrets]" ;;
esac

# keytool: c'è in ogni JDK (va bene qualunque versione)
KT="$(command -v keytool || true)"
if [ -z "$KT" ]; then
  for d in "${JAVA_HOME:-}" /usr/lib/jvm/java-17-openjdk /usr/lib/jvm/default /usr/lib/jvm/*; do
    [ -n "$d" ] && [ -x "$d/bin/keytool" ] && KT="$d/bin/keytool" && break
  done
fi

if [ ! -f "$KS" ]; then
  [ "$ONLY_SECRETS" = 0 ] || die "Non c'è ancora la chiave $KS: lancia tools/android-key.sh senza --secrets"
  [ -n "$KT" ] || die "Manca keytool (è nel JDK). Su Omarchy: sudo pacman -S jdk17-openjdk"
  say "Creo la chiave in $KS"
  mkdir -p "$DIR"; chmod 700 "$DIR"
  # Una password lunga a caso (48 cifre esadecimali: niente problemi di quoting)
  PASS="$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  [ "${#PASS}" = 48 ] || die "non riesco a generare la password"
  umask 077
  "$KT" -genkeypair -keystore "$KS" -storetype PKCS12 -alias "$ALIAS" \
    -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=OmArcade" \
    -storepass "$PASS" -keypass "$PASS" >/dev/null 2>&1 ||
    die "keytool non è riuscito a creare la chiave"
  printf 'OMARCADE_KEYSTORE=%s\nOMARCADE_KEYSTORE_PASS=%s\nOMARCADE_KEY_ALIAS=%s\nOMARCADE_KEY_PASS=%s\n' \
    "$KS" "$PASS" "$ALIAS" "$PASS" > "$ENVF"
  chmod 600 "$KS" "$ENVF"
else
  say "La chiave c'è già: $KS (non la rifaccio, la firma deve restare la stessa)"
fi
[ -f "$ENVF" ] || die "Manca $ENVF (password della chiave)"
# shellcheck disable=SC1090
. "$ENVF"

if [ -n "$KT" ]; then
  FP="$("$KT" -list -v -keystore "$KS" -storepass "$OMARCADE_KEYSTORE_PASS" 2>/dev/null |
        sed -n 's/^[[:space:]]*SHA256: *//p' | head -n1)"
  [ -n "$FP" ] && say "Impronta della chiave (SHA-256): $FP"
fi

# ---------------------------------------------------------
# Secret di GitHub: con gh in automatico, altrimenti a mano
# ---------------------------------------------------------
if command -v gh >/dev/null && gh auth status >/dev/null 2>&1; then
  say "Carico i 4 secret su $REPO (gh)"
  base64 -w0 "$KS" | gh secret set ANDROID_KEYSTORE_BASE64 --repo "$REPO"
  printf '%s' "$OMARCADE_KEYSTORE_PASS" | gh secret set ANDROID_KEYSTORE_PASSWORD --repo "$REPO"
  printf '%s' "$OMARCADE_KEY_ALIAS"     | gh secret set ANDROID_KEY_ALIAS --repo "$REPO"
  printf '%s' "$OMARCADE_KEY_PASS"      | gh secret set ANDROID_KEY_PASSWORD --repo "$REPO"
  say "Fatto. Ora: Actions > Android APK > Run workflow -> artifact omarcade-android-release"
else
  B64="$DIR/omarcade.jks.base64.txt"
  base64 -w0 "$KS" > "$B64"; chmod 600 "$B64"
  cat <<MSG

gh non c'è (o non è collegato: gh auth login). Metti i secret a mano:
GitHub > repo > Settings > Secrets and variables > Actions > New repository secret

  ANDROID_KEYSTORE_BASE64    il contenuto di $B64
  ANDROID_KEYSTORE_PASSWORD  $OMARCADE_KEYSTORE_PASS
  ANDROID_KEY_ALIAS          $OMARCADE_KEY_ALIAS
  ANDROID_KEY_PASSWORD       $OMARCADE_KEY_PASS

Poi cancella $B64 (rm) e lancia Actions > Android APK > Run workflow.
MSG
fi
echo
echo "Ricorda: copia $DIR in un posto sicuro (è la tua firma Android)."
