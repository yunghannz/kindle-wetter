#!/bin/sh
# Vorschau auf dem Mac ohne Kindle: zeichnet wetter.lua in ein PNG.
#   vorschau/vorschau.sh                     aktuelle Daten von Open-Meteo
#   vorschau/vorschau.sh testdaten/regen.csv Testdaten
#   TERMINE=testdaten/termine-leer.txt vorschau/vorschau.sh ...
# Ergebnis: vorschau/ausgabe/<name>.png
# Braucht luajit (brew install luajit) und Pillow (siehe README).
# Der Pfad zum Repo darf keine Leerzeichen enthalten.
K=$(cd "$(dirname "$0")/.." && pwd)
cd "$K" || exit 1
mkdir -p vorschau/ausgabe
CSV=${1:-vorschau/ausgabe/live.csv}
N=${2:-$(basename "$CSV" .csv)}
PY=${PYTHON:-$K/.venv/bin/python}
[ -x "$PY" ] || PY=python3
if [ "$CSV" = vorschau/ausgabe/live.csv ]; then curl -s -o "$CSV" "$(luajit kindle/wetter.lua --url)"; fi
T="$K/kindle/termine.txt"; [ -f "$T" ] || T="$K/kindle/termine.beispiel.txt"
rm -f vorschau/ausgabe/canvas.png
FBINK="$PY $K/vorschau/fakefbink.py" \
WETTER_FONTS="$K/vorschau/fonts" WETTER_ICONS="$K/kindle/lucide.ttf" \
WETTER_TERMINE="${TERMINE:-$T}" WETTER_DRAW="$K/vorschau/ausgabe/draw.sh" \
FAKE_CANVAS="$K/vorschau/ausgabe/canvas.png" FAKE_OUT="$K/vorschau/ausgabe/$N.png" \
luajit kindle/wetter.lua "$CSV" && echo "vorschau/ausgabe/$N.png"
