# Kindle-Wetter

Ein alter Kindle Paperwhite zeigt im Ruhezustand das Wetter für heute und ein paar Countdowns. Er holt die Daten selbst aus dem Internet, ohne Server und ohne App. Lesen kann man auf ihm weiterhin ganz normal.

| Trockener Tag | Regentag |
|---|---|
| ![Trockener Tag](bilder/kindle-trocken.png) | ![Regentag](bilder/kindle-regen.png) |

Oben steht, was man anziehen sollte, die Temperatur und bis wann es trocken bleibt. Regnet es, zeigt eine Kurve, wann und wie stark. Darunter stehen Kacheln mit dem Tageslicht im Vergleich zu gestern und den nächsten Terminen aus `kindle/termine.txt`. Die Bilder zeigen die Beispieltermine.

## So funktioniert es

- Sobald der Kindle einschläft, zeichnet ein kleines Programm das Wetterbild über den Ruhebildschirm.
- Um 2, 5, 8, 11, 14, 17, 20 und 23 Uhr weckt er sich selbst, geht ins WLAN, holt neue Daten von [Open-Meteo](https://open-meteo.com) und schläft wieder ein. So sind morgens um 5 Uhr frische Daten da.
- Am Ladekabel schläft der Kindle nicht richtig. Dann prüft das Programm alle 10 Minuten, ob ein Termin dran ist.
- Ohne Kabel verbraucht er zwischen den Terminen fast keinen Strom.

Das Programm besteht aus zwei Dateien. `kindle/wetterd.sh` läuft im Hintergrund, achtet auf Einschlafen und Aufwachen, stellt den Wecker und holt die Daten. `kindle/wetter.lua` rechnet aus den Daten das Bild aus und zeichnet es mit [FBInk](https://github.com/NiLuJe/FBInk).

Getestet ist alles auf einem Kindle Paperwhite 3 (7. Generation) mit Firmware 5.16.2.1.1. Andere Modelle haben andere Bildschirmgrößen, dann muss das Layout in `wetter.lua` angepasst werden.

## Einrichtung

Die Einrichtung dauert etwa eine Stunde. Man braucht einen Computer mit USB-Kabel und das WLAN-Passwort, das auf dem Kindle schon eingerichtet sein sollte.

### 1. Jailbreak mit WinterBreak

Ohne Jailbreak lässt der Kindle keine eigenen Programme zu. WinterBreak ist der aktuelle Jailbreak für Kindles mit Firmware bis 5.18.0.x. Ab Firmware 5.18.1 funktioniert er nicht mehr. Die Firmware-Version steht unter Einstellungen → Geräteoptionen → Geräteinfo.

Die ausführliche Anleitung steht auf [kindlemodding.org](https://kindlemodding.org/jailbreaking/WinterBreak/). Ob das eigene Modell und die Firmware passen, zeigt der [Jailbreak-Wizard](https://kindlemodding.org/jailbreak-wizard.html). Kurz zusammengefasst:

1. Vorher automatische Updates verhindern, wie unter [Prevent Automatic Updates](https://kindlemodding.org/jailbreaking/prevent-auto-update/) beschrieben. Ein Update während des Jailbreaks kann alles zunichtemachen.
2. [WinterBreak.tar.gz](https://github.com/KindleModding/WinterBreak/releases/latest/download/WinterBreak.tar.gz) herunterladen und auf dem Computer entpacken, nicht direkt auf dem Kindle.
3. Auf dem Kindle den Flugmodus einschalten und den Kindle neu starten.
4. Kindle per USB anschließen und alle entpackten Dateien in das Hauptverzeichnis des Kindle kopieren. Auf dem Mac auch den versteckten Ordner `.active_content_sandbox` mitkopieren (im Finder mit Cmd + Shift + Punkt sichtbar machen). Danach den Kindle auswerfen.
5. Auf dem Startbildschirm das Einkaufswagen-Symbol (Kindle Store) antippen. Fragt er, ob der Flugmodus aus soll, „Yes“ wählen.
6. Wenn die WinterBreak-Seite geladen ist, auf das WinterBreak-Symbol tippen und etwa 30 Sekunden warten. Hat es geklappt, läuft Text über den Bildschirm und die Oberfläche startet neu. Sonst die Schritte wiederholen.
7. Danach Update-Dateien löschen, die eventuell im Hauptverzeichnis liegen (`update-….bin`).

Auf unserem Kindle ist zusätzlich der KMC-Hotfix installiert (`/var/local/kmc`). Er hält den Jailbreak auch nach Updates am Leben und bringt FBInk mit, das das Programm zum Zeichnen braucht.

### 2. KOReader installieren

KOReader ist ein anderes Leseprogramm für den Kindle. Wir brauchen ihn wegen zwei Dateien, die er mitbringt: den SSH-Server `dropbear` und `luajit`, mit dem `wetter.lua` läuft.

1. Kindle neu starten und WLAN einschalten.
2. In die Suchleiste auf dem Startbildschirm `;kpm update` eingeben und Enter drücken.
3. Dann `;kpm install koreader` eingeben. Danach liegt KOReader unter `/mnt/us/koreader`.

### 3. Fernzugriff per SSH

Damit man Dateien vom Computer aus auf den Kindle spielen kann, läuft dort ein SSH-Server. Anmelden kann man sich nur mit einem SSH-Schlüssel, nicht mit Passwort.

Für den ersten Zugang über KOReader:

1. Den eigenen öffentlichen Schlüssel (z. B. `~/.ssh/id_ed25519.pub`, sonst mit `ssh-keygen -t ed25519` anlegen) per USB nach `koreader/settings/SSH/authorized_keys` auf den Kindle kopieren.
2. KOReader starten und im Menü unter Netzwerk → SSH-Server den Server starten. Er läuft auf Port 2222.
3. Die IP-Adresse des Kindle steht im Router oder in KOReader unter Netzwerk → Netzwerkinfo.

```bash
ssh -p 2222 root@IP-DES-KINDLE
```

Damit SSH dauerhaft und ohne KOReader läuft, auf dem Kindle:

```sh
mkdir -p /var/local/ssh/settings/SSH
cp /mnt/us/koreader/dropbear /var/local/ssh/
cp /mnt/us/koreader/settings/SSH/* /var/local/ssh/settings/SSH/
```

Dann vom Computer aus Startskript und Autostart hinüberkopieren:

```bash
ssh -p 2222 root@IP-DES-KINDLE 'cat > /var/local/ssh/start.sh; chmod +x /var/local/ssh/start.sh' < kindle/ssh/start.sh
ssh -p 2222 root@IP-DES-KINDLE 'mntroot rw; cat > /etc/upstart/ssh-autostart.conf; mntroot ro' < kindle/ssh/ssh-autostart.conf
```

Nach einem Neustart des Kindle (Knopf 40 Sekunden halten) ist er per `ssh root@IP-DES-KINDLE` auf dem normalen Port 22 erreichbar.

Es lohnt sich, dem Kindle im Router eine feste IP-Adresse zu geben.

### 4. Wetter installieren

Vorher den Standort in `kindle/wetter.lua` eintragen, Zeile 5:

```lua
local LAT, LON = "52.52", "13.41" -- Berlin-Mitte
```

Breiten- und Längengrad findet man zum Beispiel in Google Maps per Rechtsklick auf den Ort. Danach `kindle/termine.beispiel.txt` nach `kindle/termine.txt` kopieren und die eigenen Termine eintragen (siehe unten). `termine.txt` bleibt außerhalb von Git, damit private Termine nicht im Repo landen.

Programmdateien hinüberspielen, der Kindle muss dafür wach sein:

```bash
KINDLE=IP-DES-KINDLE werkzeug/aufspielen.sh
```

Einmalig den Hintergrunddienst eintragen:

```bash
ssh root@IP-DES-KINDLE 'mntroot rw; cat > /etc/upstart/wetter.conf; mntroot ro; start wetter' < kindle/wetter.conf
```

Ab jetzt erscheint das Wetter, sobald der Kindle einschläft. Nach Änderungen an Programm oder Terminen reicht wieder `werkzeug/aufspielen.sh`.

### 5. Updates von Amazon sperren

Ein Firmware-Update von Amazon kann den Jailbreak entfernen. Ein leerer Ordner mit dem Namen der Update-Datei verhindert, dass der Kindle ein Update herunterlädt:

```bash
ssh root@IP-DES-KINDLE 'mkdir -p /mnt/us/update.bin.tmp.partial'
```

## Termine

`kindle/termine.txt` enthält eine Zeile pro Countdown: Datum, der Text hinter „X Tage“ und ein Icon in eckigen Klammern.

```
jährlich 12-24 bis Weihnachten [tree-pine]
2027-03-22 bis zu den Osterferien [luggage]
! 2027-10-11 bis zum Urlaub [plane]
```

- `jährlich MM-TT` wiederholt sich jedes Jahr.
- Ein `!` am Anfang zeigt den Termin immer an. Sonst kommen nur die nächsten, die Platz haben.
- Vergangene Termine verschwinden von selbst. Am Tag selbst steht „Heute“, am Vortag „Morgen“.
- Welche Icons es gibt, steht in `wetter.lua` in der Liste `GLYPH`. Die Namen kommen von [Lucide](https://lucide.dev/icons/).

## Vorschau auf dem Mac

Änderungen am Layout kann man ohne Kindle ausprobieren. Die Vorschau führt dasselbe `wetter.lua` aus und zeichnet in ein PNG.

```bash
brew install luajit
python3 -m venv .venv && .venv/bin/pip install pillow
vorschau/vorschau.sh testdaten/regen.csv
```

Das Bild liegt dann in `vorschau/ausgabe/`. Ohne Datei holt das Skript die aktuellen Daten. Mit `TERMINE=testdaten/termine-leer.txt` davor lassen sich andere Termine testen. Die Vorschau nutzt Arial, weil die Kindle-Schrift Amazon Ember nicht im Repo liegt. Wer sie vom Kindle (`/usr/java/lib/fonts`) nach `vorschau/fonts/` kopiert, bekommt ein genaues Bild.

`werkzeug/bildschirm.sh bild.png` holt den echten Bildschirm des Kindle als PNG.

## Fehlersuche

Das Programm schreibt ein Protokoll nach `/tmp/wetter.log` auf dem Kindle. Daran sieht man, wann er gezeichnet, Daten geholt und den Wecker gestellt hat.

```bash
ssh root@IP-DES-KINDLE 'cat /tmp/wetter.log'
```

Schläft der Kindle, ist er nicht im WLAN und per SSH nicht erreichbar. Dann einmal den Knopf drücken.

Zum Testen des Weckers kann man ihn alle zwei Minuten aufwachen lassen. Danach die Datei unbedingt wieder löschen, sonst ist der Akku schnell leer.

```bash
ssh root@IP-DES-KINDLE 'echo 120 > /var/local/wetter/test-wecker'
ssh root@IP-DES-KINDLE 'rm /var/local/wetter/test-wecker'
```

Nach dem Aufwachen aus dem Tiefschlaf meldet der WLAN-Dienst des Kindle oft keine Verbindung, obwohl sie steht, und es fehlt die Route ins Internet. `wetterd.sh` holt sich deshalb selbst eine Adresse und trägt den Router als Weg ein. Den Router merkt es sich in `/var/local/wetter/gw`.

## Lizenzen

Wetterdaten von [Open-Meteo](https://open-meteo.com), CC BY 4.0. Icons von [Lucide](https://lucide.dev), ISC-Lizenz (`kindle/LUCIDE-LICENSE`). FBInk, KOReader und dropbear gehören ihren jeweiligen Projekten und sind nicht Teil dieses Repos.
