# Übergabe: Kindle als Smart-Home-Steuerung

Stand: 29.12.2026. Bisher nur Konzept. Am Programm wurde nichts geändert, und am Kindle wurde nichts ausprobiert.

## Ziel

Der Kindle soll zusätzlich zum Wetter das Smart Home steuern. Apple Home bleibt die Zentrale. Das Wetter bleibt der Ruhebildschirm, und Lesen soll weiter normal gehen.

## Was feststeht

- Der Kindle kann Apple Home nicht direkt steuern, weil es dafür keine offene Schnittstelle gibt. HomePod und Apple TV helfen nicht, darauf laufen keine eigenen Programme.
- Es braucht deshalb einen Übersetzer im WLAN: Kindle → HTTP → Übersetzer → Apple Home.
- Im Ruhezustand reagiert der Touchscreen nicht. Man muss erst den Knopf drücken und auf das WLAN warten.
- Dauerhaft wach geht sinnvoll nur am Ladekabel.

## Offene Fragen an Stephan

1. Läuft dauerhaft ein Mac, NAS oder Raspberry Pi? Davon hängt der Übersetzer ab.
2. Welche Geräte sollen gesteuert werden (Hue, Shelly, andere)?
3. Hängt der Kindle fest am Strom oder bleibt er mobil?
4. Welche Tasten? Idee: vier bis sechs Szenen wie „Alles aus“, „Abend“, „Film“.

## Wahl des Übersetzers

| Lage | Weg |
|---|---|
| Mac immer an | Pro Szene ein Kurzbefehl, dazu ein kleiner HTTP-Dienst, der `shortcuts run "Name"` aufruft. Kein Homebridge nötig |
| Raspberry Pi oder NAS | Homebridge mit virtuellen Schaltern, die sich per HTTP auslösen lassen. In Apple Home startet je Schalter eine Automation die Szene |
| Zustände und Verläufe gewünscht | Home Assistant, Schalter über die HomeKit Bridge an Apple Home geben |
| Nur Hue oder Shelly | Direkt per lokaler HTTP-Schnittstelle, ganz ohne Übersetzer. Apple-Szenen lassen sich so nicht auslösen |

Der Dienst sollte nur im Heimnetz erreichbar sein, ein Geheimwort verlangen und nur fest eingetragene Szenen zulassen. Geheimwort und Adressen gehören nicht ins Git, so wie `kindle/termine.txt`.

## Vorgeschlagene Schritte

1. **Übersetzer:** eine einzige Szene einrichten und vom Computer aus mit `curl` auslösen.
2. **Vom Kindle:** denselben `curl`-Aufruf per SSH auf dem Kindle ausführen. Erst wenn das klappt, lohnt sich die Oberfläche.
3. **Touch prüfen:** herausfinden, welches Gerät unter `/dev/input/` die Berührungen liefert und wie die Koordinaten zum Bild (1072 × 1448) passen.
4. **Oberfläche:** Tastenseite zeichnen, Berührungen auswerten, Rückmeldung zeigen, „Schließen“-Taste einbauen.
5. **Einbinden:** Seite beim Aufwecken zeigen und prüfen, dass Wetter, Wecker und Lesen weiter funktionieren.

Schneller Zwischenschritt für 4: eine einfache Webseite mit großen Tasten, die der Übersetzer ausliefert und die man im Kindle-Browser öffnet. Damit lässt sich testen, ob man die Steuerung im Alltag benutzt.

## Anknüpfungspunkte im Code

- `kindle/wetterd.sh`: wartet per `lipc-wait-event` auf `goingToScreenSaver`, `wakeupFromSuspend` und `readyToSuspend`. `wakeupFromSuspend` kommt auch beim Wecker alle drei Stunden, also nicht einfach daran die Tastenseite hängen. Als Signal fürs Entsperren durch den Nutzer `outOfScreenSaver` prüfen (ungetestet).
- `wifi()` in derselben Datei umgeht das Problem, dass das WLAN nach dem Aufwachen fälschlich als getrennt gilt. Vor dem Schalten wiederverwenden.
- `kindle/wetter.lua`: zeichnet mit FBInk. `text()`, `rect()`, `measure()`, `glyph()` und `tile()` (lokal in `render()`) sind Vorlagen für Tasten. Icons stehen in `GLYPH`.
- Die Tastenseite am besten als eigenes Programm bauen, damit ein Fehler dort das Wetter nicht mitreißt.
- Die Kindle-Oberfläche bekommt Berührungen ebenfalls mit und kann über die Tasten zeichnen. Das ist das größte technische Risiko, deshalb Schritt 3 früh klären.

## Werkzeuge

- `KINDLE=IP werkzeug/aufspielen.sh` spielt das Programm auf. Neue Dateien muss man dort ergänzen.
- `KINDLE=IP werkzeug/bildschirm.sh bild.png` holt den Bildschirm.
- `vorschau/vorschau.sh testdaten/regen.csv` zeichnet ohne Kindle.
- Protokoll auf dem Kindle: `/tmp/wetter.log`.

Einrichtung, SSH und Fehlersuche stehen in der [README](README.md).
