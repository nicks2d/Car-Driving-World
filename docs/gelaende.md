# Gelände, Horizont-Ring, Vegetation

## Welt-Formel und Rauschen

- Welt-Formel: `scripts/world_gen.gd` (Resource, im Inspector am Main-Node). Seed 1337.
  Höhe = Talboden (großräumig 60–180 m) + Relief (Hügel + Bergketten bis ~1.900 m).
  Flüsse = Null-Linien eines Rauschens, das Relief wird dort zum Tal abgesenkt.
  Seen = höchstens einer pro 2,5-km-Zelle, Wasserhöhe knapp unter dem tiefsten Randpunkt.
- FastNoiseLite-Falle: Domain Warp hat standardmäßig 5 Stufen mit Faktor 6, das macht
  das Gelände aus der Nähe stachelig. Deshalb `domain_warp_fractal_octaves = 2`.

## Kacheln, Detailstufen, Laden

- Terrain: Kacheln à 256 m, Detailstufen mit 2/4/8/16 m Raster (Grenzen 450/900/1500 m),
  Sichtweite 2 km, Kollision (HeightMapShape3D, skaliert) bis 320 m. Berechnung im
  WorkerThreadPool, max. 2 Kacheln pro Bild einbauen. Schürzen gegen LOD-Lücken.
- Laden in Fahrtrichtung: Gelände-Kacheln und Straßen werden vom Punkt 3 s Fahrweg voraus
  (höchstens 400 m) aus sortiert, fehlende Kacheln vor feineren Detailstufen; ab 150 km/h
  rechnen 8 statt 6 Kacheln gleichzeitig (`lookahead_seconds`, `fast_parallel_jobs`).
- Sprünge (Reset, Teleport, > 50 m in einem Bild): Fehlt dort Gelände oder liegt der Ring noch
  nicht passend, zeigt `game.gd` den Ladebildschirm und hält das Auto fest, bis alles da ist.
- Gelände-Kacheln warten, bis alle Straßen in ihrer Nähe berechnet sind.

## Horizont-Ring

- Horizont-Ring 0,4–26 km (110 × 720 Punkte). Er versinkt im Shader nur dort, wo schon
  Gelände-Kacheln liegen (`TerrainManager.chunk_mask`, 32 × 32 Pixel = Kacheln um das Auto,
  wird bei jeder fertigen/gelöschten Kachel neu gezeichnet). Am inneren Rand eine Schürze bis
  -400 m. Früher sank er stur im Umkreis von 1,5 km um die Kamera, mit offenem Innenrand bei
  1,2 km: Fehlten die Kacheln noch, hing dort ein „schwebender Felsbogen“ in der Luft.
  Ab 700–1500 m blendet der Terrain-Shader auf die Durchschnittsfarben der Texturen um,
  damit Kacheln und Ring gleich aussehen.

## Gelände an Straßen

- Gelände an Straßen (`road_query.gd`): Fahrbahn ist immer „hart“, daneben Böschung mit
  Neigung 0,65; bei mehreren Straßen müssen alle Höhenbereiche gleichzeitig gelten
  (sonst Wände zwischen Serpentinen-Ästen).
- Gelände: Böschungs-Halbkreise an Stückenden entfallen, wenn in ihrer Reichweite eine Brücke
  oder ein Tunnel beginnt (sonst Erdbuckel quer über der Fahrbahn am Brückenanfang).
- Erdbuckel am Brückenanfang (behoben, z. B. Landstraße bei (510, 330), Fluss): Stücke ganz auf einer
  Brücke verändern das Gelände nicht (darunter bleibt Tal/Fluss), hatten aber auch keine Obergrenze.
  Lag das Ufer höher als die Fahrbahn, ragte es durch. Jetzt gilt dort eine Obergrenze
  (`RoadQuery._bridge_ceiling`): Plattenunterseite (1,4 m) − 0,3 m, seitlich mit der Böschungsneigung
  ansteigend, nur entlang der Brücke (± 2 m über die Stückenden), nicht über ihre Enden hinaus
  (sonst würde sie am Tunnelportal in den Berg schneiden). Tunnel-Prüfwerkzeug danach: 0 Stellen.
  Der Test-Autopilot fährt dort jetzt mit 89 km/h durch. An der Kreuzung Mühlingen (945, 600)
  schneidet er die Kurve und bleibt manchmal hängen (Autopilot, keine Straßen-Sache).

## Vegetation

- Vegetation (M6): Modelle werden im Code gebaut (`vegetation_meshes.gd`), weil Poly Havens
  Bäume Millionen Dreiecke haben und Kenney Comic-Stil ist. Fichte ~180, Laubbaum ~150
  Dreiecke, ferne Versionen ~15. Bäume/Büsche/Felsen verteilt die Gelände-Kachel im
  Hintergrund (festes Zufallsraster pro Kachel, deterministisch), MultiMesh pro Art und Kachel,
  bis Detailstufe 2 (~1,5 km), Schatten nur Detailstufe 0. Gras: `grass_manager.gd`,
  16-m-Felder bis 56 m ums Auto, 3 Büschel/m².
- Bäume/Büsche/Felsen halten Abstand zur Straße nach Kronenradius (+ Böschungskante), wachsen
  nicht unter Brücken, auf Kreuzungen oder wo das Gelände für die Straße verändert wurde.
  Höhe exakt wie im Mesh (zwei Dreiecke pro Quadrat), Stämme sinken am Hang etwas ein.
- Vertex-Farben kommen im eigenen Shader unverändert an (kein sRGB → linear). Deshalb rechnet
  `foliage.gdshader` sie selbst um, sonst sind die Bäume knallgrün.
- Bäume in drei Stufen (17.11.): nah sehr detailliert (`VegetationMeshes.conifer_near`: Stamm mit Rinde,
  12 Astetagen aus je 7–11 hängenden Zweigbüscheln; `broadleaf_near`: Stamm, 5 Hauptäste mit Seitenästen, 16
  Blattbüschel), in Detailstufe 0 pro 128-m-Viertel getrennt, nah bis 170 m, dann gerastert (35 m) zur
  mittleren Version (die bisherige nahe). Schatten wirft ein eigener, unsichtbarer Satz der mittleren
  Version (gleiche Kosten wie vorher). Ab Detailstufe 2 Impostoren (`tree_impostors.gd`): Beim Start wird
  jede Baumart in einem eigenen SubViewport aus 8 Blickwinkeln (leicht von oben) in ein Bild gezeichnet
  (Farbe und Normalen, je 192 × 256 pro Winkel), ferne Bäume sind ein Viereck zur Kamera mit dem passenden
  Bild (zwei nächste überblendet, `shaders/impostor.gdshaderinc`, mit Jahreszeit, Schnee, Wind, kahl im
  Winter). Rinde: UV.x = 1 an Stamm und Ästen, der Shader zeichnet Furchen. Stolperfallen: Bei MultiMeshes
  enthält MODEL_MATRIX im Fragment-Teil nicht die Drehung des Exemplars (über Varyings weitergeben); die
  Normalen-Bilder ohne `source_color` lesen (mit sRGB-Umrechnung zeigten sie nach unten, ferne Bäume waren
  fast schwarz); durchsichtige Ränder mit `fix_alpha_edges` füllen (sonst färben die Mipmaps dunkel).
- Weiche Übergänge: Wechselt eine Kachel die Detailstufe, blenden die alte Gelände-Kachel und ihre Pflanzen
  0,6 s gerastert aus (`terrain_fade.gdshader`, `foliage_fade.gdshader`, `impostor_fade.gdshader` mit
  `fade_out` pro Knoten), statt sofort zu verschwinden. Discard nur in diesen Varianten.
- Natürlichere Verteilung (`terrain_chunk_job.gd`): Wald in Gruppen und mit Lichtungen (`WorldGen.groves`,
  Rauschen mit ~65 m Abstand), am Waldrand viel mehr Büsche und junge Bäume (28–55 % der Höhe), auf freien
  Wiesen einzelne große Laubbäume. Ufer: eigenes 3-m-Raster nur an Kacheln mit Wasser in der Nähe: Schilf
  in Gruppen (34 Halme mit Kolben, auch im flachen Wasser bis 0,45 m tief) und Ufersteine; vorher 5–20,
  jetzt 110–160 Schilfbüschel pro Kachel am See. Schilf und Büsche nur bis Detailstufe 1.
- Kollision von Stämmen/Felsen direkt über den PhysicsServer, ein Körper pro 64 × 64 m.
  Ein Körper mit 1000 Formen kostete 33 ms (Ruckler), so sind es ~3,5 ms pro Kachel.

## Gras weiter, Wiesenblumen, Fels an Einschnitten (26.11.)

- Gras (`grass_manager.gd`, `grass.gdshader`): Radius 110 m auf „Hoch“ (vorher 56), dichter (3,5 Büschel/m²),
  Felder 32 m (statt 16: viel weniger Draw-Calls, das hat die längere Sichtweite bezahlt). Ausdünnen weich: Jedes
  Büschel hat einen Rang (Zufall 0–1 im Instanz-Wert), der Shader zeigt je Entfernung nur die vorderen Ränge
  (bis `full_distance` 12 m alle, bis 55 % des Radius auf 10 %), dazu wird jedes Feld nur mit dem Anteil gebaut,
  den es noch braucht (Stufen 100/70/50/35/25/16/12/10 %), und dichter neu gebaut, wenn man näher kommt. Ferne
  Felder (ab 28 m) bekommen ein leichteres Büschel (5 statt 7 Halme). Gras-Stufen (`GRASS_LEVELS`): Wenig 70 m/2,5
  (Niedrig), Normal 110/3,5 (Mittel, Hoch), Viel 150/4,5 (Ultra). Messung (Akku, gleicher Mac, Bild auf 60
  begrenzt): Gras allein alt 60,1/59,8 FPS, neu 60,5/60,0; ganzer Teil 5 im Herbst (`--bench=30 --quality=hoch
  --season=autumn`) alt 59,8/59,6, neu 59,9/59,9.
- Wiesenblumen (`flowers.gdshader`, `VegetationMeshes.flower`): Löwenzahn, Mohn, Margerite als eigenes MultiMesh
  je Feld bis 65 m. Gruppen (0–3 je 32-m-Feld, eine Art, 70–150 Blumen auf 2–4,5 m) und einzeln am Wegrand
  (1–3,5 m neben der Fahrbahn). Blüten 0,5–0,85 m hoch (über dem Gras), Köpfe aus der UV-Form geschnitten.
  Welcher Anteil blüht, entscheidet der Shader nach Jahreszeit (Frühling viel Löwenzahn, Sommer Mohn und
  Margeriten, Herbst 12 %, Winter unter Schnee keine). Foto: `--season=summer --pos=-592,466 --heading=240
  --cam=-590,470,1.8 --lookat=-680,420` (Gras hängt am Auto: für Fotos `--pos` nahe an `--cam`).
- Fels an tiefen Straßeneinschnitten: `TerrainChunkJob` schreibt in Alpha der Punktfarbe, wie tief die Böschung
  ins natürliche Gelände schneidet (ab 3 m, voll ab 8 m); `terrain.gdshaderinc` zeigt dort Fels. Gras und
  Blumen wachsen dort nicht (`GrassJob._find_rock`, 4-m-Raster, gleiche Grenze 4,5 m).

## Felswände und Straßenrand (17.11.)

- Fels (`terrain.gdshaderinc`): weiter triplanar (drei Projektionen nach der Normalen gewichtet), dazu gegen
  Wiederholung dieselbe Textur noch einmal gedreht und 2,7-mal größer, beide nach einem Rauschen gemischt;
  Helligkeit in groß (Schichten, schräg in der Höhe) und klein. Projektionen mit unter 2 % Gewicht werden
  übersprungen (spart Texturzugriffe). Foto: `--pos=-1562,-8360 --cam=-1575,-8395,2 --lookat=-1610,-8430,12`.
- Straßenrand (`road.gdshader`): Das Bankett geht mit einer weichen, wellig verlaufenden Kante (Rauschen
  entlang der Straße, 23 m und 4 m) in Gras über, gleiche Textur und Farbe wie das Gelände (RoadNetwork gibt
  sie beim Start weiter), mit Jahreszeit. Reifenspuren dunkler (20 statt 12 %) und etwas glatter, mit
  Unterschieden entlang der Straße. Flickstellen: in 30 % der 37-m-Abschnitte ein Rechteck aus frischem,
  dunklem Asphalt (3–12 m lang, eine Fahrbahnhälfte) mit Fuge. Foto: `--pos=-150,197 --edgeview`.
