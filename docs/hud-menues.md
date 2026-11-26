# HUD, Menüs, Garage, Karte, Fotomodus, Autopilot

## Tasten

- Tasten: WASD fahren, Leertaste Handbremse, R Reset (aufrichten bzw. zurück auf die Straße, 3 s Sperre), T Zeitraffer, F3 FPS,
  C Lackfarbe, K Aufkleber, L Licht, G Garage (← → Auto, C Lack, Enter losfahren, Esc zurück),
  M große Karte (Linksklick Ziel, Rechtsklick
  Ziel löschen, Mausrad zoomen, ziehen verschiebt), F5 Wetter (Automatisch → Klar → Bewölkt →
  Regen → Gewitter → Nebel → Schnee), J Jahreszeit, P Fotomodus (Maus ziehen schwenkt,
  W A S D / R F bewegen, Mausrad Zoom, 1–4 Filter, ↑ ↓ Belichtung, ← → Tageszeit,
  G Schärfe aufs Auto, Leertaste Foto, O Foto-Ordner, P/Esc zurück), Q Blinker links,
  E Blinker rechts (noch mal = aus), X Warnblinker, H Hupe, F Lichthupe, N Tempomat an/aus,
  + / − Wunschtempo (gedrückt halten: 10er-Schritte), B Abstandsstufe, V Fenster auf/zu, C Verdeck (nur Boxster, bis 50 km/h),
  Tab Kamera (Verfolger → Cockpit → Ego, siehe `autos.md`), U 2WD (nur M5, im Stand),
  Rücktaste halten = zurückspulen (bis 10 s),
  Esc Pausemenü (dort Einstellungen; alle Tasten außer Esc lassen sich unter Steuerung neu belegen).

## HUD und Glas

- HUD und Menüs (Entwurf „Glas“, `screenshots/design_*.png`): gemeinsamer Stil in `ui_style.gd`
  (Farben, Akzentfarbe, Schrift Inter mit gleich breiten Ziffern über OpenType „tnum“), Symbole
  werden gezeichnet (`ui_icons.gd`, keine Bilddateien). Grundgröße 1600 × 900, Stretch
  „canvas_items“ skaliert alles mit dem Fenster (Fenster startet mit 1280 × 720). Teile:
  `speedometer.gd`, `minimap.gd`, `nav_banner.gd`, `status_chips.gd`, `toasts.gd` (Meldungen
  von überall: `Toasts.post(get_tree(), Symbol, Titel, Text, Taste, Tastentext)`).
- Glas (`glass_panel.gd`): Echte Unschärfe (`glass.gdshader`, Bildschirmtextur) kostet auf dem
  Mac ~1,7 ms pro Bild, egal wie viele Panels: Godot muss dafür das Zeichnen unterbrechen
  (gemessen abwechselnd, 1280×720-Fenster: ohne HUD 134,7 FPS, mit unscharfem HUD ~110).
  Deshalb nur, wo das Spiel pausiert (Garage, große Karte, Fotomodus). Das HUD beim Fahren ist
  nur getönt (`glass_tint.gdshader`, Deckkraft 0,64) und kostet praktisch nichts. Umschalten:
  `blur` am GlassPanel. Mipmaps der Bildschirmtextur waren noch teurer; BackBufferCopy mit
  Ausschnitt lieferte in dieser Anordnung nur Schwarz.
- Testen: `--nohud` blendet das HUD aus, `--hide=Minimap,Speedometer` einzelne Teile. Messungen
  streuen stark mit der Temperatur des Macs: immer abwechselnd mit/ohne messen.
- Meldungen (Toasts) stapeln sich ohne Überlappung: Eine neue startet eine Reihe über der obersten und
  gleitet an Platz 1, ältere werden mit nach unten geschoben (jede liegt immer mindestens 68 + 12 px
  unter der darüber). Mehr als 3 auf einmal: die ältesten blenden aus (0,3 s), statt zu verschwinden.

## Ladebildschirm

- `loading_screen.gd` (Knoten Loading/LoadingScreen, Ebene 40): Bilder aus `assets/loading/` (Fotos ohne HUD,
  nur CC-BY-Autos, kein Verkehr: `--nohud --traffic=0 --wait=4` plus autobahn `--car=e92 --highway --season=autumn
  --time=16.5`, dorf `--car=e30 --pos=-660,459 --heading=103 --time=22`, regen `--car=f90 --weather=rain --time=17
  --pos=2400,4180`, winter `--car=m4csl --season=winter --time=11 --pos=-3634,-2690`, polarlicht `--car=e92
  --season=winter --time=23 --heading=180 --aurora`, bruecke `--car=m4csl --pos=-10183,-9442 --cam=-10183,-10100,30
  --lookat=-10183,-9442,35`, abend `--car=e30 --time=19.2 --pos=3783,-3219`, herbst `--car=m4csl --season=autumn
  --time=10 --pos=-13762,-9799`, tunnel `--car=e92 --pos=-4145,4246`; `--nohud` blendet auch Meldungen aus) wechseln alle 5 s mit 1,2 s Überblendung und langsamem Zoom
  (1,0 → 1,08), unten Titel, ein Tipp alle 4,5 s (15 Tipps, Tasten mit der aktuellen Belegung über
  `GameSettings.action_key`) und ein Fortschrittsbalken mit Prozent und Status.
- Ladestand (`game.gd` → `_update_loading`): 40 % Straßen rund um den Start
  (`RoadNetwork.area_progress`, je Abschnitt nach Stand: berechnet 35 %, geprüft 70 %, Mesh 100 %,
  verworfene zählen als fertig), 45 % Gelände-Kacheln mit Kollision am Auto
  (`TerrainManager.area_progress`), 15 % Fernsicht (Horizont-Ring). Status „Auto wird geladen …“, solange
  das Modell noch lädt. Der Balken zählt nie rückwärts und gleitet weich nach. Am Ende blendet der
  Bildschirm in 0,5 s aus (in Testläufen sofort weg, damit Fotos nichts davon zeigen).
- Testen: `--loadshot=S` speichert S Sekunden nach dem Start `laden.png` (falls noch geladen wird).

## Animationen

- `ui_fade.gd` (`UiFade.set_shown(ebene, an)`): Pausemenü, Garage, große Karte, Fotomodus und HUD blenden
  in 0,18 s ein und 0,22 s aus (Deckkraft der obersten Flächen der Ebene, Tween läuft auch bei
  angehaltenem Spiel). `is_open` wechselt sofort, nur das Bild läuft nach; beim Ausblenden fängt eine
  unsichtbare Fläche die Klicks ab und der Tastatur-Fokus wird losgelassen. Gegenrichtung mitten in der
  Animation geht vom aktuellen Stand weiter. Reiter in den Einstellungen und der Wechsel Pause ↔
  Einstellungen blenden weich ein (`UiFade.swap_in`).
- Achtung: Im Tween keine Lambdas, die den Tween selbst festhalten (Kreis → „ObjectDB instances leaked“).
- Testen: `--midfade=S` öffnet das Menü (`--pause`, `--map`, `--garage`, `--photo`) erst S Sekunden vor
  dem Foto, z. B. `--pause=0 --midfade=0.08` für ein Foto mitten in der Animation.

## Was ist neu

- `whats_new.gd` (Knoten WhatsNew, Ebene 36, über der Garage): zeigt den Abschnitt der aktuellen Version aus
  `CHANGELOG.md` (einfaches Markdown → BBCode: Überschriften in Akzentfarbe, Punkte, Fett). Erscheint einmal
  pro Version beim Start nach dem Laden (auch beim allerersten Start) über der Garage, nie in Testläufen
  (nichts, was mit Argumenten oder ohne Bildschirm startet: Welt-Prüfer, `--quitafter` usw.);
  gemerkt in `user://einstellungen.cfg` ([info] version_gesehen). Esc oder Enter schließt (in `_input`, also
  vor der Garage darunter).
- Pausemenü unten rechts: „Version 1.1.0 · Was ist neu?“ öffnet das Fenster jederzeit wieder.
- Testen: `--whatsnew` (Foto mit dem Fenster, speichert nichts).

## Tastenhilfe

- `key_hints.gd` (Knoten Messages/KeyHints, unten Mitte, läuft auch bei angehaltenem Spiel): Glas-Leiste
  mit Tastenkästchen, Tasten immer in der aktuellen Belegung.
  - Auto steht 1,5 s: G Garage · P Foto · M Karte · Tab Kamera
  - Raststätte (Parkplatz, Teil 0 der Rastanlage, unter 12 km/h): Auto wechseln, T halten (Zeit vergeht),
    Foto
  - Aussichtspunkt (Parkbucht im Umkreis von 25 m, unter 12 km/h): Fotomodus, Karte
  - Prüfstand: Enter Messlauf starten (neu: Enter startet den Lauf), Esc zurück zur Garage
- Ein Hinweis bleibt 12 s, dann blendet er aus, bis sich die Lage ändert. Aus bei offenen Menüs,
  Autopilot, Zurückspulen und ausgeblendetem HUD (sofort geprüft), der Ort alle 0,25 s.
- Abschaltbar: Einstellungen > Spiel > Tastenhilfe (`spiel/tastenhilfe`). In Testläufen aus, außer mit
  `--hints` (erst beim Zeichnen gefragt: DebugTools liest die Argumente nach diesem Knoten ein).

## Garage

- Garage (`garage.gd`, Taste G, beim Start): eigene 3D-Welt (SubViewport) mit Boden,
  Licht ohne Glanzpunkte (sonst Flecken im Boden), SSR nur dort. Spiel pausiert, Gelände,
  Straßen, Wasser, Gras und Horizont laufen mit `process_mode = Always` weiter (die Welt lädt
  im Hintergrund). Auto und Farbe: `user://einstellungen.cfg`. Tests (`--shot`, `--bench`,
  `--car=ID`) öffnen keine Garage und fahren das angegebene bzw. erste Auto.
- Garage: pausiert das Spiel und zeigt das echte Auto in der Welt (Kamera kreist, Maus ziehen
  dreht), öffnet beim Start erst, wenn die Welt geladen ist. Autowechsel sofort am echten Auto
  (Räder dabei in Ruhelage setzen, sonst stehen sie dort, wo die Physik sie beim Laden
  hingestellt hat). Welt-Umschalter ändern Uhrzeit (`DayNight.set_time`), Wetter und Jahreszeit
  sofort. Gespeichert: Auto, Lack, HUD-Farbe (`hud/akzent`), Sportauspuff (`auto/sportauspuff`).
- Nur vorhandene Autos: Autos ohne Modell (Download-Version) stehen gar nicht in der Garage, eine Marke ohne
  Auto verschwindet. Fehlen alle Modelle (frisch von GitHub), bleiben alle ausgegraut („Modell fehlt“).
  Credits (Knopf unten) nennen nur Modelle, die wirklich da sind, auch Verkehr und Tankstelle (siehe `mac-app.md`).

## Karte und Navi

- Karte und Navi: `map_tiles.gd` rechnet das Kartenbild (Höhenfarbe, Schattierung, Wald,
  Wasser) in Kacheln à 128 px im Hintergrund (Stufen 4/16/64 m pro Pixel, max. 400 gemerkt).
  `map_view.gd` zeichnet darüber Straßen, Route, Ziel, Auto in Weltkoordinaten (eine
  Transform, Straßenlinien pro Abschnitt einmal gemerkt). Minimap unten links (dreht mit,
  Zoom 1,3–4 m/px nach Tempo, runde Maske über `clip_children`), große Karte mit M.
  Navi (`navigation.gd`): A* über den Orts-Graphen (Orte/Verbindungen stehen ohne Wegsuche
  fest); berechnete Abschnitte mit echter Länge, unbekannte mit Luftlinie × 1,35, weggefallene
  (`RoadNetwork._missing`, bleibt gemerkt) gar nicht. Ziel rastet auf eine fertige Straße
  (bis 80 m) oder auf den nächsten Ort mit Verbindung ein (sonst unerreichbar: Orte, deren
  Straßen alle zu steil sind). Suche höchstens doppelte Luftlinie + 5 km. Jede Sekunde:
  weggefallen → neu planen, neu berechnet → Linie verfeinern; > 40 m daneben für 3 s → neu.
  14 km Route: ~25 ms. Geschätzte Teile der Route gestrichelt.

## Routenvorschläge (27.11.)

- Karte (M), rechts „Routenvorschläge“ (`route_planner.gd`, `RoutePlanner`): beim Öffnen (wenn das Auto 600 m weiter
  ist) neu berechnet. Hauptthread sammelt die Orte im Umkreis von 12 Ortszellen (14 km, 90 je Bild; Verbindungen wie
  das Navi: ohne schon weggefallene), dann rechnet ein Auftrag im WorkerThreadPool: Merkmale je Verbindung aus der
  Welt-Formel (Aussichtspunkt `Viewpoints.has_spot`, Staumauer, Seen im Umkreis von 500 m (je See einmal gezählt),
  Pass = Luftlinie steigt 120–300 m über beide Orte, Tunnel geschätzt ab 300 m), Rundkurse Start → A → B → Start
  (Dijkstra, Gewicht Länge / (1 + 0,6 × Bonus), Wiederholungen ×4), 18–70 km, Ziel 40 km. Themen Panoramarunde,
  Seenrunde, Dörfertour (jeder Ort ist ein Dorf; größere als Stationen), Tunneltour, dazu Autobahn-Etappe (nächste
  Anschlussstelle bis 6 km, Ausfahrt 18–40 km weiter auf derselben Autobahn) und abends „Zum Sonnenuntergang“
  (Aussichtspunkt mit tieferem Gelände 2 km westlich, vor Sonnenuntergang erreichbar: Restzeit × 25 s je Spielstunde
  × 65 km/h – bei 10-Minuten-Tagen nur ein paar Hundert Meter, deshalb selten). Alles aus Seed und Startzelle.
- Liste: Titel, Rundkurs/Strecke, Länge, ca. Minuten (65 bzw. 125 km/h), Merkmale („2 Pässe · 1 Talsperre ·
  ca. 2 Tunnel · höchster Punkt ca. 590 m“). Maus darüber bzw. Controller-Fokus (Y springt in die Liste) zeigt die
  Strecke gestrichelt (`MapView.preview`); Klick/A startet `Navigation.start_tour`.
- Navi: Stationen nacheinander (Etappen plant das Navi wie bisher über echte Straßen, bei weggefallenen Abschnitten
  neu), Meldung und Ansage „Station erreicht. Weiter zu …“, im Banner „Noch 3,9 km bis Aussichtspunkt bei …“ (wenn
  die nächste Abbiegung über 120 m entfernt ist), am Ende „Route geschafft: … · 45,8 km in 41:10 min · Ø 67 km/h“.
  Ein eigenes Ziel (Klick) beendet die Tour.
- Tests: `--map --tour=N` (Vorschau N in der Karte), `--tour=N` (Tour starten), `--tour=N --tourfinish`
  (Zusammenfassung); das Foto wartet, bis die Tour steht. Stolperfalle: Der Planer muss dieselben Verbindungen nehmen
  wie das Navi (`RoadNetwork._missing` auslassen), sonst „Keine Route gefunden“.

## Entdecker-Karte und Sammlungen

- Entdecker-Karte (`exploration.gd`, `Exploration`, Knoten „Exploration“): Gesehenes in Kacheln à
  2048 m (256 × 256 Pixel, 8 m pro Pixel, LA8: Helligkeit = Wolkenmuster, Deckkraft = Nebel),
  gespeichert als PNG in `user://karte/X_Z.png` (alle 20 s und beim Beenden). Aufgedeckt: 300 m um
  das Auto (alle 0,5 s, wenn > 20 m weiter), weich auslaufend; an Aussichtspunkten und Raststätten
  mit Aussicht (einmal pro Spielstart, auch schon entdeckte) ein Fächer ±55° bis 2,5 km in
  Blickrichtung, aber nur, was man sieht: 111 Sichtstrahlen (1°) mit Prüfpunkten alle 20 m übers
  Gelände (steilster Winkel bisher, knapp darunter halb), dazwischen bilinear überblendet. Alles im
  WorkerThreadPool, ein Auftrag nach dem anderen (der Hauptthread liest nur, `_mutex`).
- Karte (`map_view.gd`, `_draw_fog`): Nebel nach den Straßen, vor Route, Ziel und Symbolen
  (Farbe `fog_color`, Deckkraft 0,985, Wolkenmuster aus nahtlosem FastNoiseLite, für jede Kachel
  gleich). Unbekannte Kacheln teilen sich eine Textur. Raststätten, Talsperren- und Brückennamen
  unter dem Nebel werden nicht gezeichnet, die „?“ der Aussichtspunkte schon (als Anreiz).
  Navi und Route gehen wie vorher. Einstellungen > Spiel „Entdecker-Karte“ (`[spiel] entdecker`).
- Orte-Sammlung: näher als 170 m an einem Ort (`RoadNetwork.node_at`, 3 × 3 Zellen um das Auto)
  = besucht, beim ersten Mal Meldung „Neuer Ort: …, N Orte besucht“. `user://orte.cfg` (Name, Zeit,
  Lage, Foto). Ein Foto im Fotomodus bekommt der nächste besuchte Ort bis 300 m. Garage >
  Sammlung hat jetzt zwei Reiter: Orte und Aussichtspunkte (`Viewpoints.collection_row`,
  Vorschaubilder gemerkt in `Viewpoints.thumbnail`). Testläufe laden und speichern nichts.
- Testen: `--bench=60 --map` (Karte mit Nebel nach der Fahrt, Foto `bench_ende.png`),
  `--bench=4 --map --pos=433,-861 --heading=57` (Blick vom Aussichtspunkt), `--bench=90
  --collection=0 --pos=-660,459 --heading=103` (Orte-Sammlung nach der Fahrt durch Buchhof und
  Mühlingen), `--collection=1` = Reiter Aussichtspunkte.

## Fotomodus

- Fotomodus (`photo_mode.gd`, Taste P): pausiert, HUD aus, eigene Kamera (max. 30 m vom Auto,
  Strahl Auto→Kamera verhindert Gelände/Wände dazwischen, nicht unter den Boden). Schärfe
  = DOF der Kamera auf die Entfernung zum Auto, Belichtung = `exposure_multiplier`, Filter =
  Bildschirm-Shader (`photo_filter.gdshader`). Foto ohne Bedienfeld und Meldungen nach
  `user://fotos/foto_DATUM_ZEIT.png`; die Tageszeit wird beim Verlassen zurückgestellt.
- Testen: `--photo --filter=1` macht das Foto im Fotomodus, `--map` mit großer Karte. Beide
  halten das Spiel an, dann läuft DebugTools mit `PROCESS_MODE_ALWAYS` weiter.
  Aussichtspunkt am Start: `--pos=433,-861 --heading=57` (Aussicht bei Bergmünster).

## Autopilot

- Autopilot (`autopilot.gd`, `Autopilot`, Pausemenü „Autopilot“, bis 1.0 „Chill-Modus“; nicht zu verwechseln mit
  dem Testfahrer der Benchmarks `--bench` in `debug_tools.gd`, der nur zum Messen fährt): übernimmt die normale
  Fahrkamera (`set_physics_process(false)`, dann laufen Regen, Talnebel usw. mit) und gibt ihr
  eigene Kamera-Attribute (leichte Tiefenunschärfe hinter dem Auto). Kein HUD, keine Meldungen,
  schwarze Balken oben/unten (je 8,5 %). Einstellungen alle 10–20 s: „heli“ (26 m hinten seitlich,
  12 m hoch, kreist langsam), „side“ (6 m daneben zur Fahrbahnmitte), „low_front“ (10 m voraus,
  0,35 m hoch, Blick zurück), „bumper“ (Stoßstange, Blick nach vorn), „roadside“ (fest am Rand
  80–140 m voraus, auf dem geradesten Stück, Landstraße auf der tieferen Seite, Autobahn am
  Mittelstreifen; Schnitt, sobald das Auto 45 m vorbei ist). Überblendung: das letzte Bild wird
  festgehalten (`get_image`, ein kurzer Hänger pro Schnitt) und über 1,4 s ausgeblendet.
- Fahren: drückt dieselben Tasten wie ein Spieler (eigener Code, nicht der Testfahrer von `--bench`). Route `RoadNetwork.route_from(…,
  scenic = true, avoid)`: an Kreuzungen Punkte für Aussichtspunkte (Pass/See/Wasserfall mehr),
  Talsperren, Landmarken-Brücken, Tunnel, dazu Zufall; die letzten 16 Abschnitte werden gemieden.
  Auf der Autobahn bleibt er auf der Autobahn (wechselt nicht von selbst auf sie). Landstraße 2 m
  rechts der Mitte, Wunschtempo 95 / Autobahn 150 km/h, Kurven 3 / 4,5 m/s² quer, Bremsen 2,5 m/s²,
  Tempolimits (`SpeedLimits.effective_limit`), Abstand Mindestabstand + 2 s, Autobahn links
  überholen mit Blinker. Im Stand Handbremse statt Bremse (Bremse im Stand = Rückwärtsgang).
  Sackgasse: ausrollen, beim nächsten Schnitt um 180° drehen (unter der Überblendung).
  Festgefahren, gekippt oder > 18 m neben der Route für 4 s: beim Schnitt auf die nächste Straße.
- Beenden: jede Taste, Mausklick, Joypad oder > 40 px Mausbewegung (die ersten 0,8 s nicht, sonst
  beendet ihn der Klick im Menü). Zeitraffer: Einstellungen > Spiel „Autopilot: Zeitraffer“
  (normal / 4-fach / 12-fach, `[spiel] autopilot_zeit`, bis 1.0 `chill_zeit`), teilt `DayNight.day_length_minutes` solange.
- Testen: `--bench=120 --autopilot --benchshot=10,25,40` (Autopilot fährt, Fotos, Ausgabe alle 5 s
  „Autopilot: Einstellung, Tempo, Position“), z. B. Landstraße mit Sackgasse `--pos=-660,459
  --heading=103`, Talsperre `--pos=2400,4180 --heading=86`. Gemessen 150 s ab Buchhof: 96–127 FPS
  (Fenster), Sackgasse bei Mühlingen gewendet, durch Buchhof mit ~50 km/h.

## Pausemenü und Einstellungen

- Pausemenü (Teil 6, `pause_menu.gd`, Esc): Glas mit echter Unschärfe (Spiel pausiert),
  Weiterfahren, Garage, Karte, Fotomodus, Autopilot, Eigene Autos, Einstellungen, Am Startpunkt neu beginnen,
  Spiel beenden (zweiter Klick). „Eigene Autos“ (19.11.) öffnet ein Fenster mit Anleitung, Liste der gefundenen
  Dateien (bereit / lädt / Fehler · Grund), „Ordner öffnen“ und „Neu laden“; Details in `docs/autos.md`.
  Esc öffnet nur, wenn nichts anderes pausiert hat; in den Einstellungen geht Esc zurück.
- Einstellungen (`game_settings.gd`, Knoten „Settings“): Reiter Grafik, Anzeige, Steuerung,
  Audio, Spiel; alles wirkt sofort, gespeichert in `user://einstellungen.cfg` (Abschnitte
  grafik, anzeige, steuerung, tasten, audio, spiel), „Zurücksetzen“ je Reiter. HUD-Farbe und
  Sportauspuff bleiben bei der Garage ([hud]/[auto]), automatisches Wetter = `Weather.mode`.
  Testläufe (Argumente) nehmen die Standardwerte und speichern nichts; `--quality=niedrig|
  mittel|hoch|ultra` wählt die Stufe, `--pause=0..5` macht ein Foto mit Menü (0 = Pause,
  1–5 = Reiter).
- Qualitätsstufen (`GameSettings.PRESETS`): Render-Auflösung 55/65/75/100 %, Sichtweite
  1,3/1,7/2,0/2,6 km, Schatten Niedrig/Mittel/Mittel/Hoch (150/300/300/500 m, Karte
  2048/4096), Vegetation 60/80/100/100 %, Gras Wenig/Normal/Normal/Viel (40/56/56/72 m),
  SSAO aus/aus/an/an, Regen-Spiegelungen aus/an/an/an, Volumennebel nur Ultra, Wolkenschatten
  ab Mittel. Weicht ein Regler ab: „Eigene Einstellung“.
- Wie die Regler wirken: Sichtweite = `TerrainManager.set_detail` (Kachel-Umkreis, LOD-Grenzen
  ×0,65–1,3, Bäume bis Stufe 1/2/3) und `RoadNetwork.mesh_distance`; Vegetation = Baumabstand
  7 m / √Dichte, geänderte Vegetation baut alle Kacheln nach und nach neu (`_generation`, die
  alten bleiben bis dahin sichtbar, Stamm-Kollision wird erneuert); Gras = `GrassManager.
  set_level` (alle Felder neu); Schatten aus = `DayNight.shadows_allowed`; Wolkenschatten =
  `Weather.cloud_shadows`. Schwere Regler wirken 0,35 s nach dem letzten Ziehen.
- Anzeige: Fenster/Vollbild, Fenstergröße 1280×720 bis 2560×1440 (mittig), V-Sync, FPS-Grenze
  30/60/120/unbegrenzt (`Engine.max_fps`), FPS-Anzeige. Steuerung: Grip-Stufe,
  Lenkempfindlichkeit 50–150 %, 20 Tasten neu belegbar (physische Taste, Name nach Layout über
  `keyboard_get_label_from_physical`, Doppelbelegung wird rot angezeigt, Esc bleibt frei).
- Audio-Busse (`default_bus_layout.tres`): Master, Motor (alle Auto-Geräusche, über den
  Tunnel-Bus mit Hall), Umgebung (Regen, Wind, Donner), Musik (vorbereitet, noch keine Musik).
  Spiel: HUD-Farbe, Sportauspuff, km/h oder mph (Tacho), automatisches Wetter, Tageslänge, Tastenhilfe. (Der
  Schalter „Tacho im Stil des Autos / Glas“ vom 24.11. ist seit 1.2 weg: HUD immer Glas, Kombiinstrument im Stil
  des Autos.)

## Sprache: Deutsch und Englisch (Teil 4, 18.11.)

- Einstellungen > Anzeige > Sprache (`anzeige/sprache`, „de“/„en“). Beim ersten Start nach der Systemsprache
  (`Lang.system_language`), danach gespeichert; „Zurücksetzen“ behält sie. Testläufe sind Deutsch, `--lang=en`
  Englisch.
- Übersetzung über Godot (TranslationServer): `translations/texte.csv`, Spalte 1 der deutsche Text als Schlüssel,
  Spalte „en“ (338 Einträge; Godot macht daraus `texte.en.translation`, eingetragen unter
  `internationalization/locale/translations`). Neue Texte: Zeile in der CSV ergänzen, dann `--import`.
- Regeln im Code (`scripts/lang.gd`): Beschriftungen und Knöpfe übersetzt Godot von selbst (Text = Schlüssel).
  `UiStyle.draw_text`/`text_width` übersetzen gezeichnete Texte (Toasts, HUD, Tastenhilfe, Ladebildschirm).
  Texte mit Zahlen: erst die Vorlage übersetzen, dann einsetzen (`Lang.t("%d PS") % ps`). Zahlen mit
  `Lang.number(wert, stellen)` (1.530 / 4,4 bzw. 1,530 / 4.4). Ganze Sätze statt Wortteile (Navi:
  „links abbiegen“ → „turn left“, nicht „links“ + „abbiegen“). Beim Wechsel: Godot schickt
  `NOTIFICATION_TRANSLATION_CHANGED`; Garage (Credits, Karten), Pausemenü (Versionsknopf, offener Reiter) setzen
  zusammengesetzte Texte neu.
- Die Welt bleibt deutsch: Straßen, Gelände, Wasser, Gras und Horizont haben `auto_translate_mode = DISABLED`
  (game.gd), Ortsnamen, Schilder, Tunnelnamen, Namen von Aussichtspunkten und Talsperren werden nie übersetzt.
- „Was ist neu“ liest auf Englisch `CHANGELOG.en.md` (kommt per `include_filter` mit in die App).
- Lange englische Texte: Segment-Knöpfe in Garage und Einstellungen schneiden mit „…“ ab, statt die Zeile zu
  verbreitern (`clip_text`). Geprüft mit Fotos auf Englisch: Pausemenü, alle Einstellungs-Reiter, Garage, HUD mit
  Navi und Tastenhilfe, Ladebildschirm, Karte, Fotomodus, „What's new“.
- Navi-Sprachansagen (`scripts/nav_voice.gd`, `NavVoice`): Systemstimme (macOS Anna bzw. Samantha, Spaß-Stimmen
  ausgeschlossen) bei 400 m („In 400 Metern links abbiegen“) und 80 m („Jetzt links abbiegen“) und bei der
  Ankunft. Einstellungen > Audio > Navi-Sprachansagen (`audio/navi_stimme`, an). Braucht
  `audio/general/text_to_speech=true`. Lautstärke folgt „Gesamt“ (die Systemstimme läuft nicht über die Busse
  des Spiels). In Testläufen still, außer mit `--tts`.

## Controller (Teil 5, 18.11.)

- `scripts/controller.gd` (Knoten Controller): Xbox, PlayStation, Switch Pro (Art nach `Input.get_joy_name`).
  Standardbelegung (`Controller.DEFAULT_PAD`, Godot zählt nach Lage: unten A/✕, rechts B/○, links X/□, oben Y/△):
  linker Stick lenken (analog), RT/R2 Gas, LT/L2 Bremse (analog), rechter Stick umsehen (`look_*`), A Handbremse,
  B Zurückspulen (halten), X Kamera, Y Auto aufrichten, LB/RB Blinker, L3 Hupe, R3 Lichthupe, Steuerkreuz ↑ Licht,
  ↓ Tempomat, ← → Wunschtempo, View/Share Karte, Menu/Options Pausemenü (Aktion `pause_menu`, auch Esc; B öffnet es
  nicht mehr, weil B beim Fahren Zurückspulen ist). Godot 4 hat für `ui_accept`/`ui_cancel` keine Controller-Knöpfe:
  A und B kommen dazu.
- `Controller.using_pad`: Wer zuletzt bedient hat (Controller oder Tastatur/Maus). Danach richten sich Tastenhilfe
  (runde, bei Xbox farbige Gesichtstasten; Aktionen ohne Knopf wie Garage/Fotomodus → „Menu Menü“), Tipps im
  Ladebildschirm, Kamera-Meldung, Hinweise in Garage, Karte und Fotomodus, und der Fokus-Rahmen der Menüs
  (`UiStyle.menu_theme`, nur sichtbar mit Controller).
- Lenken: Totzone (`steuerung/stick_totzone`, 12 %) als Deadzone der Lenk-Aktionen, Empfindlichkeit
  (`stick_empfindlichkeit`) als Kurve `|x|^(2 − s)` (`Car.stick_curve`).
- Vibration (`scripts/rumble.gd`, im Auto; `steuerung/vibration`): Kollision nach Stärke, Ruck wenn ein Vorderrad die
  Straße verlässt (Bordstein/Fahrbahnrand), leichtes Rumpeln im Gelände, ABS-Rattern bei starkem Bremsen mit
  rutschenden Rädern (ein echtes ABS gibt es nicht), feines Surren am Drehzahlbegrenzer.
- Menüs: Pausemenü und Einstellungen mit Fokus (Steuerkreuz/Stick, A wählt, B zurück, LB/RB Reiter; Schalter,
  Farbfelder, Regler und Segmente fokussierbar). Steuerung > Tasten: rechts die Controller-Belegung, auswählen und
  Knopf, Stick oder Abzug drücken (Menu/Options bricht ab), gespeichert in `[controller]`. Garage: Steuerkreuz Auto
  und Marke, A Losfahren, B zurück, X Lack, Y Tageszeit, LB/RB Wetter, View Jahreszeit. Große Karte: Stick
  verschiebt, LT/RT zoomen, A Ziel am Fadenkreuz, X Ziel löschen. Fotomodus: Sticks bewegen/schwenken, LB/RB
  runter/rauf, LT/RT Zoom, X Filter, Y Schärfe, A Foto, Steuerkreuz Belichtung und Tageszeit.
- Testen ohne Controller: `--padtest=garage|pause|settings|hints` drückt nachgestellte Knöpfe
  (`Input.parse_input_event`), dann Foto. Echte Erkennung (Name, PS-Symbole) und Vibration nur mit Gerät prüfbar.
- Gefunden dabei: Godot nimmt für Sprachen ohne eigene Übersetzung die Rückfall-Sprache „en“, die deutschen Menüs
  wurden dadurch englisch. Jetzt `internationalization/locale/fallback="de"`.

