# Mac-App und GitHub

## Mac-App bauen

- Mac-App „Car Driving World“ (Teil 6): bauen mit `tools/build_mac_app.sh` → `build/Car Driving
  World.app` (`/build/` ist in .gitignore). Export-Vorlage `export_presets.cfg` („macOS“): Bundle-ID
  `io.github.nicks2d.cardrivingworld`, Version 1.0.0, Architektur „universal“ (die offizielle Vorlage
  hat nur Universal-Programme, „arm64“ bricht ab). Das Skript macht danach mit `lipo -thin arm64`
  eine reine Apple-Silicon-App, setzt CFBundleName/CFBundleDisplayName auf „Car Driving World“
  (Godot nimmt den Projektnamen) und signiert ad-hoc neu (`codesign --sign -`). Filter: ohne Original-GLBs von Verkehr und Tankstelle (es reichen
  die vorbereiteten `prepared/model.res`), ohne `kia_stinger`, `screenshots/`, `docs/` (hat
  `.gdignore`) und `tools/`; `*.icns` kommt mit. Die App enthält die Automodelle (teils NC/ND):
  nur für Nicks Mac, nicht hochladen, kein Release.

## Zwei Varianten (Teil 3, 17.11.)

- Vollversion: `tools/build_mac_app.sh --install` (Vorlage „macOS“, alle 8 Garage-Autos und alle
  Verkehrsmodelle) → `build/Car Driving World.app` (330 MB) und nach `/Applications`. Nur für diesen Mac.
- Download-Version: `tools/build_mac_app.sh --download` (Vorlage „macOS Download“) →
  `build/download/Car Driving World.app` (246 MB) und `build/Car-Driving-World-1.0.0-macOS.zip` (130,6 MB).
  Nur CC-BY-Modelle: BMW M3 E30, M3 GTS E92, M5 F90, M4 CSL, Audi S3 (Verkehr), Tankstelle. Die
  Vorlage schließt die Ordner von M2 (CC BY-NC-ND), M5 G90, SL 65, C 63, LC 500, Accord, Aztek
  (CC BY-NC-SA) und ID. Buzz (CC BY-NC) ganz aus (`res://assets/models/<ordner>/*`).
- Sicherheitsprüfung im Skript: Steht im `.pck` der Download-App ein Pfad `assets/models/<NC-Ordner>/`, bricht es
  ab (Gegenprobe: in der Vollversion findet es `bmw_m2/` 6-mal). Einmal gründlich geprüft (17.11.):
  `--export-pack "macOS Download" x.zip`, jede Datei in `.godot/imported` über die `.import`-Dateien ihrer
  Quelle zugeordnet: nur Daten aus E30, E92, F90, M4 CSL, Audi S3 und Tankstelle. Im Paket bleiben die
  Profile `cars/m2.tres`, `sl65.tres` usw. (nur Fahrwerte und Text, kein Modell; main.tscn braucht sie).
- Im Spiel: Die Garage zeigt nur Autos, deren Modell da ist (`Garage._keep_available_cars`, Marke ohne Auto
  verschwindet; fehlen alle, bleiben alle ausgegraut wie bisher). Verkehr ohne Modell fährt mit den gebauten
  Ersatzformen (`Traffic._model` → null). Garage > Credits nennt nur vorhandene Modelle (Garage, Verkehr über
  `Traffic.TYPES[...]["credit"]`, Tankstelle `RoadNetwork.STATION_CREDIT`), dazu Schrift, Texturen, Engine.
- Beigelegt: `tools/download/CREDITS.txt` (Credits aller enthaltenen Modelle, Texturen, Inter, Godot-MIT-Text),
  `LICENSE.txt` und `Inter-LICENSE.txt` im App-Paket (`Contents/Resources/`) und im ZIP, dazu
  `tools/download/README.txt` (Installation, nicht notarisiert: Rechtsklick > Öffnen bzw. „Trotzdem öffnen“).
  ZIP mit `ditto -c -k --norsrc --noextattr` (sonst „._“-Dateien); nach dem Entpacken prüft
  `codesign --verify --deep --strict` die Signatur: OK.
- Getestet (17.11.): `tools/test.sh --app` (Vollversion) und `tools/test.sh --app="build/download/Car Driving
  World.app"`: beide OK. Fotos `screenshots/apps/` (nicht im Repo).
- Erster Start einer neu gebauten App: ~70 s bis die Welt da ist (Godot übersetzt alle Shader für die neue
  App, der Ladebildschirm zeigt das an), ab dem zweiten Start 4–5 s.
- Export für arm64 verlangt `rendering/textures/vram_compression/import_etc2_astc=true` (Texturen
  zusätzlich als ASTC; die App nimmt ASTC, der Editor weiter S3TC/BPTC). Export-Vorlagen 4.7.2:
  nur `macos.zip` + `version.txt` in `~/Library/Application Support/Godot/export_templates/
  4.7.2.stable/` (aus dem offiziellen .tpz).
- Logo (`assets/icon/`): `icon.svg` (Lichtspur bei Nacht, selbst gezeichnet), `icon.png` (1024 px,
  Fenster-/Dock-Icon `application/config/icon`), `icon.icns` (mit `iconutil` aus 16–1024 px, für
  Export und `config/macos_native_icon`), `splash.png` (1600 × 900, Startbildschirm, Hintergrund
  #050B1A). Entwürfe und Generator lagen im Scratchpad (Serpentine im Sonnenuntergang, Lichtspur,
  Endlos-Schleife).
- Name: Der Projektname bleibt „Endlose Welt“, denn danach heißt der Speicherordner
  (`~/Library/Application Support/Godot/app_userdata/Endlose Welt`): Editor und App teilen sich so
  Einstellungen, Karte, Orte, Aussichtspunkte und Fotos. Der Fenstertitel kommt aus
  `Game.APP_TITLE` („Car Driving World“).
- Exportierte Projekte: `DirAccess.get_files_at("res://…")` sieht dort nur die umgewandelten
  Dateien. Deshalb sucht `CarModel.model_path` die .glb mit `ResourceLoader.list_directory`.

## Speicherdateien und Spielstand (Teil 3, 18.11.)

- Alle Speicherdateien über `scripts/save_files.gd` (`SaveFiles`): einstellungen.cfg (Einstellungen, Tasten,
  Garage, Kennzeichen, Prüfstand-Läufe, Rennen, Wetter/Jahreszeit/Mondalter, „Was ist neu“), orte.cfg,
  aussichtspunkte.cfg, spielstand.cfg, Ordner karte/ und fotos/ (je version.cfg). Jede .cfg hat `[datei] version`
  (`SaveFiles.VERSIONS`); Dateien aus 1.0 ohne Nummer gelten als Version 1 und werden beim ersten Lesen
  umgewandelt (vorher Kopie nach `sicherung-v1/`). 1 → 2: `[spiel] chill_zeit` heißt `autopilot_zeit`, sonst nur die
  Nummer. Neue Version einer Datei: Nummer in `VERSIONS` erhöhen und `_migrate` ergänzen.
- Kaputte Dateien (lassen sich nicht lesen): werden zu `NAME.kaputt-DATUM` umbenannt, das Spiel fängt mit einer
  neuen an und zeigt nach dem Laden eine Meldung („Speicherdatei ersetzt“). Kaputte Bilder (Karte, Fotos) kommen
  nach `kaputt/` im jeweiligen Ordner. Geschrieben wird erst in `NAME.neu`, die dann die alte ersetzt.
- Spielstand (`scripts/save_game.gd`, `SaveGame`): Position, Blickrichtung, Auto, Lack, Uhrzeit, Mondalter (Tag im
  Spiel), Wetter (Modus und aktuelles), Jahreszeit. Gespeichert beim Schließen des Fensters / Cmd+Q
  (`NOTIFICATION_WM_CLOSE_REQUEST`), bei „Spiel beenden“ und alle 3 Minuten (`autosave_minutes`), nur wenn die Welt
  geladen ist. Beim Start: Startpunkt = gespeicherte Stelle, liegt die nächste Straße höchstens 12 m davon
  (`Game.resume_road_distance`), steht das Auto genau dort, sonst an der nächsten sicheren Stelle auf der Straße.
  Pausemenü „Am Startpunkt neu beginnen“ (zweiter Klick bestätigt): Position vergessen, Sprung nach (0, 0).
- Tests: Testläufe mit Argumenten lesen und schreiben die echten Dateien nicht (`SaveFiles.can_save`, nur
  `--quitafter` zählt als normaler Start). `--savedir=ORDNER` nimmt einen eigenen Ordner, dort wird ganz normal
  gelesen und gespeichert; `--autosave=S` speichert schon nach S Sekunden. Geprüft (18.11.): Spielstand im
  Prüf-Ordner gespeichert (Dorf, 21:30, Regen, Herbst, E92) und nach Neustart ohne `--pos` genau dort weiter;
  Kopie der echten 1.0-Dateien umgewandelt (Inhalt bis auf Nummer und `autopilot_zeit` gleich, Sicherung da);
  kaputte einstellungen.cfg, orte.cfg, spielstand.cfg und ein kaputtes Kartenbild: beiseitegelegt, kein Absturz.
- Ordner „Eigene Autos“ (19.11.) im Spieldaten-Ordner: GLB-Dateien der Spieler, darin `.cache/` mit Erkennung,
  Fahrwerten und dem gespeicherten Modell je Auto (`docs/autos.md`). Die Download-App lädt sie genauso
  (geprüft mit `--savedir`: erstes Erkennen und Laden aus dem Zwischenspeicher).
  Nach `tools/test.sh` waren die echten Dateien unverändert (Prüfsummen).

## Welten (Neue Welt, 27.11.)

- Pausemenü > „Neue Welt“: Seed würfeln oder eingeben (`seed_picker.gd`, zehn Ziffern; Tastatur, Maus, Controller:
  ←/→ Stelle, ↑/↓ ändern), „Diese Welt laden“, „Zurück zur Standard-Welt“. Unter „Spiel angehalten“ steht die
  aktuelle Welt. Erlaubt 0 bis 2 147 483 647.
- `Game.switch_world`: Spielstand der alten Welt sichern, Seed in `einstellungen.cfg` [welt] seed (Version 4),
  `SaveFiles.set_world`, Szene neu laden (Ladebildschirm). Eine neue Welt startet am Startpunkt (0, 0), eine schon
  besuchte bei ihrem Spielstand. Beim Programmstart bestimmt `SaveFiles._init_world` die Welt (vor allen Knoten,
  die Dateien lesen): `--seed=N`, sonst die zuletzt gespielte, in Testläufen ohne `--savedir` 1337.
- Fortschritt je Welt: Welt 1337 nutzt die Dateien wie bisher (nichts umgezogen), andere in `welten/SEED/`
  (`SaveFiles.WORLD_FILES`: spielstand.cfg, orte.cfg, aussichtspunkte.cfg, karte/). Einstellungen, Fotos,
  Kennzeichen, Prüfstand-Läufe und Rennen in den gemeinsamen Dateien.
- `WorldGen.use_seed`: Die WorldGen-Ressource überlebt das Neuladen der Szene, deshalb Seed setzen, Rauschen neu
  und Zwischenspeicher (Seen, Stauseen, Wasserfälle) leeren. Zufall, der nicht über `hash_cell` lief (Verkehr,
  Kamine, Raststätten-Ausstattung, Steinschlagnetze, Blütenblätter, Kartennebel), geht jetzt über
  `WorldGen.world_mix(wert, seed)` = wert + (seed − 1337) × 2654435761: in der Welt 1337 bleibt alles wie vorher.
  Nur Laufzeit-Zufall bleibt frei (Wetterwechsel, KI-Reaktionen, Sternschnuppen, Ladetipps, Autopilot-Wahl).
- Tests: `--seed=N` (Fotos, Testlauf, Welt-Prüfer), `--pause=7` (Fenster), `--switchworld=N --savedir=…` (Wechsel
  im laufenden Spiel; danach neu geladen in 5 s, nur eine Warnung über 5 übrig gebliebene Objekte beim Beenden).

## Version und Changelog

- Versionsnummer an zwei Stellen gleich halten: `project.godot` → `application/config/version` (Pausemenü,
  „Was ist neu“, `WhatsNew.version()`) und `export_presets.cfg` → `application/short_version` und
  `application/version` (Finder > Informationen, „Über Car Driving World“). Stand: 1.2.0 (01.12.2026, Tag und Release
  03.12.; 1.1.0 hat keinen eigenen Tag und kein eigenes Release).
- `CHANGELOG.md` im Projektordner: neueste Version oben, Abschnitte `## 1.0.0 – Datum` mit `### Neu` /
  `### Verbessert` und Punkten (`- **Fett** Text`, Fortsetzung eingerückt). Kommt per `include_filter` mit in
  die App (ist keine Godot-Ressource). Neue Version: Nummer an beiden Stellen erhöhen, Abschnitt oben
  anlegen, Git-Tag `vX.Y.Z`.
- Git-Tags `v1.0.0` (17.11.2026) und `v1.2.0` (03.12.2026), Releases siehe unten.
- Changelog-Stolperfalle: Jede Version braucht ihre `## X.Y.Z – Datum`-Zeile; fehlt sie (wie bis 26.11. bei 1.0.0),
  zeigt „Was ist neu“ die Punkte der älteren Version mit an. Prüfen: `--whatsnew --shot=NAME`.
- Build 1.1.0 (26.11.): volle App 345 MB, Download-App 245 MB, ZIP `build/Car-Driving-World-1.1.0-macOS.zip`
  129 MB (Modelle nur M3 GTS, M4 CSL, M5 F90, E30, Raststätte, Verkehr). Testlauf mit beiden Apps OK; erster
  Start einer neuen App 19–20 s (macOS übersetzt die Grafik), danach 3,2–3,6 s (`tools/start_check.sh 3 --app`).
- Build 1.2.0 (01.12.): volle App 383 MB (fünf neue Autos), Download-App 259 MB, ZIP
  `build/Car-Driving-World-1.2.0-macOS.zip` 140 MB. Im Download-Paket (geprüft mit `strings` auf die .pck): E92, M2 G87
  (einziges neues Modell, CC-BY), M4 CSL, M5 F90, E30, Raststätte, Verkehr (Audi S3); keine Porsche, kein E46.
  Testlauf `tools/test.sh --app` und `--app="build/download/Car Driving World.app"` beide OK; Start danach 1,7–4,0 s,
  Median 3,3 s, 0 Hänger (`tools/start_check.sh 3 --app`).
- Neu gebaut 03.12. (Verdeck von C auf I, weil C schon Lackfarbe war): volle App 392 MB, Download-App 259 MB, ZIP
  140,7 MB, Download-Paket wie oben. `tools/test.sh --app` OK; Download-App im ersten Lauf einmal „Jolt Physics job
  system exceeded the maximum number of jobs“ ganz am Anfang des Logs (vor der Godot-Zeile), zweiter Lauf OK.

## Release auf GitHub (Teil 4, 17.11.)

- Release v1.0.0: https://github.com/nicks2d/Car-Driving-World/releases/tag/v1.0.0 mit
  `Car-Driving-World-1.0.0-macOS.zip` (Download-Version, 130,6 MB) und dem 1.0.0-Abschnitt aus CHANGELOG.md als
  Beschreibung: `gh release create v1.0.0 build/Car-Driving-World-1.0.0-macOS.zip --title "Car Driving World 1.0.0"
  --notes-file <Abschnitt>`.
- Vorher geprüft: keine Modelldateien im Repo und in keinem neuen Commit (`git log origin/main..main --name-only`),
  keine privaten Daten in den Diffs (E-Mail, Pfade), alle Commits mit `Nick Aldinger
  <279333490+nicks2d@users.noreply.github.com>` (wie `git config` im Spielordner). Der Tag `v1.0.0` zeigt auf
  den README-Commit (nach Teil 2 gesetzt, vor dem Push auf den Stand der gebauten App umgesetzt).
- Release v1.2.0 (03.12.2026): https://github.com/nicks2d/Car-Driving-World/releases/tag/v1.2.0 mit
  `Car-Driving-World-1.2.0-macOS.zip` (Download-Version, 140,7 MB, SHA-256 nach dem Hochladen gleich wie lokal).
  Beschreibung: Abschnitte 1.2.0 und 1.1.0 aus CHANGELOG.md (1.1.0 war nie einzeln veröffentlicht), Link auf
  CHANGELOG.en.md, Download-Hinweise. Tag `v1.2.0` (annotiert) zeigt auf den README-Commit 62d5eba; die ZIP ist vom
  selben Stand gebaut (Verdeck auf I). Vorher dieselben Prüfungen wie bei 1.0.0 (28 Commits, alle mit der
  noreply-Adresse, keine Modelle, keine privaten Daten). README auf 1.2: dreizehn Autos (fünf im Download),
  Porsche in Credits und Markenhinweis, neue Funktionen aus 1.1 und 1.2, Taste I für das Verdeck.
- README: Download-Abschnitt (nicht notarisiert: Rechtsklick > Öffnen bzw. Datenschutz & Sicherheit >
  „Trotzdem öffnen“), neue Funktionen, Foto `docs/screenshots/cockpit.jpg` (M4 CSL, `--traffic=0`).

## Messungen und Bekanntes

- Gemessen (12.11., Akku 60 %, Mac warm, `--bench=30 --highway --full --quality=hoch`, 2940 × 1912,
  abwechselnd): Editor 62,4 / 64,6 FPS (1%-Low 43,7 / 42,6), App 60,5 / 59,9 FPS (40,9 / 37,8).
  Die App ist ~5 % langsamer, vermutlich wegen ASTC statt S3TC/BPTC. App starten mit Argumenten:
  `"/Applications/Car Driving World.app/Contents/MacOS/Endlose Welt" -- --bench=30 …`.
- Spielstände nach App-Start und Tests verglichen (Sicherung vorher): unverändert, die App schreibt
  ihr Protokoll in denselben Ordner (`logs/godot.log`). `--quitafter=S` startet das Spiel ganz
  normal (Garage, Spielstände) und beendet es nach S Sekunden sauber (zum Prüfen von Start/Ende).
- Bekannt: Nur die exportierte App meldet beim Beenden „1 shaders of type ParticlesShaderRD were
  never freed“ und einen nicht freigegebenen Shader. Harmlos (passiert erst beim Schließen). Im
  Editor nicht, in einem leeren Testprojekt mit Partikeln auch nicht; Regen-Partikel waren es
  nicht. Ursache noch offen.

## README-Bilder

- README-Bilder (`docs/screenshots/*.jpg`, 1280 × 720, JPG 86 %): nur CC-BY-Modelle (E30, E92, F90,
  M4 CSL, Audi S3, Tankstelle), also immer `--car=e92|m4csl|f90|e30` (ohne `--car` fährt im Test der
  M2!) und `--traffic=0` bzw. `--boxcars` (Raststätte: geparkte Autos als Kästen). `docs/` hat eine
  `.gdignore` (Godot importiert die Bilder nicht). Neue Bilder: garage, dam, waterfall, bridge
  (Hängebrücke `--pos=-10183,-9442 --cam=-10183,-10100,30 --lookat=-10183,-9442,35`), bath, moon,
  dyno, rest-area, village (Buchhof nachts `--pos=-660,459 --heading=103 --time=22`), explorer-map
  (`--bench=60 --highway --map`), autopilot (`--bench=62 --autopilot --car=m4csl --pos=2400,4180`).

## Autos unsichtbar in der App (behoben 13.11., Teil 7)

- Befund: In der exportierten App waren Garage-Autos unsichtbar (nur das Kennzeichen schwebte über
  der Straße), Log ohne Fehler. `--meshcheck` (Spielerauto, Verkehrsmodell, Tankstelle zählen) zeigte:
  Modell geladen, 96 sichtbare Meshes statt 67 im Editor, und die Listen `wheel_parts`, `caliper_parts`,
  `hidden_parts` des Profils waren leer (Editor: „wms13p*“ usw.).
- Ursache: Godots Umwandlung der Text-Ressourcen (`.tres`) in Binärdateien beim Export
  (`editor/export/convert_text_resources_to_binary`, Standard an) verliert die `PackedStringArray`-Werte
  der Autoprofile. Ohne Rad-Muster findet `CarModel._build` keine Räder, der Radstand des Modells ist 0,
  `_fit` skaliert mit unendlich → Auto unsichtbar. (Die Vorbelegung `= []` statt `PackedStringArray()`
  war es nicht, getestet; die steht jetzt trotzdem sauber da.)
- Lösung: `editor/export/convert_text_resources_to_binary=false` in project.godot. Danach in der App
  wie im Editor 67 Meshes, Fotos aus der App: M4 CSL, Garage (SL 65), Audi S3 im Verkehr, Raststätte mit
  Tankstelle. Verkehr und Tankstelle (vorbereitete `.res`, schon binär) waren nicht betroffen.
- `CarModel` meldet jetzt eine Warnung, wenn ein Modell nicht geladen werden kann (vorher still
  der Platzhalter).
- Testen gegen die App: `tools/test.sh --app` (OK), Fotos aus der App landen in `user://screenshots`
  (`~/Library/Application Support/Godot/app_userdata/Endlose Welt/screenshots`), z. B.
  `"/Applications/Car Driving World.app/Contents/MacOS/Endlose Welt" --always-on-top -- --shot=NAME
  --meshcheck --car=m2`.
- Hinweis zur Messung vom 12.11. („App ~5 % langsamer“): Damals fehlten in der App die Automodelle
  (unsichtbar), der Vergleich war also nicht fair.
