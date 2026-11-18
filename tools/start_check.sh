#!/bin/zsh
# Viele Starts hintereinander: Lädt die Welt jedes Mal bis zum Ende? (Hänger beim Laden, docs/testen.md)
# Jeder Start bekommt einen zufälligen Startpunkt (±30 km) und eine zufällige Uhrzeit und beendet sich, sobald
# die Welt geladen ist (--quitready). Hängt ein Start länger als LIMIT Sekunden, zählt er als Hänger.
# Aufruf (im Projektordner):
#   tools/start_check.sh [ANZAHL]                       im Editor-Godot (Standard 50)
#   tools/start_check.sh [ANZAHL] --app[=PFAD.app]      gegen die exportierte App
#   tools/start_check.sh [ANZAHL] --project=ORDNER      anderer Projektordner (z. B. alter Stand zum Vergleich;
#                                                       dort ohne --quitready: Foto und Ende nach dem Laden)
# Ergebnis: screenshots/startcheck/ (ein Log je Lauf) und eine Zusammenfassung am Ende.
set -u
cd "$(dirname "$0")/.."

COUNT=50
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
APP=""
PROJECT="."
LIMIT=150
for arg in "$@"; do
  case "$arg" in
    --app) APP="/Applications/Car Driving World.app" ;;
    --app=*) APP="${arg#--app=}" ;;
    --project=*) PROJECT="${arg#--project=}" ;;
    <->) COUNT=$arg ;;
  esac
done
OUT="screenshots/startcheck"
rm -rf "$OUT"
mkdir -p "$OUT"
SUMMARY="$OUT/zusammenfassung.txt"
: > "$SUMMARY"
HANGS=0
TIMES=()
for i in $(seq 1 $COUNT); do
  # $RANDOM reicht nur bis 32767: zwei zusammensetzen, sonst lägen fast alle Punkte im Minus
  X=$(( (RANDOM * 32768 + RANDOM) % 60001 - 30000 ))
  Z=$(( (RANDOM * 32768 + RANDOM) % 60001 - 30000 ))
  H=$(( RANDOM % 24 ))
  LOG="$OUT/lauf_$i.log"
  if [ "$PROJECT" != "." ]; then
    ARGS=(-- "--shot=startcheck" "--nowait" "--wait=0" "--pos=$X,$Z" "--time=$H")
  else
    ARGS=(-- "--quitready" "--pos=$X,$Z" "--time=$H")
  fi
  if [ -n "$APP" ]; then
    CMD=("$APP/Contents/MacOS/Endlose Welt" "${ARGS[@]}")
  else
    CMD=("$GODOT" --path "$PROJECT" "${ARGS[@]}")
  fi
  "${CMD[@]}" > "$LOG" 2>&1 &
  PID=$!
  SECONDS=0
  HUNG=0
  while kill -0 $PID 2>/dev/null; do
    if [ $SECONDS -ge $LIMIT ]; then
      kill $PID 2>/dev/null; sleep 1; kill -9 $PID 2>/dev/null
      HUNG=1
      break
    fi
    sleep 0.5
  done
  LOADED=$(grep -o "Welt geladen nach [0-9.]*" "$LOG" | head -1 | grep -o "[0-9.]*$")
  STALL=$(grep -c "LADEN HÄNGT" "$LOG")
  if ! grep -q "Godot Engine" "$LOG"; then
    # Kein einziges Wort im Log: Das Spiel ist gar nicht gestartet (z. B. schläft der Mac, Deckel zu)
    HANGS=$((HANGS + 1))
    LINE="Lauf $i: STARTETE NICHT (leeres Log, schläft der Mac?) (--pos=$X,$Z --time=$H)"
  elif [ $HUNG -eq 1 ] || [ -z "$LOADED" ]; then
    HANGS=$((HANGS + 1))
    LINE="Lauf $i: HÄNGT (--pos=$X,$Z --time=$H), Wächter-Meldungen: $STALL"
  else
    TIMES+=($LOADED)
    LINE="Lauf $i: $LOADED s (--pos=$X,$Z --time=$H)$( [ $STALL -gt 0 ] && echo ", Wächter griff ein: $STALL" )"
  fi
  echo "$LINE" | tee -a "$SUMMARY"
done
if [ ${#TIMES[@]} -gt 0 ]; then
  SORTED=($(printf "%s\n" "${TIMES[@]}" | sort -n))
  MEDIAN=${SORTED[$(( (${#SORTED[@]} + 1) / 2 ))]}
  echo "Geladen: ${#TIMES[@]} von $COUNT, Hänger: $HANGS, Median ${MEDIAN} s, schnellster ${SORTED[1]} s, langsamster ${SORTED[-1]} s" | tee -a "$SUMMARY"
else
  echo "Geladen: 0 von $COUNT, Hänger: $HANGS" | tee -a "$SUMMARY"
fi
[ $HANGS -eq 0 ]
