#!/bin/sh
# Holt den aktuellen Kindle-Bildschirm als PNG: werkzeug/bildschirm.sh bild.png
# Für den Paperwhite 3 (1072 x 1448, Zeilenlänge 1088). Braucht Pillow.
K=$(cd "$(dirname "$0")/.." && pwd)
PY=${PYTHON:-$K/.venv/bin/python}; [ -x "$PY" ] || PY=python3
ssh -o BatchMode=yes "root@${KINDLE:-192.168.188.38}" 'dd if=/dev/fb0 bs=1088 count=1448 2>/dev/null' |
"$PY" -c "
import sys; from PIL import Image
d=sys.stdin.buffer.read()
Image.frombytes('L',(1088,1448),d).crop((0,0,1072,1448)).save(sys.argv[1])" "${1:-bildschirm.png}"
