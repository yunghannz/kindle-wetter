#!/bin/sh
# Wetter auf dem Ruhebildschirm des Kindle.
# Zeichnet das Wetter, sobald der Kindle einschläft, stellt einen Wecker für
# den nächsten Termin (2, 5, 8, 11, 14, 17, 20, 23 Uhr) und holt dann neue Daten.
D=/var/local/wetter
LJ=$D/luajit
CSV=$D/wetter.csv
LOG=/tmp/wetter.log

log() { echo "$(date '+%d.%m. %T') $*" >> $LOG; }

# Beginn des laufenden Drei-Stunden-Abschnitts als Epoch
# Beginn des aktuellen 3-Stunden-Abschnitts (2, 5, 8 … 23 Uhr). Der Wecker kommt manchmal
# ein paar Sekunden zu früh, deshalb zählt ab 2 Minuten vorher schon der neue Abschnitt.
slot_start() {
  t=$(( $(date +%s) + 120 ))
  set -- $t $(date -d @$t '+%H %M %S')
  echo $(( $1 - ((${2#0} + 1) % 3) * 3600 - ${3#0} * 60 - ${4#0} ))
}
next_in() { echo $(( $(slot_start) + 10800 - $(date +%s) + 30 )); }
saver() { [ "$(lipc-get-prop com.lab126.powerd state 2>/dev/null)" = "screenSaver" ]; }
due() { [ -e $D/test-wecker ] || [ ! -s $CSV ] || [ "$(stat -c %Y $CSV)" -lt "$(slot_start)" ]; }

# Nach dem Aufwachen meldet der Kindle-WLAN-Dienst keine Verbindung, obwohl die
# Funkverbindung steht. Deshalb direkt auf wpa_supplicant schauen und bei Bedarf
# selbst eine Adresse per DHCP holen.
wpa() { wpa_cli -i wlan0 status 2>/dev/null | sed -n "s/^$1=//p"; }
hasip() { ifconfig wlan0 2>/dev/null | grep -q "inet addr" && route -n | grep -q "^0.0.0.0"; }
# Gateway merken, solange das WLAN normal läuft; dient als Notlösung nach dem Aufwachen
savegw() { g=$(route -n | awk '$1 == "0.0.0.0" { print $2; exit }'); [ -n "$g" ] && echo "$g" > $D/gw; }
fixroute() { route -n | grep -q "^0.0.0.0" || { [ -s $D/gw ] && route add default gw "$(cat $D/gw)" wlan0 2>/dev/null; }; }
wifi() {
  i=0
  while [ $i -lt 40 ]; do
    if [ "$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)" = CONNECTED ]; then
      [ $i -gt 0 ] && log "WLAN nach $i s"
      savegw; fixroute
      return 0
    fi
    if [ "$(wpa wpa_state)" = COMPLETED ]; then
      hasip || udhcpc -i wlan0 -n -q -t 4 -T 2 >/dev/null 2>&1
      hasip || fixroute
      if hasip; then log "WLAN über wpa nach $i s"; return 0; fi
    fi
    case $i in
      3)  lipc-set-prop com.lab126.wifid ensureConnection wifi 2>/dev/null ;;
      10) wpa_cli -i wlan0 reconnect >/dev/null 2>&1 ;;
    esac
    sleep 1; i=$((i + 1))
  done
  log "kein WLAN: cm=$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null) wpa=$(wpa wpa_state)"
  return 1
}

fetch() {
  wifi || { log "kein WLAN"; return 1; }
  if curl -s -m 30 -o $CSV.tmp "$($LJ $D/wetter.lua --url)" && grep -q apparent $CSV.tmp; then
    mv $CSV.tmp $CSV; date +%H:%M > $D/stand; log "Daten geholt"
  else
    log "Abruf fehlgeschlagen"; return 1
  fi
}

draw() {
  saver && [ -s $CSV ] && WETTER_STAND=$(cat $D/stand 2>/dev/null) $LJ $D/wetter.lua $CSV >/dev/null 2>&1 && log "gezeichnet"
}

# Zeigt sofort die letzten Daten und holt neue, falls ein Termin vorbei ist
update() {
  mkdir /tmp/wetter.lock 2>/dev/null || return
  lipc-set-prop com.lab126.powerd deferSuspend 120 2>/dev/null
  draw
  due && fetch && draw
  rmdir /tmp/wetter.lock
}

rmdir /tmp/wetter.lock 2>/dev/null
log "gestartet"

# Am Ladekabel schläft der Kindle nicht, dann übernimmt diese Schleife die Termine
( while sleep 600; do saver && due && update; done ) &

lipc-wait-event -m com.lab126.powerd goingToScreenSaver,wakeupFromSuspend,readyToSuspend |
while read ev rest; do
  case "$ev" in
    goingToScreenSaver) ( sleep 2; update ) & ;;
    wakeupFromSuspend)  last=""; ( sleep 1; update ) & ;;
    readyToSuspend)
      n=$(cat $D/test-wecker 2>/dev/null || next_in)
      lipc-set-prop -i com.lab126.powerd rtcWakeup $n
      [ "$ev$n" != "$last" ] && log "Wecker in $n s"
      last="$ev$n" ;;
  esac
done
