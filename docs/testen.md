# Testen

Alle Startargumente stehen mit Erklärung im Kopf von `scripts/debug_tools.gd`. Testbefehle für
einzelne Themen (Orte, Koordinaten) stehen in der jeweiligen Themen-Datei unter „Testen“.

## Testlauf nach jedem Teil (Pflicht)

- `tools/test.sh` (ca. 110 s): startet das Spiel mit `--selftest` (`scripts/self_test.gd`): 25 s
  Autopilot auf der Landstraße, Sprung auf die Autobahn bei (1200, −4000) mit Ladebildschirm, 25 s
  Autobahn, 2 s Zurückspulen, dann je 3,5 s Cockpit-Sicht (mit Regen), Ego-Sicht, Regen (wieder Verfolger), Schnee
  (Winter), Nacht (23 Uhr), Garage (schließt mit „Losfahren“),
  große Karte, Fotomodus, Pausemenü und 12 s Autopilot. Danach „SELFTEST ENDE“ und Beenden.
- Ausgewertet werden Rückgabewert, die Zeile „SELFTEST ENDE“ (fehlt sie: stiller Absturz oder
  Hänger; nach 300 s wird abgebrochen) und alle Zeilen mit ERROR, WARNING, Parse Error, leaked im
  Log `screenshots/test.log` (auch aus dem vorherigen `--import`). Ist der Autopilot kaum gefahren
  (Landstraße < 150 m, Autobahn < 300 m), ist das auch ein Fehler. Ergebnis: „OK“ (Rückgabe 0) oder
  die Liste. Bekannte harmlose Meldungen stehen in `KNOWN` im Skript (mit Begründung).
- `tools/test.sh --app` testet die exportierte App in /Applications (Log `screenshots/test_app.log`,
  Fotos dort in `user://selftest/`), `--shots` macht ein Foto pro Schritt
  (`screenshots/selftest_*.png`), weitere Argumente gehen ans Spiel (z. B. `--car=e92`).
- Testläufe speichern nichts: Auch die Garage speichert beim Schließen nur ohne Testargument
  (vorher hätte ein Test das gewählte Auto überschrieben).

## Welt-Prüfer (nach Änderungen an Straßen, Gelände, Tunneln, Dörfern)

- `Godot --headless --path . -s res://tools/world_check.gd -- [--size=40] [--center=X,Z] [--times]`:
  rechnet die Straßen Feld für Feld (4 × 4 km, Schlangenlinie) und baut für jeden Abschnitt Mesh
  und Kollision wie im Spiel, dazu Gelände-Kacheln Stufe 0 mit Bäumen entlang der Straßen.
  Dauer: ein Feld ~20 s (das meiste sind die Gelände-Kacheln mit Bäumen), 12 × 12 km ~3 min,
  40 × 40 km ~25 min.
- Fehlerarten (Stelle = 40-m-Feld): Fahrbahnen überschneiden sich (Fahrstreifen von A liegt auf
  der Fahrfläche von B, Höhenunterschied < 3,5 m; erlaubt an gemeinsamen Enden bis 60 m, nah an der
  eigenen Kreuzung, Rampen auf ihrer Autobahn außerhalb der Hauptfahrbahn ab 9,6 m neben der Mitte),
  Straße durch fremde Kreuzung, Leitplanke/Brüstung bzw. Tunnelwand/Portal in einer fremden
  Fahrbahn (senkrechte Kollisionsflächen, keine Ausnahmen außer der Mittelleitplanke, die im
  nächsten Autobahn-Abschnitt weiterläuft), Loch im Gelände (Dreieck mit NaN-Ecke; Strahl nach
  unten: nichts = „Fall unter die Map“, mehr als 3 m tiefer = „Fall in die Röhre“), Baum/Busch/Fels
  auf Straße oder schwebend (Fuß > 0,15 m über dem Gelände), Haus auf Straße oder schwebend (Ecke
  > 0,6 m über dem Gelände), Straße im Wasser, Kreuzung mit Lücke oder Höhensprung (> 0,25 m) am Arm,
  Autobahn-Stufe am Stützpunkt (Ende eines Abschnitts und Anfang des nächsten > 5 cm auseinander, seit 1.2).
- Ausgabe: Anzahl je Fehlerart, je 4 Beispiele mit Foto-Befehl (`--pos --cam --lookat`), alle
  Stellen in `screenshots/world_check.txt`.

- Loch-Prüfung im Welt-Prüfer: Strahl von 30 m über dem Gelände nach unten. Landung auf dem
  Tunnel-Deckel, dem Sockel oder der offenen Straße vor dem Portal ist in Ordnung (wie ein Sturz von
  einer Böschung); Fehler sind „unter die Map“ (nichts darunter) und „in die Röhre“ (mindestens 1 m
  hinter dem Portal zwischen den Wänden). Häuser „schweben“ erst ab 1,4 m Luft (so tief reicht der
  Sockel). Über das Ende eines Abschnitts hinaus zählt nur 0,5 m Überstand.
- Fehlersuche im Prüfer: `--info=X,Y,Z` (Angaben zu einem Abschnitt, Deckel-Flächen),
  `--probe=X,Z,KX,KY,KZ` (Abstand zu den Leitplanken-Sperrzonen eines Abschnitts), `--crossing=X,Z` (alle
  Abschnitte bis 40 m um die Stelle mit Höhe, Gelände, Tunnel und Höhengrenzen; mit `--size=4 --center=X,Z`
  nur ein Feld); wartet ein Feld
  länger als 40 s auf Straßen, nennt er die unfertigen und laufenden Abschnitte.
- Kennzeichen: `--car=ID --carview=0|180 --carzoom=4.2` (Nahaufnahme vorne/hinten),
  `--trafficview=s3|accord|id_buzz|aztek|lc500,0|180` (ein Verkehrsauto), `--noplate` (ohne
  Kennzeichen). Werkzeuge: `tools/plate_measure.gd` (`--dry`, `--list`, `--cars=`),
  `tools/plate_scan.gd` (Teile mit Kennzeichen-Namen in allen Modellen).
- Reset: `--bench=30 --resettest` (siehe `autos.md`, Reset).
- Fallversuch: `-- --droptest=X,Z;X,Z;… --pos=X,Z` setzt das Auto an jeder Stelle 2 m über der
  höchsten Fläche bzw. dem natürlichen Gelände ab und meldet nach 2,5 s „ok“, „DURCHGEFALLEN“ (nichts
  darunter) oder „IN DIE RÖHRE GEFALLEN“ (mindestens zwischen den Röhrenwänden hinter dem Portal);
  `--dropdrive=S` fährt danach S Sekunden geradeaus (`--heading`). Beispiel:
  `--droptest=-1581,-8337;-1874,-8062 --pos=-1562,-8360`.

## Grundregeln

- Godot im Projektordner: `/Applications/Godot.app/Contents/MacOS/Godot --path . -- ARGUMENTE`
  (alles nach `--` sind Spiel-Argumente).
- Testläufe mit Argumenten nehmen die Standard-Einstellungen, laden und speichern keine Spielstände
  (Karte, Orte, Aussichtspunkte, Prüfstand nur im Speicher) und laufen klar/Sommer, außer mit
  `--weather=…` / `--season=…`. Ohne `--car` fährt der M2.
- Testläufe mit `--always-on-top` starten: Ist das Spielfenster ganz verdeckt, zeichnet macOS es
  nicht und das Foto hängt (Hauptthread in nanosleep).
- Achtung bei eigenen Prüfskripten (`-s`): Ohne Testargument öffnet nach dem Laden die
  Garage und pausiert das Spiel, dann kommt z. B. ein `jump_to` nie an. Garage schließen.
- Neue `class_name`-Skripte erst nach `Godot --headless --path . --import` bekannt, sonst
  meldet ein Start ohne Editor „Could not find type“.
- `--heading`: 0° = +Z (Süden), 90° = +X (Osten).

## Foto- und Benchmark-Befehle

- Testen: `Godot --path . -- --shot=NAME --pos=X,Z --heading=G --fly=H --time=H` speichert
  `screenshots/NAME.png`. `-- --bench=20` misst FPS (siehe `scripts/debug_tools.gd`).
  `--carview=G` stellt die Kamera neben das Auto (0 = vorne, 180 = hinten), `--steer=left`
  lenkt dabei (Vorderräder prüfen), `--car=e30` startet mit diesem Auto. `--view=cockpit|ego`
  setzt die Kamera ins Auto (mit `--steer=left` ist das Lenkrad eingeschlagen). `--crashtest` (mit
  `--bench=12 --highway`) fährt in die Leitplanke (Funken, Schlag, Kamera-Ruck, siehe `autos.md`).
  `--rewindtest` (mit `--bench=17 --highway`) spult 2,5 s zurück (Fotos `rewind_1`, `rewind_2`),
  `--drifttest` (mit `--bench=12 --highway --car=f90 --2wd`) zeigt einen Power-Drift (`drift_1/2`),
  `--2wd` startet im 2WD-Modus, `--carfx=W,S,F` setzt Nässe, Schnee und Eis am Auto fürs Foto.
  `--wiper=P` hält die Scheibenwischer an dieser Stelle des Wischgangs an (0–1, z. B. `--view=cockpit
  --weather=storm --wiper=0.3`). `--roof` öffnet das Stoffverdeck (Boxster). `--seed=N` startet in einer anderen Welt (Standard 1337,
  auch beim Welt-Prüfer: `-s res://tools/world_check.gd -- --size=12 --seed=N`). Neues Auto prüfen:
  `tools/new_car.gd -- --file=PFAD.glb` (Bericht in screenshots/).
  `--burnout=S` macht einen Burnout (Gas und Bremse), lässt nach S Sekunden die Bremse los und hält mit
  `--carview` die Kamera danach an (Gummifleck), z. B. `--burnout=5 --carview=120 --carzoom=4.5 --wait=8`.
  `--recordbus=Motor` nimmt mit `--record` nur die Geräusche des Autos auf (Innen/außen: dazu `--view=cockpit`).
- Fotos immer mit `--always-on-top` (wie `tools/test.sh`): Ist das Spielfenster verdeckt oder der Mac zugeklappt,
  liefert macOS keine Bilder mehr, das Spiel steht (25.11.: so sahen mehrere Foto-Läufe und ein Testlauf wie ein
  Hänger aus: das Spiel wartete auf eine Bildfläche; danach, mit sichtbarem Fenster, über 20 Läufe sauber).
- KI-Reaktionen: `--reactions` gibt jede Reaktion aus (`REAKTION …`, mit `--bench` am Ende `BENCH reaktionen`).
  `--reactiontest=bremse|lichthupe|rechts|hupe|kreuzung` baut eine Testszene (Autobahn: mit `--highway
  --traffic=0.01`, Kreuzung: ohne `--highway`): ein Audi S3 und der Spieler fahren gesteuert, die Reaktion kommt
  sicher, mit `--shot=NAME` gibt es 0,2 s danach `NAME_reaktion.png` (Kamera zeigt beide Autos).
  `--levels` (mit `--bench`) misst die Pegel aller Audio-Busse, prüft das Ducking (Test-Meldung bei 10 s)
  und gibt alle 2 s den Hall der Umgebung aus; `BENCH motorsound_ms` zeigt die Rechenzeit des Motorsounds,
  `BENCH rueckspulen_ms` die der Rücklauf-Aufzeichnung.
  `--junctionshot[=yield]` fotografiert eine Kreuzung mit wartendem KI-Auto, `BENCH verkehr` zeigt die Zahl der
  Autos (Autobahn, im Stau) und den Faktor der Uhrzeit.
  `--tunnelshot=sos|sign|bay|fan` fotografiert die Ausstattung langer Tunnel (siehe `tunnel.md`).
  `--edgeview` setzt die Kamera an den rechten Straßenrand. `BENCH abheben` (bei jedem Benchmark) zählt die Zeit
  über 150 km/h ohne Bodenkontakt. Welt-Prüfer: Zeile `KUPPEN` (Halbmesser der Kuppen und Senken),
  `--profile=X,Z` druckt das Höhenprofil um eine Stelle.
  Jeder Benchmark druckt `BENCH langsam 1–12` (langsamste Bilder mit Rechenzeit der Teile, `FrameCosts`).
  `--rainat=S` lässt im Benchmark nach S Sekunden Regen einsetzen, `--nowarmup` schaltet das Vorab-Übersetzen
  der Shader ab. `--nonear` (ohne nahe Detail-Bäume) und `--noimpostor` (ferne Bäume als Modelle) zum Messen. `--nowait` macht das
  Foto, ohne auf die Kacheln zu warten, `--jump=X,Z` springt nach dem Laden weit weg.
- Freie Kamera: `--cam=X,Z,H --lookat=X,Z,H` (H über dem Gelände), Überblick `--fly=H --pitch=G
  --lookat=X,Z`.
- `-- --bench=60` fährt per Autopilot die Straßen ab (Stand M4: 4 km am Stück, ~80 km/h im
  Schnitt, Vollbild ~98 FPS, 1%-Low 77 FPS). `--highway` startet auf der Autobahn (Autopilot
  Vollgas), `--benchshot=10,20` Fotos während der Fahrt, `--shotevery=M` alle M Meter.
- Weitere: `--signshot=curve|limit|end_limit|end_all|wet|tunnel` Foto 9 m vor dem nächsten
  Schild dieser Art, `--cruise=KMH,D,V` (mit `--bench`: echter Tempomat, Lkw D m voraus mit V km/h,
  `--gap=0..3`), `--acc[=KMH]` Autopilot mit Abstand und Überholen, `--race`, `--flash`,
  `--windows[=S]`, `--record=PFAD.wav` (mit `--bench`/`--dyno`), `--splash`, `--shotevery=M`,
  `--dyno=sl65,m4csl,c63` (mit `--shot`, Foto im ersten Lauf und am Ende). Beispiele:
  `--shot=s --pos=300,286 --heading=60 --signshot=curve`, `--bench=75 --highway --pos=6500,-3950
  --heading=90 --cruise=130,300,80 --traffic=0.01` (Verkehr 0 räumt auch Test-Autos weg),
  `--shot=dyno --car=sl65 --dyno=sl65,m4csl,c63`.
- Menüs und Modi: `--garage`, `--map`, `--photo --filter=N`, `--pause=0..5`, `--collection=0|1`,
  `--autopilot` (mit `--bench`), `--quality=niedrig|mittel|hoch|ultra`, `--nohud`, `--hide=A,B`,
  `--quitafter=S` (normaler Start mit Garage und Spielständen, beendet sich nach S Sekunden).
- Eigene Autos: `--pause=6` (Fenster „Eigene Autos“), `--garage --carstats --car=eigen_NAME` (Fenster
  „Fahrwerte“), `--custommax=N` (schon ab N Dreiecken vereinfachen). Immer mit `--savedir=ORDNER`, in dem ein
  Unterordner „Eigene Autos“ liegt. Testdateien: `$G --headless --path . -s res://tools/make_test_cars.gd --
  --out="ORDNER/Eigene Autos"` (E92 gedreht in cm, E30 als ein Mesh, kaputte Datei); dazu z. B. die M4-CSL-GLB aus
  `assets/models/` kopieren. Das erste Starten erkennt nur (Auto noch nicht wählbar), ab dem zweiten wirkt `--car`.
- Viele Starts hintereinander (Hänger beim Laden): `tools/start_check.sh [ANZAHL] [--app[=PFAD]]
  [--project=ORDNER]`: zufälliger Ort (±30 km) und Uhrzeit, `--quitready` beendet nach dem Laden, Zeitlimit
  150 s, Zusammenfassung in `screenshots/startcheck/`. Den Mac dabei wach halten (`caffeinate -dimsu …`, Deckel
  offen, Netzteil): Schläft er ein, starten die Läufe gar nicht (leeres Log) und zählen sonst als Hänger.
  `--stalltest` prüft den Lade-Wächter.
- Speichern prüfen: `--savedir=ORDNER` (eigener Speicher-Ordner, dort auch im Testlauf lesen und schreiben),
  `--autosave=S`; Details in `mac-app.md` („Speicherdateien und Spielstand“).
- Andere App testen: `tools/test.sh --app="build/download/Car Driving World.app"` (Download-Version).
- Testfahrer: `--bench` fährt mit dem Testfahrer (`DebugTools._drive_test_driver`, Ausgaben „Testfahrer: …“,
  `BENCH testfahrer`); das ist nicht der Autopilot aus dem Pausemenü (`--bench --autopilot`, früher `--chill`).
- Oberfläche: `--loadshot=S` (Foto des Ladebildschirms nach S Sekunden), `--midfade=S` (Menü erst S Sekunden
  vor dem Foto öffnen: mitten in der Animation), `--hints` (Tastenhilfe auch im Testlauf), `--whatsnew` (Fenster „Was ist neu“), `--lang=en` (Englisch), `--tts` (Navi-Stimme im Testlauf),
  `--padtest=garage|pause|settings|hints` (Controller nachstellen), z. B.
  `--shot=hinweise --hints --wait=4` oder `--shot=menu_mitte --pause=0 --midfade=0.08`.

## Prüfwerkzeuge (`tools/`)

- `tunnel_check.gd`: liegt etwas Sichtbares in einer Tunnelröhre? (siehe `tunnel.md`)
- `drive_test.gd`: Fahrwerte auf flacher Ebene (0–100, 0–200, Spitze, Bremsweg), `--cars=`
  (siehe `autos.md`)
- `grip_test.gd`: Kurven-g, Schwimmwinkel, Drift (`--cars=`, `--grip=`, `--wet`, `--snow`)
- `landmarks.gd`: Talsperren, Wasserfälle, Brücken mit Foto-Befehlen (siehe `wasser.md`)
- `cockpit_measure.gd`: Schnittbilder jedes Autos mit Maßraster für die Cockpit-Werte im Profil
  (mit Fenster: `Godot --path . -s res://tools/cockpit_measure.gd -- --cars=m2 [--parts] [--showall]`,
  siehe `autos.md`)
- `setup_models.gd`, `setup_traffic_models.gd`: nach jedem Modell-Download (siehe `autos.md`,
  `verkehr.md`)
- `build_mac_app.sh`: Mac-App bauen (siehe `mac-app.md`)

## Absturz-Suche

- Absturz-Suche („stiller Lauf ohne Ausgabe“): 10 Starts mit `--weather=rain`, 8 mit Pausemenü,
  3 ohne Argumente: alle mit Exit-Code 0, Foto bzw. „Welt geladen“, keine Fehler. Die früheren
  Läufe ohne Ausgabe hatten weder Absturzbericht (macOS) noch Fehlerzeile im Godot-Log, nur die
  Kopfzeilen: passt zu einem geschlossenen Fenster, nicht zu einem Absturz. Prüfskripte dafür
  (Exit-Code, Foto, Fehlerzeilen) lagen im Scratchpad.
