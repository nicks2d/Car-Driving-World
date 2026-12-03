# Autos: Fahrphysik, Modelle, Licht, Sound, Prüfstand

## Grundlagen der Fahrphysik

- Auto: Heckantrieb (Nicks Wahl), Godots eingebautes `VehicleBody3D`.
- `VehicleBody3D`: Die Nase zeigt nach +Z, `steering` positiv = links.
  `brake` ist ein Impuls pro Physik-Tick (60 Hz), keine Kraft in Newton.
- Godots Standard-Dämpfung (`linear_damp` 0.1) bremst wie Sirup (max. ~100 km/h).
  Beim Auto daher `linear_damp_mode = Replace` mit 0, Luftwiderstand macht `car.gd` selbst.
- Physik-Interpolation ist an. Was dem Auto folgt (Kamera), bewegt sich in
  `_physics_process`, dann bleibt es auch auf 120-Hz-Bildschirmen flüssig.
- Fahrwerte laut Testfahrt (Stand M1, Platzhalter): 0–100 km/h in 5,8 s, Spitze ca. 220 km/h,
  100–0 km/h in 42 m, ca. 1,2 g in Kurven, kippt nicht um.

## BMW M2 und Fahrwerte

- Auto ab M7 = BMW M2 Competition (F87), `car.gd` heißt `Car`: 1575 kg, 50:50 (Schwerpunkt
  in der Mitte zwischen den Achsen), Radstand 2,69 m, Spur 1,59/1,64 m, Radradius 0,33 m.
  S55-Drehmomentkurve (550 Nm ab 2350, 302 kW bis 7000, Begrenzer 7600), 7-Gang-DKG mit
  echten Übersetzungen (Achse 3,462), Schaltpunkte je nach Gas, Kickdown, 0,12 s Schaltpause.
  Traktionsgrenze `max_drive_force` 11 kN (sonst viel zu schnell: Godots Reifenmodell zählt
  Antriebskraft nur halb gegen den Seitenhalt). Deshalb nachgebildet: Vollgas in schnellen
  Kurven kostet hinten bis 12 % Grip (`power_oversteer`, quadratisch mit dem Gas), eine
  Fahrhilfe nimmt ab 15° Driftwinkel Leistung weg (`drift_angle_limit`).
- Fahrwerte M7 (Test auf flacher Ebene, Skript im Scratchpad): 0–100 in 4,18 s, 0–200 in
  12,4 s, Spitze 250 km/h (abgeregelt), 100–0 in 33,2 m (`brake_strength` 76).
  Kurve + Vollgas: Heck kommt progressiv bis ~15°, fängt sich nach Gas weg.

## Profile und gemessene Fahrwerte

- Autos: acht Profile in `cars/*.tres` (`CarProfile`): M2 (F87), M3 (E30), M3 GTS (E92),
  M5 Competition (F90), M5 (G90), M4 CSL (G82), SL 65 Black Series, C 63 Black Series. Alles Auto-Spezifische steht dort (Modell, Teile-Muster,
  Maße, Motor, Getriebe, Allrad-Anteil `front_drive_share`, Bremsen, Sound). `Car.apply_profile()`
  stellt um, auch während des Spiels. Godot übernimmt den Befestigungspunkt eines Rads nur
  beim Einhängen (ENTER_TREE) und die Physik überschreibt die Lage der Rad-Knoten (beim
  eingefrorenen Auto sogar mit Unsinn): deshalb Räder kurz aus- und einhängen und Radmitten
  immer aus dem Profil rechnen (`Car.resting_wheel_center`).
- Gemessen (flache Ebene): M2 4,18 s / 250 / 33,2 m; E30 6,75 s / 234 / 37,5 m;
  E92 4,37 s / 304 / 34,0 m; F90 3,27 s / 250 / 33,1 m; G90 3,52 s / 250 / 33,4 m
  (0–100, Spitze km/h, Bremsweg 100–0). Stellschraube für 0–100: `max_drive_force`.
  Kurve + Vollgas: E30 ~20°, E92 ~20° Driftwinkel, beide M5 bleiben bei ~3° (Allrad).
- Drei neue Garage-Autos (Teil 2): `cars/m4csl.tres` (BMW M4 CSL G82, S58 405 kW/650 Nm,
  8-Gang, 1625 kg), `cars/sl65.tres` (SL 65 AMG Black Series R230, V12 493 kW/1000 Nm, 5-Gang,
  1870 kg), `cars/c63.tres` (C 63 AMG Coupé Black Series C204, Sauger-V8 380 kW/620 Nm bei
  5200, Begrenzer 7200, 7-Gang MCT, 1710 kg), alle Heckantrieb. Blinker-Punkte, Endrohre, Spur
  und Radradius am Modell gemessen. Gemessen (`tools/drive_test.gd`, flache Ebene, 0–100 /
  0–200 / Spitze / 100–0): M4 CSL 3,70 s / 10,4 s / 306 / 32,8 m (Werk 3,7 / 10,7 / 307),
  SL 65 3,80 s / 10,2 s / 319 / 32,9 m (Werk 3,8 / 320), C 63 4,20 s / 11,6 s / 299 / 33,0 m
  (Werk 4,2 / 300); M2 zum Vergleich 4,22 s / 12,5 s / 250 / 33,4 m. Grip-Test (Sport): alle
  1,67–1,68 g bei 80, 1,84–1,89 g bei 130, Power-Drift M4 24°, SL 65 22°, C 63 30° (M2 20°),
  Handbremse 33–38° (fangen sich).
- `CarProfile.brand` (Reiter in der Garage) und `year` (Reihenfolge). Garage: Reiter oben rechts
  (Glas, ↑ ↓ oder Klick), Karten unten rechts nur von der gewählten Marke, nach Baujahr,
  ← → wechselt darin; beim Markenwechsel kommt das dort zuletzt gewählte Auto. Karten so
  schmal wie ihr Text (Unterzeile „Baujahr · PS“), lange Namen im Panel kleiner.
- `CarProfile.min_roughness`: Originalmaterialien mit weniger Rauheit bekommen eine Kopie mit
  diesem Wert (M4 CSL 0,3: das Modell hat viele perfekt spiegelnde Materialien, das gab
  Glitzerpunkte an allen Kanten). Die Material-Zwischenspeicher (Glas, Felge …) werden jetzt pro
  Auto neu angelegt (vorher behielt Glas die Deckkraft des ersten Autos).
- Testen: `--car=m4csl|sl65|c63`, `--garage` macht das Foto mit offener Garage (mit `--car`
  ist dessen Marke gewählt), Fahrwerte `Godot --path . -s res://tools/drive_test.gd --
  --cars=m4csl,sl65,c63`.

## Grip und Fahrhilfen

- Grip (Teil 2, `car.gd`): Grip-Stufen `GRIP_LEVELS` komfort / sport (Standard) / drift =
  Faktor auf den Reifen-Grip (1,3 / 1,18 / 1,0), Anteil Power-Oversteer (0,3 / 0,6 / 1,2),
  Stabilitätshilfe (1 / 0,6 / 0) und Lenkgeschwindigkeit bei 150 km/h (1,5 / 1,9 / 2,8 statt 4
  im Stand; zurück zur Mitte 1,6-mal schneller). Power-Oversteer jetzt kubisch und erst ab
  3 m/s² quer. Stabilitätshilfe: bremst nur eine Drehrate, die über der aus Lenkwinkel und
  Tempo erwarteten liegt (Übersteuern), ab 2,5° Schwimmwinkel. Sie schweigt 1,5 s nach der
  Handbremse und beim provozierten Drift (Heckantrieb, 1./2. Gang, Gas ≥ 0,8; dann
  Power-Oversteer × 1,8). Wetter-Grip wirkt weiter als Faktor (nass 0,7, Schnee 0,5).
- Messwerkzeug `tools/grip_test.gd` (flache Ebene, `--cars=`, `--grip=`, `--wet`, `--snow`).
  Vorher → nachher (Sport): Kurve 80 km/h 1,44–1,47 g → 1,65–1,69 g; Kurve 130 km/h 1,54–1,62 g →
  1,84–1,92 g; Ausweichen 120 km/h (Tastatur voll links/rechts) 9–12° → 5–6° Schwimmwinkel;
  Vollgas in der Kurve bei 100 km/h: E30 34° → 5°, sonst 3–5°; provozierter Power-Drift
  (2. Gang, 40 km/h): M2 8° → 20°, E92 12° → 26°, E30 13° → 32°, beide M5 3–4° (Allrad);
  Handbremse 70 km/h: Hecktriebler drehten sich (76–89°), jetzt 44–60° und fangen sich.
  Komfort: 1,73–1,78 g, Drift kaum. Drift-Stufe = altes Verhalten. Nass (Sport) 1,20 g,
  Power-Drift Heckantrieb 28–41°; Schnee 0,84–0,93 g.

## Modelle laden

- Modell-Lader (`car_model.gd`, `CarModel`): lädt im Hintergrund, teilt Rad-Meshes, die alle
  vier Räder enthalten, nach Ecken (E92, F90; Vertex-Listen werden dabei verkleinert, sonst
  hat jedes Teil die Bounding-Box des Ganzen), stellt eingeschlagene Vorderräder gerade (E30:
  Achse = Richtung kleinster Streuung der Punkte), fasst Teile pro Material zusammen (G90:
  1213 → 33 Draw Calls), trennt Licht-Meshes in vorne/hinten. `measured` enthält die am
  Modell gemessenen Maße (Radstand, Spur, Radradius) zum Abgleich mit dem Profil.
- Modell-Texturen: `tools/setup_models.gd` stellt alle auf max. 2048 px, Mipmaps und
  VRAM-Kompression (vorher waren sogar die M2-Texturen unkomprimiert ohne Mipmaps, die
  E30-Texturen 8K). Muss nach jedem neuen Modell-Download einmal laufen (README).
- BMW-Modelle (`car_model.gd`): liegen NICHT im Repo (Lizenzen), Anleitung in
  `assets/models/README.md`; ohne Modell fährt die Platzhalter-Box mit gleicher Physik.
  Das Modell wird auf die Physik-Räder skaliert (Radstand). Radgruppen `wms13p*` hängen an
  den VehicleWheel3D (drehen/lenken/federn), Bremssättel `polySurface*` an eigenen Haltern,
  die nur lenken. Die Karosserie heißt im Modell „painted_carbon“ (Carbon-Widebody) und
  bekommt den Lack. Motor ausgeblendet, nur Karosserie/Carbon/Reifen werfen Schatten,
  Innenraum/Felgen/Auspuff mit niedrigerem `lod_bias`. Kostet ca. 3 FPS (74 → 71).
- Neue Modelle (Nov. 2026, alle GLB): Garage M4 CSL, SL 65, C 63; Verkehr (assets/models/verkehr/)
  Audi S3, Accord, Aztek, ID. Buzz, LC 500; Tankstelle (assets/models/raststaette/). Lizenzen in
  `assets/CREDITS.md`, Download in `assets/models/README.md`. `CarModel.model_path` nimmt
  `scene.gltf` oder die `.glb` im Ordner. `tools/setup_models.gd` findet jetzt auch die Bilder,
  die Godot neben eine GLB auspackt, Verkehr max. 1024 px (Tankstellen-Normal-Map 50 → 2,8 MB).
- Kia Stinger weggelassen: Rennversion mit Überrollkäfig ohne Seitenscheiben, nach dem
  Vereinfachen fehlen Teile der hinteren Tür. Seine „edge_color“-Materialien sind Linien
  (SketchUp-Kanten, 280.000 Elemente), keine Flächen.
- Bug behoben: `_merge_attached` (zusammenfassen der Radteile, `merge_static_parts`) hat die
  Platzhalter-Räder (Walze + weißer Balken aus car.tscn) mit eingesammelt, dann waren sie
  sichtbar. Fiel beim M4 CSL auf (Räder wie graue Scheiben), steckte aber auch in M5 F90/G90.
- Blinker-Kästchen sind nur noch zu sehen, solange sie leuchten (aus sieht man das Modell).

## Licht, Spuren, Rauch

- Licht: zwei SpotLight3D (nur eins mit Schatten), an bei Sonne unter 4° oder per L.
  Rücklicht-Emission wird beim Bremsen heller (`Car.braking`).
- Scheinwerfer mit Projektor-Bild (16.11., `CarModel._beam_texture`, 128 × 128, im Code gezeichnet):
  Abblendlicht hell unter einer scharfen Hell-Dunkel-Grenze knapp über der Achse, die rechts mit 15°
  ansteigt (Fahrbahnrand weiter ausgeleuchtet), heller Kern knapp unter der Grenze, breite Streuung
  zur Seite, außerhalb nur 3 %. Lichtkegel 2° nach unten, Helligkeit 16 (vorher 10 ohne Bild),
  Reichweite 95 m: die Straße ist etwa 40–50 m weit hell, dann kommt die Grenze. Erster Versuch mit dem
  hellsten Bereich weiter unten gab nur einen Fleck 15 m vor dem Auto. Fernlicht (Lichthupe F): eigenes Bild ohne
  Grenze, waagerecht, 2,2-mal heller und 1,8-mal weiter. Weiterhin wirft nur ein Scheinwerfer Schatten.
- Leuchten-Material (`shaders/car_lamp.gdshader`) für Scheinwerfer- und Rücklichtglas: Leuchtstärke
  per Parameter, dazu der Blinkerbereich (siehe unten). Tagfahrlicht: Scheinwerferglas leuchtet tags
  schwach (0,6), nachts voll.
- Begrüßungslicht in der Garage (`CarModel.play_welcome`, beim Öffnen und bei jeder Auswahl): nach
  0,25 s Tagfahrlicht, nach 0,9 s Scheinwerfer, nach 1,4 s Rücklicht, nach 1,9 s Motorstart (im Code
  berechnet: Anlasser, Zündungen nach Zylinderzahl, Drehzahl schießt hoch und fällt auf Leerlauf).
  Licht bleibt an, bis die Garage zugeht. Foto: `--garage --car=m2 --time=20 --wait=1.2`.
- Reifenspuren: MultiMesh-Ringpuffer mit 3000 Stücken, Rauch: GPUParticles3D pro Hinterrad.
  Rutschen pro Rad = `Car.wheel_slip()` (get_skidinfo + Driftwinkel).

## Sound, Pops & Bangs, Turbo, Flammen

- Sound prozedural (`engine_sound.gd`, AudioStreamGenerator, seit 17.11. 48 kHz statt 22 kHz, Projekt-
  Abtastrate ebenfalls 48 kHz; kostet 0,49–0,53 ms pro Bild statt 0,25 ms, im Benchmark als
  `BENCH motorsound_ms`): Tabelle mit 6 Zündungen
  pro Arbeitsspiel (720°), je Zylinder etwas andere Lautstärke, Abspielrate = Drehzahl/120.
  Last-/Schub-Tabelle überblendet, dazu Ansaugrauschen, Turbo, Begrenzer, Schaltknall, Quietschen.
- Pops & Bangs (`engine_sound.gd`): Gas schnell weg (von > 0,5 auf < 0,15) über 3000/min →
  1–2 s lang zufällige Knalle (Rauschen + 55-Hz-Schlag, ~35 ms), je höher die Drehzahl, desto
  öfter. Stärke pro Auto `pops_strength` (M3 GTS 1,0, M2 0,9, M5 F90 0,55, E30 und M5 G90 0,15),
  ohne Sportauspuff (Garage) nur 12 % und keine Flammen. Signal `popped(Stärke)`.
- Turbo: Ladedruck baut sich mit Gas und Drehzahl verzögert auf (1,4/s, ab 4,0/s), das Pfeifen
  steigt mit ihm (1400 → 6600 Hz, Lautstärke ∝ Druck²). Abblasventil (`blow_off_volume`):
  helles Zischen ~0,4 s, wenn bei Ladedruck das Gas weggeht. Beide M5 laut, M2 leise,
  E30/M3 GTS gar nicht (Sauger). Geprüft per Aufnahme (AudioEffectRecord, WAV ausgewertet).
- Flammen (`exhaust_flames.gd`): pro Endrohr 16 additive Partikel (blauer Kern → orange → rot,
  0,09 s, 5 m/s nach hinten), dazu ein orangefarbenes Licht ohne Schatten für ~60 ms, ab
  Knallstärke 0,3. Endrohre (`exhaust_tips`) aus den Modellen gemessen (Punktdichte der
  Auspuff-Materialien ganz hinten unten): M2 zwei mittig, E30 zwei links, M3 GTS vier mittig,
  beide M5 je zwei pro Seite. Test: `--flames` (knallt vor dem Foto ständig).

## Blinker, Hupe, Lichthupe

- Blinker (`car_signals.gd`, Knoten „Signals“ im Auto): Zustand am Auto (`turn_signal` 1 links /
  -1 rechts, `hazard`, `signal_lit`), Takt 1,5 Hz. Punkte aus `indicator_points` (links gemessen,
  rechts gespiegelt: äußere Ecke der Scheinwerfer bzw. Rückleuchten, Spiegel). Seit 16.11. leuchtet
  CarModel den Blinker im Glas des Modells: ein Bereich (Radius `indicator_radius`, 9 cm) um den Punkt
  im Scheinwerfer- bzw. Rücklichtglas, leicht orange getönt, beim Blinken orange leuchtend. Liegt der
  Punkt knapp daneben (bis 25 cm, C 63 vorne, M4 CSL vorne, G90/M2/SL 65/M4 CSL hinten), rückt der
  Bereich auf die nächste Stelle des Glases. Eigene Blinkergläser (`indicator_materials`: F90
  „blinkerfront“, M4 CSL „M4xNME_signal_L/R“ mit Spiegelblinkern, SL 65 „orange_glass“) leuchten ganz.
  Kästchen gibt es nur noch, wo nichts davon passt (derzeit keins); Spiegelblinker nur bei F90 und
  M4 CSL. Nachts je Seite zwei OmniLights ohne Schatten. Verkehrsautos: weiter leuchtende Kästchen an
  den äußeren Lampenecken (ihre Lichtmaterialien sind für alle Autos gemeinsam). Aus nach der Kurve: Lenkrad erst über 0,35, dann unter 0,08.
  Vollbremsung (Bremse ≥ 0,8 über 100 km/h) → Warnblinker, aus nach Stillstand und
  Wiederanfahren über 20 km/h. Klicken = zwei kurze im Code erzeugte WAVs, Hupe =
  AudioStreamGenerator mit zwei Tönen je Auto (`horn_tones`, z. B. M2 410/505 Hz) plus
  Obertönen. HUD: grüne Pfeile oben im Tacho-Panel, rotes Warndreieck. Test: `--signal=left`.
  Fotomodus: rauf/runter jetzt R/F, Schärfe G (Q/E sind die Blinker).

## Fenster und Kennzeichen

- Fenster (V, `open_windows.gd`, `car_glass.gdshader`): Seitenscheiben fahren in 1,6 s weg (Shader
  verwirft Glas mit Normale quer zum Auto über der Gürtellinie). Lauter: Umgebung +7 dB, Fahrtwind, im Tunnel
  mehr Hall (×1,55). Seit 24.11. macht der Motor das selbst (Innenklang, siehe unten) statt Motor-Bus +6 dB; der
  Tunnel-Hall +0,25 galt vorher auch außerhalb von Tunneln (Fehler: dröhnte mit offenem Fenster überall, +14 dB
  unter 150 Hz). Alte Aufnahme Autobahn 130 km/h: zu −22,3 dBFS, offen −10,8. SL 65: kein Dach zum Abnehmen, das Carbon-Dach gehört im Modell
  zur Karosserie (kein eigenes Teil), deshalb wie alle nur Fenster.
- Kennzeichen (`license_plate.gd`, `LicensePlate`): eigene Strich-Schrift (4 × 8-Raster, an die
  FE-Schrift angelehnt, keine Schriftdatei), EU-Feld mit Sternen und „D“, Format 1–3 Buchstaben, 1–2
  Buchstaben, 1–4 Ziffern (`normalize`). Garage: Eingabefeld, pro Auto gespeichert (`[kennzeichen]`).
  KI: zufällige Kennzeichen mit erfundenen Kürzeln aus den Ortsnamen, nur am nahen Modell.
- Kennzeichen-Lage (seit 13.11., Teil 6): pro Auto im Profil (`CarProfile` Gruppe „Kennzeichen“:
  `plate_front/rear_position`, `_size`, `_tilt` in Grad), gemessen mit `tools/plate_measure.gd` und per
  Foto geprüft. Gemessen wird an den eigenen Kennzeichen-Teilen des Modells (`plate_hide`: Material-
  oder Teilname enthält „manufacturerpla“ – bei C 63 ist der Name abgeschnitten,
  „…ManufacturerPla_0c896ed1“ –, „=Object_60“ = genau dieser Teilname, E92-Mulde), sonst an der
  Stoßstange (vorne 0,40 m, hinten 0,55 m). Die Original-Teile sind immer unsichtbar, nie doppelt.
  Vorher doppelt: C 63 hinten (weißes AMG-Schild im Kofferraumdeckel), E92 hinten (leere Mulde oben,
  unser Schild unten an der Stoßstange).
- Größe (`LicensePlate.fit_size`): Höhe immer 11 cm wie ein deutsches Kennzeichen, Breite wie das
  Original minus 1 cm, zwischen 28 und 52 cm. US-Mulden (30,5 × 15 cm: M2, M5 G90, SL 65, C 63 hinten)
  bekommen ein 29,5-cm-Schild, die E92-Mulde ein 43-cm-Schild. Die Textur wird für die Breite neu
  gezeichnet (`make_texture(text, pixel_width)`), die Schrift nie verzerrt (bei Bedarf kleiner). Lage
  auf der Außenfläche des Originals (nicht in seiner Mitte: ein 34-cm-Schild in der Mitte einer 30,5-cm-
  Mulde verschwand mit den Rändern in den Muldenwänden, „1-EW“ statt „M-EW“), Neigung wie das
  Original (10–17° hinten), `LicensePlate.place`.
- Gemessen (Profile, Höhe über der Auto-Mitte): vorne alle an der Stoßstange (keins der Modelle hat
  vorne ein eigenes Schild); hinten M2 0,245 m / 10°, M5 G90 0,279 / 13°, SL 65 0,234 / 17°, C 63 0,332 /
  13°, E92 0,362 / 14°, E30, M5 F90, M4 CSL an der Stoßstange.
- „Kein Kennzeichen“ (Garage, Schalter „KEINS“ neben dem Eingabefeld, pro Auto in `[kennzeichen_aus]`):
  dann auch keins vom Modell. `CarModel.plates_enabled`, Test `--noplate`.
- Verkehr: `tools/setup_traffic_models.gd` hat die Rolle „plate“ (Audi S3 „ext_plate“, Accord
  „plate_phong9“, Aztek „licplate“ (vier Farbvarianten übereinander), LC 500 „manufacturerplate“): Diese
  Teile fliegen aus den Meshes, ihre Lage steht in `PreparedModel.plate_spots`, das Spiel setzt sein
  Schild genau dorthin (`Traffic._plate_spots_of`, gleiche Regel für die Größe). ID. Buzz hat kein eigenes Kennzeichen, vorne aber eine Mulde in der
  Karosserie: `plate_front_height` 0,51 m / `plate_front_width` 0,45 m in MODELS (vorderste Stelle der
  Karosserie in dieser Höhe), hinten Stoßstange. Nach Änderungen am Werkzeug die Modelle neu vorbereiten
  (`--only=NAME`).

## Cockpit- und Ego-Sicht (16.11.)

- Taste Tab (umbelegbar, Aktion `cycle_camera`): Verfolger → Cockpit (vom Fahrersitz, Armaturen,
  Lenkrad und Spiegel sichtbar) → Ego (näher an der Scheibe, Motorhaube und oberer Teil des
  Lenkrads). Kamera: `scripts/follow_camera.gd` (Klasse FollowCamera), alles im Auto:
  `scripts/cockpit.gd` (Knoten Cockpit im Auto), Lenkrad und Innenraum: `CarModel`.
- Werte pro Auto im Profil (Gruppe „Cockpit“): Augen `eye_position`, Lenkrad (Mitte, Halbmesser
  0,18–0,2 m, Tiefe ±7 cm, Säulenwinkel 17–28°), Kombiinstrument (Mitte, Größe, Neigung),
  Innen- und linker Außenspiegel (der rechte ist gespiegelt). Gemessen mit
  `tools/cockpit_measure.gd`: Schnittbilder jedes Autos mit 10-cm-Raster (Seite bei x, oben bei y,
  hinten bei z, Blick wie der Fahrer), die Werte sind eingezeichnet (rot Augen, türkis Lenkrad, grün
  Display, gelb Spiegel). `--parts` listet Teile ums Lenkrad und alle Spiegel-Teile, `--showall`
  zeigt ausgeblendete Teile. Danach per Foto im Spiel geprüft (`--view=cockpit|ego`).
- Lenkrad: Übersetzung 14:1 (`steering_ratio`), dreht sich um die Lenksäule, auch von außen zu sehen.
  Bei M5 F90 (`*steer_stiches*` usw.) und M4 CSL (`*steer_stitch*`) sind es eigene Teile, beim F90
  wird zusätzlich der Rest im Zylinder geschnitten. Bei allen anderen schneidet CarModel beim Laden
  alle Dreiecke im Zylinder um die Säule aus den Meshes heraus (nur Meshes, die wirklich Punkte darin
  haben; die Reste verlieren ihre Detailstufen).
- Innenraum: C 63, M5 G90 und SL 65 hatten ihren Innenraum (`*InteriorA_Material1`) ganz
  ausgeblendet. Jetzt ist er `interior_parts`: nur in Cockpit und Ego sichtbar, von außen weiter aus
  (gleiche Leistung wie vorher). Im Cockpit haben alle `low_detail_parts` volle Detailstufe
  (`lod_bias` 2 statt 0,35).
- Kombiinstrument: Kein Modell hat drehbare Zeiger, deshalb ein eigenes Display an der Stelle des
  Originals (2D-Bild 512 × 192, 30 Bilder pro Sekunde, nur im Cockpit): Tacho links, Drehzahl rechts
  mit rotem Bereich, Gang groß in der Mitte, Tempo, Blinkerpfeile. Leuchtet (tags 1,6, nachts 0,7),
  nachts zusätzlich ein sehr schwaches Innenlicht (OmniLight 0,025, Reichweite 0,8 m, ohne Schatten; 0,18 machte den Innenraum hell wie am Tag).
- Spiegel: Eine Rückkamera (576 × 192, 30 Bilder pro Sekunde, 110° breit) auf Augenhöhe in der
  Wagenmitte, Blick nach hinten, nur im Cockpit. Das eigene Auto liegt auf Bild-Ebene 11
  (`CarModel.OWN_CAR_LAYER`), die diese Kamera auslässt. Sie rendert in HDR ohne Tonemapping (das
  macht das Hauptbild für die Spiegel mit), mit einer Kopie der Umgebung (alle 0,25 s, ohne SSAO, SSR,
  Glow). Innenspiegel zeigt die Mitte (30–70 %), die Außenspiegel je ein Drittel, alles gespiegelt
  (`shaders/car_mirror.gdshader`). Die Spiegelflächen schauen zum Auge und hängen 4 cm vor der Stelle aus
  dem Profil (das Glas des Modells steht meist schräger, sonst taucht das Bild halb dahinter ab).
  Eine automatische Suche nach dem Spiegelglas im Modell (Dreiecke, die zum Auge zeigen) habe ich
  ausprobiert und verworfen: Sie fand bei M2, F90 und G90 Teile von Dach und Gehäuse. Spiegel und
  Display entstehen erst beim ersten Blick aus dem Cockpit.
- Ego-Sicht (18.11.): Die Spiegel zeigen kein Kamerabild, sondern nur Glas (`StandardMaterial3D`,
  blaugrau 0,2/0,22/0,25, metallisch 0,9, Rauheit 0,3: spiegelt Himmel und Umgebung verschwommen,
  `Cockpit.ego_glass_color`/`ego_glass_roughness`). Die Rückkamera und die Kopie der Umgebung ruhen dann
  (spart ihre Renderzeit). Das Kamerabild-Material hängt als Meta `camera_material` am Spiegel und kommt in
  der Cockpit-Sicht zurück. Foto: `--view=ego` (Innenspiegel als dunkles Glas).
- Kopf: Feder mit Dämpfer (1,7 Hz, Dämpfung 0,55), 5 cm Auslenkung pro g (senkrecht halb), dazu
  2,2° Neigung pro g, Zittern nach Drehzahl und Tempo (abseits der Straße 3,5-mal so stark), ein
  kurzer Ruck nach vorne beim Hochschalten unter Last und 5° Blick in die Kurve. Sichtfeld 58°
  (Ego 62°) plus 4° bei vollem Tempo, nahe Grenze 3 cm.
- Scheiben: von innen nur 10 % Deckkraft (statt 55 %). Bei Regen zeichnet der Glas-Shader Tropfen,
  die das Bild dahinter brechen: ruhende (werden alle paar Sekunden neu verteilt) und laufende, die im
  Stand nach unten rutschen und beim Fahren vom Fahrtwind nach hinten über die Scheibe gedrückt
  werden (ab 90 km/h voll). Das gilt auch von außen.

## Verfolger-Kamera, Karosserie in Bewegung, Kollisionen (16.11.)

- Verfolger (`follow_camera.gd`): schwenkt wie an einer Feder hinter das Auto (Eigenfrequenz 3,2 rad/s,
  Dämpfung 0,72: nach einer Kurve schwingt sie leicht nach), schaut seitlich in die Kurve (2,2 m pro rad/s
  Drehrate, höchstens 3 m) und weitet das Sichtfeld von 65° im Stand auf 75° bei 250 km/h (vorher 70° →
  82° bei 200 km/h).
- Karosserie (`CarModel._update_body_motion`): Wanken zur Kurvenaußenseite (2,4° pro g) und Nicken
  (Bremsen: Nase runter, 1,5° pro g), Feder 1,5 Hz mit Dämpfung 0,45, Drehpunkt 10 cm unter der Auto-Mitte.
  Nur das Modell bewegt sich (Physik und Räder bleiben), deshalb hängen Kennzeichen, Scheinwerfer und
  Lenkrad jetzt am Modell. In der Cockpit-Sicht ruht die Karosserie (dort bewegt sich der Kopf).
- Kollisionen (`scripts/collision_effects.gd`, Knoten CollisionEffects im Auto): Das Auto meldet seine
  Berührungen (`contact_monitor`, 6 Stellen). Aufprall ab 0,8 m/s Geschwindigkeitsänderung (voll bei 9 m/s):
  dumpfer Schlag (Lautstärke nach Wucht), Funkenschauer, Kamera-Ruck (Verfolger wackelt bis 35 cm, im Auto
  wird der Kopf weggestoßen). Schrammen ab 1,5 m/s Rutschen: Funkenstrom an der Berührstelle und
  Schleifgeräusch, lauter und heller mit dem Tempo. Gelände, Bäume und Felsen sind weich: nur ein leiserer
  Schlag, keine Funken. Funken: GPUParticles3D (240, 0,45 s, leuchtend über Emission, damit sie glühen).
  Schlag und Schleifen werden beim Start berechnet (tiefer Ton mit Knirschen und Klingen, Rauschen mit
  Resonanz und Knacken), Bus „Motor“. Gilt für Leitplanken, Wände, Häuser und Verkehrsautos.
- Test: `--bench=12 --highway --crashtest` lenkt nach 8 s mit Vollgas in die rechte Planke (Fotos
  `crash_0` beim Einlenken bis `crash_3`). Ergebnis 16.11.: Aufprall bei 118 km/h mit voller Stärke, 3 s
  Schrammen; in der Aufnahme (`--record`) liegt der Schlag 5 dB über dem Motor, das Schleifen 3 dB.

## 2WD-Modus der M5 und Zurückspulen (16.11.)

- 2WD (Taste U, nur M5 F90 und M5 G90: `two_wd_switch`, nur unter 10 km/h): Die ganze Antriebskraft geht
  nach hinten, Stabilitätshilfe und Leistungsbegrenzung im Drift sind aus, HUD-Chip „2WD · ESP aus“.
  Übersteuern beim Gasgeben nimmt dann `two_wd_oversteer` (0,14, wie ein Hecktriebler) statt
  `power_oversteer` (F90 0,07, G90 0,05, passend zum Allrad), und es zählt der ganze Hinterachs-Anteil.
  Allrad fährt sich unverändert.
- Messung (`tools/grip_test.gd --cars=f90,g90`, Stufe sport, 16.11.): Power-Drift-Schwimmwinkel Allrad
  4° / 4°, 2WD 30° / 31° (zum Vergleich M4 CSL 24°, M2 20°). Ausweichen 6–7°, Handbremse 33° bzw. 31°
  (am Ende 26° / 27° statt 21° / 19°), Kurvengrenze unverändert 1,68 g. Mit `--drifttest --car=f90 --2wd`
  im Spiel: bei 49 km/h Vollgas mit halbem Lenkeinschlag dreht sich der F90 bis 105° (ganz herum).
  Das Messwerkzeug hat jetzt `--2wd` und `--trace`; beim ersten Auto wirkte eine Einstellung vor dem
  ersten Test nicht (dessen `_ready` läuft erst später), deshalb setzt `_start` sie jetzt.
- Zurückspulen (`scripts/rewind.gd`, Taste Rücktaste halten): bis zu 10 s, doppelt so schnell wie die
  Zeit lief. Jeden Physik-Schritt aufgezeichnet: Lage, Tempo, Drehung, Lenkung, Lenkwinkel, Gang, Drehzahl,
  Gas und die Lage der Kamera. Beim Spulen ist das Auto eingefroren und wird Schritt für Schritt
  zurückgesetzt, die Kamera steht dort, wo sie damals war (auch im Cockpit), Motorsound folgt der
  Drehzahl. Beim Loslassen fährt es mit dem damaligen Tempo weiter, die spätere Aufzeichnung fällt weg.
  Der Verkehr spult mit: Jedes Auto speichert jeden Physik-Schritt seinen Fahrzustand (Stück, Lage,
  Spur, Tempo, Plan, Kurve, Blinker …, `Traffic.record`), beim Spulen wird er zurückgeholt; Autos, die
  es damals noch nicht gab, sind unsichtbar und werden danach entfernt. Wetter und Uhrzeit laufen weiter.
  Springt das Auto (Reset, Karte, Garage), beginnt die Aufzeichnung neu. Bildeffekt
  (`shaders/rewind.gdshader`): fast schwarz-weiß, bläulich, Streifen, Störband, „◀◀ ZURÜCK“; Ton:
  Rauschen mit Pfeifen, das beim Spulen tiefer wird (1,25 → 0,55). Test: `--rewindtest` (nach 2,5 s
  Spulen steht das Auto wieder dort, wo es 5 s vorher war).

## Wetter am Auto und Kontaktschatten (17.11.)

- `scripts/car_weather.gd` (Knoten CarWeather im Auto) rechnet aus, wie nass, verschneit und vereist das
  Auto ist (je 0–1); CarModel zeichnet es (`set_weather_fx`). Gemeinsame Shader-Funktionen:
  `shaders/car_weather.gdshaderinc` (Tropfen, Schnee, Eis).
- Nässe: bei Regen in 4 s, danach trocknet es im Stand in 2 min, bei 100 km/h fünfmal so schnell (im Tunnel
  kommt kein Regen dazu). Tropfen auf dem Lack: Zusatzdurchgang `shaders/car_paint_fx.gdshader` (next_pass
  des Lacks, nur solange nass oder verschneit): kleine glänzende Perlen (Normale gekippt, sonst
  durchsichtig), auf schrägen Flächen laufen sie, beim Fahren weht der Fahrtwind sie nach hinten (ab
  90 km/h voll). Auf den Scheiben dieselben Tropfen mit Brechung (Variante `car_glass_rain` nur, solange
  das Auto nass ist, also auch beim Abtrocknen nach dem Regen).
- Schnee: wächst in 90 s auf nach oben zeigenden Flächen (Dach, Haube, Kofferraum, flache Scheiben), solange
  es schneit und das Auto unter 8 km/h fährt; ab 25 km/h weht er weg (bei 90 km/h in etwa 6 s), über 1 °C
  taut er in 2,5 min. Seitenwände bleiben frei (erst ab deutlich nach oben zeigenden Flächen).
- Eis: Unter 0 °C zwischen 5 und 10 Uhr sind die Scheiben vereist, auch schon beim Start. Beim Fahren tauen
  sie in 40 s ab (ab 50 km/h, darunter langsamer), von unten her mit Eisblumen-Rand; im Stand frieren sie
  in 3 min wieder zu. Von innen fast blind (Deckkraft 0,88), wie echt.
- Kontaktschatten (`scripts/contact_shadow.gd`): Decal mit weichem schwarzem Fleck (64 × 64, im Code
  gezeichnet) unter dem eigenen Auto (Grundfläche + 1,3 m quer, + 1,2 m längs, nicht auf dem Auto selbst:
  Ebene 11 ausgelassen) und unter jedem Verkehrsauto (blendet ab 55 m aus, weg bei 70 m). Erst war der Fleck
  so klein, dass er ganz unter dem Auto lag und nichts zu sehen war; mit einem roten Test-Decal gefunden.
- Test-Fotos: `--carfx=W,S,F` setzt nass, Schnee, Eis fest (z. B. `--carfx=-1,1,-1 --weather=snow
  --season=winter` für Schnee auf dem Auto, `--carfx=-1,-1,1 --season=winter --time=7.5` für Eis).

## Scheibenwischer, Tacho im Stil des Autos, Kassettenradio (24.11.)

- Scheibenwischer (`wipers.gd`, `Wipers`, Knoten im Auto): Regensensor nach `Weather.rain_now`/`snow_now` (Schnee
  ×0,8): ab 0,03 Intervall (Pause 8 → 3 s, beim Fahren kürzer), ab 0,3 Stufe 1 (1,3 s pro Wischgang), ab 0,65
  Stufe 2 (0,8 s). Im Tunnel trocken: der Wischgang endet, dann Ruhe. Zwei Wischer im Tandem: Drehpunkte unten
  (35 % der halben Breite zur Fahrerseite bzw. 15 % zur Beifahrerseite), in Ruhe waagerecht zur Beifahrerseite,
  Ausschlag 106°. Von innen (Cockpit, Ego) laufen eigene schlanke Arme über die Scheibe, nur solange sie wischen.
- Frontscheibe: CarModel sammelt beim Aufbau Glaspunkte, die nach vorne und etwas nach oben zeigen (nach innen
  gedrehte Normalen werden umgedreht, Displays zeigen nach hinten oben und bleiben draußen), vor den Augen und
  höchstens 35 cm darunter, |x| < 0,9 m. Daraus eine Ausgleichsgerade z(y) (zweimal ohne Ausreißer über 6 cm),
  Unter- und Oberkante bei 3 % und 97 % der Höhe, halbe Breite in halber Höhe (`CarModel.windshield`).
- Glas (`car_glass.gdshaderinc`): rechnet für jeden Punkt der Frontscheibe aus, wann ein Blatt zuletzt darüber lief
  (hin bei k/2, zurück bei 1 − k/2 des Wischgangs), und lässt Tropfen und Schnee dort weg; sie kommen mit
  `wipe_regrow` (Regenstärke × 1,1 pro Sekunde, beim Fahren schneller) wieder. Nur von innen.
- Wischer-Teile im Modell (Name mit „wiper“/„wischer“, `CarModel.wiper_meshes`) drehen sich mit, auch von außen;
  dann keine eigenen Arme. Keines der Modelle hat solche Teile (alle GLB durchsucht), deshalb noch ungetestet.
- Kombiinstrument im Stil des Autos (`gauges.gd`, `Gauges`, nur Cockpit- und Ego-Sicht; das HUD zeigt seit 1.2
  wieder für alle Autos den Glas-Tacho, `speedometer.gd`). `CarProfile.gauge_style`: E30 `retro` (rund, orange Ziffern und Zeiger, kleiner
  Drehzahlmesser im Tacho, Kilometerzähler), E92 und M2 `analog` (schwarze Uhren, rot-orange Zeiger, orange
  Anzeige, gelb-orange Vorwarnfelder vor dem roten Bereich), F90 `analog_display` (Farbdisplay mit drei
  Farbstreifen), G90 und M4 CSL `digital` (achteckige Balken Blau–Violett–Rot, Gang im Sechseck), SL 65 `amg_2009`
  (Chromring, rote Zeiger, AMG), C 63 `amg_2013` (mit rotem Zierring und Display). Leer = nach Baujahr (< 1995
  retro, < 2016 analog, < 2020 analog_display, sonst digital; eigene Autos: Jahr aus dem Dateinamen, sonst
  analog_display). Der Schalter „Tacho“ (24.–26.11.) ist wieder weg; `einstellungen.cfg` Version 3 löscht ihn.
- Kassettenradio (`sound_mix.gd`): Bei `CarProfile.cassette_radio` (E30) bekommt der Bus „Musik“ Hochpass 140 Hz, Tiefpass
  4,2 kHz, Leiern (Chorus mit einer Stimme, 0,55 Hz, 2,2 ms) und leichte Bandsättigung. Es gibt noch keine Musik
  (Nick am 23.11.: ohne Musik), der Klang ist vorbereitet.

## Innen- und Außenklang, Burnout (24.11.)

- Innenklang (`engine_sound.gd`): `inside` 0 (außen) bis 1 (Cockpit/Ego, Fenster zu), offene Fenster 0,45, in
  0,4 s übergeblendet. Außen wie bisher (alles zusammen weich begrenzt). Innen: der fertige, weich begrenzte
  Auspuffklang (Motor, Knallen, Schalt-Knall) durch einen zweistufigen Tiefpass 650 Hz ×0,8 (erst begrenzen, dann
  dämpfen, sonst macht der Begrenzer die Höhen neu), Ansaugen durch 1,5 kHz ×1,6, Reifenquietschen ×0,75. Neu:
  Getriebeheulen (30 Hz pro m/s, lauter unter Last; außen 20 %) und Abrollgeräusch (gefiltertes Rauschen, mit dem
  Tempo; außen 35 %).
- Gemessen (`--recordbus=Motor --record=…`, M2, Autobahn ~150 km/h, nur Geräusche des Autos), Pegel und Bänder
  <150 / 150–600 / 600–1500 / 1500–4000 / >4000 Hz in dB:
  außen −20,1 dB (−28,9 −25,7 −29,7 −33,4 −35,3), Fenster offen −23,1 dB (−31,3 −28,7 −33,3 −36,8 −37,3),
  innen −25,1 dB (−33,3 −31,0 −35,5 −38,0 −37,7). Der Auspuff-Bereich 600–1500 Hz innen 6 dB leiser, über 4 kHz
  bleiben Abrollen und Getriebe (Anteil hoch 13 % → 17 %).
- Burnout (`car.gd`): Gas und Bremse (je über 0,4) unter 8 km/h, nur reiner Heckantrieb bzw. M5 im 2WD-Modus
  (`front_drive_share() ≤ 0,01`), ohne Handbremse; `burnout` 0–1 in einer Drittelsekunde. Vorderräder bremsen voll,
  hinten keine Bremse, 10 % der Antriebskraft schieben, Seitenhalt hinten ×0,35 (das Heck kann ausbrechen). Die
  Drehzahl steigt mit dem Gas bis 80 % der Begrenzer-Drehzahl; `burnout_wheel_speed` = Drehzahl/Übersetzung.
  CarModel dreht die Teile der Hinterräder zusätzlich um die Achse (die Physik dreht Räder nur mit dem Tempo).
  `wheel_slip` meldet hinten den Burnout: Quietschen, Rauch (jetzt 160 Partikel, beim Driften 55 %), und alle
  0,08 s ein Stück Gummi (0,3–0,6 m, weiche Ränder) unter jedes Hinterrad; die Stücke bleiben liegen, bis der
  Vorrat (3000) sie wieder braucht. Test: `--burnout=S` (Bremse nach S s los, 0 = festhalten).

## Sound-Mix: Limiter, Ansagen, Hall der Umgebung (17.11.)

- `scripts/sound_mix.gd` (Knoten SoundMix in main.tscn). Busse: Master (mit Limiter), Motor, Umgebung,
  Musik (aus `default_bus_layout.tres`), dazu zur Laufzeit Tunnel (TunnelEffects), Hall und Ansagen. Die
  Geräusche des Autos laufen Hall → Tunnel → Motor → Master.
- Limiter (AudioEffectHardLimiter auf dem Master, Grenze −1 dB, Loslassen 0,12 s): In einer Aufnahme bei
  Gewitter auf der Autobahn (40 s) lag die Spitze bei −1,5 dB, keine Probe übersteuert.
- Ansagen: Jede Meldung (Toasts.post) und jeder Navi-Hinweis (nächste Abbiegung unter 400 m und unter
  80 m) spielt einen kurzen Signalton auf dem Bus „Ansagen“ (Meldung zwei leise Töne 880/1320 Hz, Navi
  drei Töne 660/990/1320 Hz, mit Glocken-Oberton, im Code berechnet) und senkt Umgebung und Musik
  1,6 s lang um 9 dB (in 0,15 s leiser, in 0,6 s wieder lauter; über AudioEffectAmplify, die Regler der
  Einstellungen bleiben unberührt). Gesprochene Ansagen gibt es (noch) nicht. Gemessen: Umgebung bei
  Gewitter 1 s vor einer Meldung −12,7 dB, danach −23,7 dB.
- Hall der Umgebung: Alle 0,2 s 8 Strahlen waagerecht (30 m, 1,2 m über dem Auto) und einer nach oben.
  Nähere Wände zählen mehr, ein Dach (Brücke, Unterführung) extra; daraus „Enge“ 0–1 (geglättet) und
  mittlerer Wandabstand. Reverb auf dem Bus „Hall“: Anteil bis 0,24 (Tunnel 0,45), Raumgröße 0,3–0,75 nach
  Wandabstand, 40 ms Vorverzögerung; im Tunnel aus (dort der Tunnel-Hall). Auf offener Autobahn 0, an
  Einschnitten und Hängen 0,15–0,6.
- Pegel angeglichen (Messung `--bench=25 --highway --levels`, Mittel/Spitze je Bus, dazu `--record`):
  Motor bei Autobahnfahrt −12,8 dB, Regen vorher −16,7 dB, Gewitter −11,8 dB (lauter als der Motor). Regen
  deshalb 2 dB leiser (`rain_volume_db` −10): Gewitter jetzt −13,2 dB. Master im Mittel −9 bis −12 dB.

## Neues Auto einbauen (Ablauf, 26.11.)

Auftrag „Neues Auto in Dokumente: name.glb“ heißt:
1. Prüfen (nur lesen): `Godot --headless --path . -s res://tools/new_car.gd -- --file=$HOME/Documents/name.glb` →
   Bericht `screenshots/neues_auto_name.md`: Titel, Autor, Lizenz, Link (asset.extras), Download-Version ja/nein (nur
   reines CC BY), Dreiecke, Teile, Materialien, Skelett, Räder (einzeln / mehrere Ecken in einem Teil), Lichter,
   Blinker, Kennzeichen-Platz, Verdeck, Profil-Entwurf und CREDITS-Zeile. In Dokumente nur die .glb lesen.
2. Kopieren (nicht verschieben): `mkdir -p assets/models/name && cp ~/Documents/name.glb assets/models/name/`, dann
   `--import`, `tools/setup_models.gd`, `--import` (Texturen auf 2048 px, Kompression).
3. Profil `cars/ID.tres` aus dem Entwurf: Muster für Räder/Bremssättel/Innenraum/Lack/Glas/Leuchten (Godot-Namen:
   „.“ wird zu „_“), echte Daten recherchieren (Leistung, Drehmoment, Gewicht, Getriebe mit Übersetzungen, Spur,
   Radstand), Sound (Zylinder, `engine_layout`, `engine_position`, Schärfe, Turbo, Pops), `gauge_style`. In
   `main.tscn` bei Garage und Prüfstand (`cars = [...]`) eintragen.
4. Messen: `tools/plate_measure.gd -- --cars=ID` (Kennzeichen; Modell-Kennzeichen ohne passenden Namen in
   `plate_hide`), `tools/cockpit_measure.gd -- --cars=ID --parts` (ohne `--always-on-top`, sonst hängt es):
   Schnittbilder für Augen, Lenkrad, Kombiinstrument, Spiegel. Kombiinstrument so weit vor, bis es vor dem des Modells
   liegt (Cockpit-Foto). Endrohre aus einem Heckfoto (`--carview=180 --carzoom=3.2`) im Verhältnis zum Kennzeichen.
   Blinker ohne `indicator_points`: CarModel schätzt sie (außen im Leuchtenglas, am Spiegel).
5. Fotos: Garage, Straße Tag/Nacht (`--time=22`), Cockpit, `--signal=hazard`, `--flames`, Prüfstand mit Aufnahme
   (`--dyno=ID --record=… --recordbus=Motor`).
6. Lizenz: `assets/CREDITS.md`, `assets/models/README.md`; NC/ND/SA-Ordner in `tools/build_mac_app.sh` (`NC_FOLDERS`)
   und im `exclude_filter` der Vorlage „macOS Download“, CC BY zusätzlich in `tools/download/CREDITS.txt`.

## Fünf neue Autos: 911 GT3, 911 Turbo S, 718 Boxster GTS, M2 G87 ADRO, M3 E46 (26.11.)

- Daten (Hersteller/ADAC/auto-data): GT3 (992) 510 PS bei 8400, 470 Nm, 1435 kg, 7-Gang PDK, Drehzahl bis 9000;
  Turbo S (992) 650 PS, 800 Nm ab 2500, 1640 kg, 8-Gang PDK, Allrad (30 % vorne), Hinterachse 2,79; Boxster GTS
  (982, 2,5 l Vierzylinder-Boxer Turbo; das Modell heißt „2015“, den 718 GTS gibt es erst ab Ende 2017 → Baujahr
  2018) 365 PS, 420 Nm, 1375 kg, 6-Gang; M2 G87 460 PS, 550 Nm, 1725 kg, 8-Gang Steptronic; E46 M3 343 PS bei 7900,
  365 Nm, 1495 kg, 6-Gang, Achse 3,62. Prüfstand: 510 / 650 / 364 / 460 / 343 PS.
- Skelett-Modelle (Turbo S: Räder sind Knochen): `CarModel._bake_skeletons` bringt das Skelett vor dem Messen in die
  Ruhelage, zieht BoneAttachments nach und übernimmt verformte Meshes als feste (`bake_mesh_from_current_skeleton_pose`).
  Vorher war der Turbo S 13 % zu klein (Räder nicht gefunden: die „Pivot“-Knoten werden zu Knochen, deshalb Räder über
  Teilenamen `polySurface1241_*` … und `*_tire_0`).
- E46: Reifen, Felgen und Scheiben stecken je in einem Teil für alle vier Räder, CarModel teilt sie nach Ecken. Eigenes
  Kennzeichen „LEXYC3D“ ist `Material.029` (in `plate_hide`). Der Innenraum ist sehr einfach (ein Teil), deshalb dreht
  sich das Lenkrad nicht (das Herausschneiden nahm Armaturenbrett mit).
- Boxster: Stoffverdeck `SM_SoftTop*` (`soft_top_parts`), Taste I (`toggle_roof`, Einstellungen > Steuerung, ohne
  Controller-Standard), `soft_top.gd`: bis 50 km/h, 2,5 s, klappt um die hintere Unterkante nach hinten, wird flacher
  und kürzer und verschwindet (`CarModel.set_roof`). Offen: Innenklang nur noch 20 % (Fenster 45 %), Wind +4 dB,
  Regen/Schnee bis 12–35 cm an die Kamera (`precipitation.gdshader` `near_start/near_end`). Test `--roof`.
- Kombiinstrument: neue Stile `porsche` (großer Drehzahlmesser in der Mitte, links Tempo, rechts Gang und „PDK“) und
  `e46` (zwei Rundinstrumente in Rot-Orange, Vorwarnfelder, LCD in der Mitte); M2 G87 `digital`. Schaltgetriebe zeigen
  nur die Gangzahl.
- Klang: `engine_layout = "boxer"`: jede zweite Zündung aus der anderen Bank etwas leiser und später (Pulsieren,
  beim Vierzylinder stärker) und ein metallisches Nachschwingen (3-fach). `engine_position` Mitte/Heck: innen
  Tiefpass ×1,9, Auspuff ×1,4. Aufnahme Prüfstand (Bus Motor): Helligkeit (Schwerpunkt) M4 CSL 376 Hz, M2 G87 371,
  E46 520, GT3 550, Turbo S 368 (mehr Bass, Turbo über 4 kHz), Boxster 270; halbe Zündfrequenz gegenüber der
  Zündfrequenz: GT3 −6,8 dB, Boxster −6,0 dB (Brabbeln), Turbo S −17,6, Reihensechser −13 bis −22. Innen: GT3 448 Hz
  gegen M4 CSL 269 Hz (Heckmotor klingt im Cockpit näher).
- Hecklichter: Leuchten-Materialien, die vorne und hinten vorkommen (GT3 `LightA`, M2 `LightB`), gehören auch zu
  `taillight_materials`, sonst behalten sie hinten das weiße Original. Blinkerpunkte ohne Profil: geschätzt.
- Doppelte Autos: Eigene Autos mit demselben Sketchfab-Link (asset.extras.source) wie ein Garagen-Auto zeigt die
  Garage nicht (`CustomCars.source_url`, `Garage._is_built_in`). Die Porsche in „Eigene Autos“ bleiben liegen.
- Lizenzen: GT3, Turbo S, Boxster CC BY-NC-SA, E46 CC BY-NC (nur Vollversion), M2 G87 CC BY (auch Download).

## Eigene Autos (GLB-Dateien, 19.11.)

- Ablauf: GLB/glTF-Datei in den Ordner „Eigene Autos“ im Spieldaten-Ordner legen (Pausemenü > „Eigene Autos“ >
  „Ordner öffnen“, `OS.shell_open`), dort „Neu laden“. Das Auto erscheint in der Garage unter der Marke
  „Eigene Autos“ (Karten hinten angehängt), mit Knopf „Fahrwerte“ (Leistung 60–900 PS, Gewicht 700–3200 kg,
  Heck/Front/Allrad, „Vorne und hinten tauschen“). Werte gelten nur für dieses Auto.
- `custom_cars.gd` (`CustomCars`, Knoten in main.tscn vor der Garage): durchsucht den Ordner beim Start, lädt im
  `WorkerThreadPool` (`CarImportJob`): Dateianfang prüfen („glTF“ bzw. „{“, sonst gar nicht erst an Godot geben),
  `GLTFDocument.append_from_file`, Dreiecke zählen, über `max_triangles` (1 Mio., Test `--custommax=N`) mit
  `ImporterMesh.generate_lods` auf etwa `simplify_target` (60 %) vereinfachen, Szene bauen, erkennen, als
  `.cache/ID.scn` speichern. Kaputte Dateien: Toast „Eigenes Auto lässt sich nicht laden“ und „Fehler · …“ im Fenster.
  Testläufe ohne `--savedir` lassen den Ordner ganz weg (24.11.; sonst erkannten sie die Autos des Spielers bei
  jedem Lauf neu, weil Tests nichts speichern).
- Zwischenspeicher `Eigene Autos/.cache/`: `ID.cfg` (Stempel Größe:Änderungszeit:Fassung, Ergebnis der Erkennung,
  Fahrwerte) und `ID.scn`. Mit gültigem Stempel steht das Auto sofort in der Garage, das Modell lädt erst, wenn es
  gebraucht wird. Bilder darin als `PortableCompressedTexture2D` (WebP, Normalen verlustfrei,
  `keep_compressed_buffer = true`, sonst speichert Godot nichts und meldet beim Laden „tex is null“): Test-E30 305 MB
  → 20 MB. `CACHE_FORMAT` erhöhen, wenn sich der Aufbau ändert (dann wird neu erkannt).
- Erkennung (`car_analysis.gd`, `CarAnalysis.analyze`): Länge längs x statt z → 90° drehen; Räder nach Namen
  (wheel, tire, rim, felge …; Teile mit allen vier Rädern werden nach Ecken geteilt) oder Form (4 runde, gleich
  große Teile unten in den Ecken); Lack nach Namen (paint, lack, body color, livery, sonst größte farbige Fläche),
  Glas nach Namen oder Transparenz, Schein- und Rückleuchten nach Namen (ohne Bremsscheiben-Materialien, „red glass“
  = Rücklicht); vorne = Seite mit Scheinwerfern bzw. Frontscheibe → sonst 180° drehen; Maßstab 1, wenn die Länge
  2,6–6,5 m ist, sonst der glatte Faktor (10, 100, 1000 …), mit dem sie dort landet, sonst auf 4,4 m. Ohne erkannte
  Räder: geschätzte Ecken (`estimated_corners`, ±31 % der Länge). Reifen um eine Bremsscheibe (bis doppelt so groß,
  gleiche Achse) zählen zum Rad. Allgemeine Leuchten („MAT_Light“, ohne vorne/hinten im Namen) gelten als Scheinwerfer
  und Rücklicht, wenn mindestens 60 % ihrer Punkte im vorderen oder hinteren Drittel liegen; CarModel lässt sie vorne
  weiß, hinten rot leuchten. Glas über den Leuchten (in der Leuchten-Zone, ab 70 % der halben Länge, und nicht höher als
  die Leuchten) wird bei eigenen Autos klar (`CarModel.lamp_zone`), sonst verdeckt das getönte Scheibenglas die Lichter.
- Name aus dem Dateinamen: „2022_porsche_911_gt3_992“ → „2022 Porsche 911 GT3 992“ (kurze Kürzel mit Ziffer oder
  ohne Selbstlaut groß).
- Fahrwerte nach Art (Kleinwagen/Limousine/Sportwagen/SUV aus Länge, Höhe, Bodenfreiheit): Vorlage E30, E92,
  M4 CSL bzw. F90 (Fahrwerk, Getriebe, Klang), darüber Leistung, Gewicht, Antrieb, Maße, Lackfarben.
- Getestet mit dem M4 CSL (CC BY, aus assets kopiert) und zwei Testdateien aus `tools/make_test_cars.gd`
  (E92 um 90° gedreht in cm, E30 als ein einziges Mesh, eine kaputte Datei): alle richtig herum, richtig groß,
  Lack erkannt; in Editor und Download-App gleich.
- Echte Sketchfab-Modelle (23.11., von Nick geladen, CC BY-NC-SA 4.0: nur lokal, nie ins Repo oder in eine App):
  Porsche 718 Boxster GTS (91.000 Dreiecke, 48 Meshes) und 911 GT3 992 (236.000 Dreiecke, 1630 Meshes, im Modell
  1/100 so groß). Erkannt: beide richtig herum, Sportwagen, Lack, Glas, Lichter vorne und hinten; 911 mit Faktor 100
  genau 4,58 m lang, Radstand 2,45 m (echt 4,573 / 2,457 m); Boxster 4,41 m, Radstand 2,46 m (echt 4,379 / 2,475 m),
  Radradius 0,34 m. Vorher: Boxster-Räder nur als Bremsscheiben erkannt (Radius 0,22 m), Lichter fehlten bei beiden,
  911 auf 4,40 m statt echter Größe, rotes Rücklichtglas als Scheibe, Boxster-Rücklichter unter getöntem Glas dunkel.
  FPS (Hoch, Autobahn, 20 s, Mac auf Akku, nur zum Vergleich): M2 68,7 / 79,4, 911 GT3 79,7 / 77,5 (kein Unterschied).

## Prüfstand

- Prüfstand (`dyno.gd`, `Dyno`, Garage > Prüfstand): eigene 3D-Welt (SubViewport), im Code gebaut:
  Sichtbeton, Glasfront, LED-Bänder (leuchtend, Glow), glänzender Boden (SSR), Grube mit je zwei
  Rollen unter den angetriebenen Rädern (Allrad vorne und hinten), Gebläse, Absaugschlauch,
  Bildschirm mit Drehzahl/PS. Messlauf: Vollgas im 4. Gang von 2000/min bis zum Begrenzer,
  Drehzahlanstieg = Drehmoment × 0,85 × Übersetzung² / (Radradius² × Masse) (wie eine Rolle mit der
  Masse des Autos), dann Gas weg (Pops, Flammen an den Endrohren). Der echte Motorsound läuft dabei
  (`EngineSound` mit `PROCESS_MODE_ALWAYS`, Drehzahl/Gas vom Prüfstand). Diagramm: PS (durchgezogen)
  und Nm (gestrichelt) aus `Car.torque_curve`, die letzten drei gemessenen Autos übereinander mit
  Legende. Gespeichert pro Auto in `[pruefstand]`, Testläufe nur im Speicher.
- Gemessen (Prüfstand): SL 65 670 PS bei 5400 / 1000 Nm ab 2200 (Lauf 14,3 s), M4 CSL 551 PS bei
  6200 / 650 Nm (7,5 s), C 63 517 PS bei 6800 / 620 Nm bei 5200 (14,1 s), M2 411 PS / 550 Nm (12,3 s).

## Reset (Taste R) und Sicherheitsnetz (13.11.)

- `car_reset.gd` (`CarReset`, Knoten „CarReset“ in main.tscn, übernimmt die Taste R von `car.gd`
  über `Car.external_reset`). Merkt sich alle 0,1 s sichere Stellen (alle vier Räder auf einer
  Straßen-Kollision mit Meta `road_segment`, Auto aufrecht, nicht im Portal: `tunnel_cover` 0,02–0,98
  ausgeschlossen, innerhalb der Fahrbahn mit 0,6 m Rand, auf Brücken 1,2 m), alle 4 m eine, höchstens
  80 (320 m). Ausrichtung = Richtung der Straße, wie das Auto fuhr.
- R: Steht das Auto auf der Straße (Strahl 4 m nach unten trifft Straße oder Kreuzung) und fährt
  langsamer als 3 m/s, wird es am Platz aufgerichtet (Blickrichtung bleibt). Sonst geht es zur neuesten
  gemerkten Stelle, die mindestens 10 m (`back_distance`) vor der letzten sicheren liegt, ohne Tempo,
  0,6 m darüber; neuere Stellen werden vergessen (ein zweiter Reset geht weiter zurück). Danach 3 s
  Sperre (`cooldown`), Meldungen im HUD („Zurück auf die Straße“, „Aufgerichtet“, „Reset gesperrt“).
- Sicherheitsnetz: alle 0,25 s, wenn das Auto mit mehr als 3 m/s fällt und ein Strahl 2,5 km nach unten
  nichts trifft (unter das Gelände gefallen) → sofort zurück auf die Straße. Der Wasser-Manager nutzt
  nach 3 s im Wasser ebenfalls `back_to_road()`. `fall_limit_y` in car.gd bleibt als letzte Reserve.
- Test: `--bench=30 --resettest` (Fotos `reset_vorher`/`reset_nachher`). Ergebnis 13.11.: im Hang 22 m
  neben der Straße → R → 14 m vor der Abkommstelle auf der Fahrspur, 0 km/h; R in der Sperre blockiert;
  auf dem Dach → aufgerichtet am Platz; 40 m unter das Gelände → sofort zurück auf die Straße.
