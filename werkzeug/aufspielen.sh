#!/bin/sh
# Kopiert Programm, Termine und Icon-Schrift auf den Kindle und zeichnet einmal neu.
#   KINDLE=192.168.188.38 werkzeug/aufspielen.sh
# Der Kindle muss wach sein (Knopf drücken), sonst ist er nicht im WLAN.
K=$(cd "$(dirname "$0")/.." && pwd)
H=root@${KINDLE:-192.168.188.38}
s() { ssh -o BatchMode=yes -o ConnectTimeout=5 "$H" "$@"; }
s 'mkdir -p /var/local/wetter' || { echo "Kindle nicht erreichbar"; exit 1; }
s 'cat > /var/local/wetter/wetter.lua'   < "$K/kindle/wetter.lua"
s 'cat > /var/local/wetter/wetterd.sh'   < "$K/kindle/wetterd.sh"
T="$K/kindle/termine.txt"; [ -f "$T" ] || T="$K/kindle/termine.beispiel.txt"
s 'cat > /var/local/wetter/termine.txt'  < "$T"
s 'cat > /var/local/wetter/lucide.ttf'   < "$K/kindle/lucide.ttf"
s '[ -x /var/local/wetter/luajit ] || cp /mnt/us/koreader/luajit /var/local/wetter/luajit'
s 'cd /var/local/wetter && WETTER_STAND=$(cat stand 2>/dev/null) ./luajit wetter.lua wetter.csv 2>/dev/null; stop wetter >/dev/null 2>&1; start wetter'
echo fertig
