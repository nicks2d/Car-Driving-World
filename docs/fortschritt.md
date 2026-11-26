# Fortschritt im Detail

Die Kurzfassung steht in der CLAUDE.md. Hier die ursprüngliche Meilenstein-Liste und alle
erledigten Aufgaben in der Reihenfolge, in der sie gebaut wurden.

## Meilensteine (ursprünglicher Plan)

1. Auto mit guter Fahrphysik auf flacher Ebene, Kamera folgt
2. Endloses Terrain aus Noise in Chunks, mit Kollision
3. Himmel, Sonne, Tag-Nacht-Wechsel, Schatten, Nebel
4. Prozedurales Straßennetz, das sich ans Gelände anpasst
5. Wasser: Seen, Flüsse, Brücken
6. Vegetation: Bäume, Gras, Felsen (MultiMesh, LOD)
7. Echtes Automodell, Scheinwerfer, Rücklichter, Motorsound
8. Grafik-Politur und Qualitätsstufen, FPS-Anzeige, Einstellungsmenü
9. Verkehr (KI-Autos auf den Straßen) und kleine Orte

## Erledigt

- [x] Meilenstein 0: Setup geprüft
- [x] Meilenstein 1 (Feinabstimmung der Fahrwerte nach Nicks Probefahrt möglich)
- [x] Meilenstein 2 (Terrain, Horizont-Ring, FPS-Anzeige, Screenshot-Werkzeug)
- [x] Meilenstein 3 (Himmel-Shader, Tag-Nacht, Nebel, Schatten, MetalFX)
- [x] Meilenstein 4 (Straßennetz mit Serpentinen, Geländeanpassung, Start auf Straße)
- [x] Meilenstein 5 (Flüsse, Seen, Wasser-Shader, Brücken, Auto im Wasser)
- [x] Meilenstein 6 (Bäume, Büsche, Felsen, Gras mit Wind, Stamm-Kollision)
- [x] Meilenstein 7 (BMW M2 Competition: Modell, Antrieb, Licht, Spuren, Rauch, Sound)
- [x] Extra: Autoauswahl mit Garage (5 BMW, Profile, Showroom, Sound pro Motor)
- [x] Extra: Minimap mit Navi (Kartenkacheln, Route über Orts-Graphen, Abbiege-Hinweise)
- [x] Extra: Wetter und Jahreszeiten (6 Wetterlagen, Regen mit SSR, Talnebel, Schnee, 4 Jahreszeiten)
- [x] Extra: Tunnel (statt verworfener Abschnitte, Röhre mit Lampen, Portale, Hall, Augen-Anpassung)
- [x] Extra: HUD im Glas-Stil, Garage in der Welt
- [x] Extra: Autobahn ohne Tempolimit (Anschlussstellen, Schilderbrücken, Leitpfosten, Navi)
- [x] Extra: Aussichtspunkte (Parkbucht, Schild, Entdecken, Karte, Sammlung) und Fotomodus
- [x] Extra: Pops & Bangs mit Flammen, Turbo-Pfeifen mit Ladedruck, Abblasventil
- [x] Extra: Regenbogen, Wolkenschatten, Polarlicht
- [x] Extra: Tunnel-Bug behoben, mehr Grip (Grip-Stufen), Blinker/Warnblinker/Hupe
- [x] Extra: Anschlussstellen an jedem Stützpunkt, Raststätten mit Tankstelle und Rasthof
- [x] Extra: Drei neue Garage-Autos (M4 CSL, SL 65, C 63) mit Marken-Reitern
- [x] Extra: Verkehr mit echten Modellen, Verzögerungs- und Beschleunigungsstreifen
- [x] Extra: Raststätten neu (Tankstellen-Modell, Pkw-/Lkw-Plätze, Inseln, geparkte Fahrzeuge)
- [x] Extra: Wände in langen Tunneln behoben (Horizont-Ring, Schürzen, Vegetation), Prüfwerkzeug erweitert
- [x] Extra: Tempolimits mit Verkehrszeichen und Schilder-Erkennung im HUD, KI und Navi halten sich daran
- [x] Extra: Tempomat mit Abstandsregelung (ACC, 4 Stufen, Warnung, Limits übernehmen)
- [x] Extra: Lichthupe und spontane Rennen gegen KI-Autos, Vorbeifahrt-Geräusche
- [x] Extra: Fenster runter, Wunschkennzeichen, Pfützen mit Fontäne, Herbstlaub
- [x] Extra: Werkstatt mit Leistungsprüfstand (Messlauf, PS-/Nm-Diagramm, Vergleich von 3 Autos)
- [x] Extra: Talsperren mit Staumauer und Stausee, Wasserfälle mit Becken, Gischt und Rauschen
- [x] Extra: Bogen- und Hängebrücken als Landmarke, Badestellen, Campingplätze und Boote an Seen
- [x] Extra: Mondphasen, Sternschnuppen, Lichtverschmutzung (dunkle Nächte fern von Orten)
- [x] Extra: Entdecker-Karte mit Nebel (Sichtlinien von Aussichtspunkten), Orte-Sammlung in der Garage
- [x] Extra: Autopilot (Autopilot auf schönen Strecken, Kamera mit Schnitten wie im Film)
- [x] Extra: Mac-App „Car Driving World“ (Logo, Startbild, Build-Skript, gleiche Spielstände)
- [x] Extra: README auf Englisch mit allen neuen Funktionen und Bildern, GitHub aktualisiert
- [x] Meilenstein 8 (Pausemenü, Einstellungen mit 5 Reitern, Qualitätsstufen, Tastenbelegung, Audio-Busse)
- [x] Meilenstein 9 (Dörfer mit Häusern, Ortsschildern, Laternen; Verkehr mit KI-Autos)
- [x] Aufräumen: CLAUDE.md nach docs/ aufgeteilt (13.11.)
- [x] Testlauf tools/test.sh (Selbsttest mit allen Modi) und Welt-Prüfer tools/world_check.gd (13.11.)
- [x] Teil 3–7 (13.11.): Straßen-Bugs und breitere Rampen, Tunnel-Deckel, Reset, Kennzeichen, Autos in der App
- [x] Teil 1 (16.11.): Cockpit- und Ego-Sicht (Tab) mit drehendem Lenkrad, eigenem Kombiinstrument,
  Rückspiegeln mit Kamera, Kopfbewegung, Innenraum, Regentropfen auf den Scheiben
- [x] Teil 2 (16.11.): Verfolger-Kamera mit Feder und Blick in die Kurve, Sichtfeld 65–75°, Karosserie
  nickt und wankt, Kollisionen mit Funken, Schleifen, Schlag und Kamera-Ruck
- [x] Teil 3 (16.11.): Blinker im Glas der Modelle (Spiegelblinker bei F90 und M4 CSL), Begrüßungslicht
  mit Motorstart in der Garage, Scheinwerfer mit Projektor-Bild (Abblend- und Fernlicht)
- [x] Teil 4 (16.11.): 2WD-Modus für beide M5 (Taste U, Drift 4° → 30°), Zurückspulen bis 10 s mit Verkehr
- [x] Teil 5 (17.11.): Regentropfen auf Lack und Scheiben, Schnee auf dem Auto, vereiste Scheiben am kalten
  Morgen, weicher Kontaktschatten unter eigenem Auto und Verkehr
- [x] Teil 6 (17.11.): Motorsound 48 kHz, Limiter, Signalton mit Ducking bei Ansagen, Hall der Umgebung,
  Pegel per Messung angeglichen
- [x] Teil 1 (17.11.): Vorfahrt an Kreuzungen (Raute, Vorfahrt gewähren, Stopp, Haltelinien, KI wartet),
  Verkehr nach Uhrzeit mit Berufsverkehr und Stau vor Anschlussstellen
- [x] Teil 2 (17.11.): Tunnel-Ausstattung (Notrufnischen, Fluchtweg-Schilder, Ventilatoren, Pannenbuchten,
  Tunnelname am Portal)
- [x] Teil 3 (17.11.): Bäume in drei Stufen (detailliert, mittel, Impostor), weiche Übergänge zwischen den
  Detailstufen, Baumgruppen, Lichtungen, Waldränder, Schilf und Steine am Ufer
- [x] Teil 4 (17.11.): Fels ohne sichtbare Wiederholung, Grasrand am Bankett, Reifenspuren, Flickstellen,
  Kuppen und Senken ausgerundet (bei 250 km/h kein Abheben mehr)
- [x] Teil 5 (17.11., teilweise): Ruckler-Suche pro Bild, Gras und Bäume ruckeln weniger beim Nachladen,
  Shader vorher übersetzen, dünne Teile in der Ferne ausgeblendet. Occlusion Culling noch nicht.
- [x] Teil 1 (17.11.): Ladebildschirm mit wechselnden Bildern, echtem Ladestand und Tipps, weiche
  Animationen in Menüs und HUD, Meldungen ohne Überlappung, Tastenhilfe (abschaltbar)
- [x] Teil 2 (17.11.): Version 1.0.0 (Pausemenü, App-Info), CHANGELOG.md aus der Git-Geschichte, Fenster
  „Was ist neu“ einmal pro Version, Git-Tag v1.0.0
- [x] Teil 3 (17.11.): Mac-App in zwei Varianten: Vollversion in /Applications, Download-Version nur mit
  CC-BY-Modellen (ZIP mit Credits und Lizenzen), Garage zeigt nur vorhandene Autos, Credits nur vorhandene Modelle
- [x] Teil 4 (17.11.): README mit Download-Abschnitt und Version 1.0, Push, Release v1.0.0 auf GitHub mit der
  Download-Version (https://github.com/nicks2d/Car-Driving-World/releases/tag/v1.0.0)
- [x] Teil 1 (18.11.): Hänger beim Laden untersucht (erster Start einer neuen App: macOS übersetzt die Grafik,
  Balken stand bei 40 %), Lade-Wächter mit Bericht und Selbsthilfe, Shader-Vorbereitung im Balken, Start im
  400-m-Umkreis und mit 8 Straßen-Aufträgen: Startpunkt (0, 0) 10,0 s → 4,6 s, 50/50 Starts in Editor und App
- [x] Teil 2 (18.11.): Ego-Sicht ohne Spiegelbild (verschwommenes Glas, Rückkamera ruht), „Chill-Modus“ überall
  in „Autopilot“ umbenannt, Benchmark-Fahrer im Code „Testfahrer“
- [x] Teil 3 (18.11.): Spielstand beim Beenden und alle 3 Minuten, Weiterspielen am gleichen Ort, „Am Startpunkt neu
  beginnen“, alle Speicherdateien mit Versionsnummer, Umwandlung von 1.0, kaputte Dateien gesichert und ersetzt
- [x] Teil 4 (18.11.): Englische Version (Sprachschalter, beim ersten Start nach System; 338 Texte; Welt bleibt
  deutsch), Navi-Sprachansagen mit der Systemstimme, englischer Changelog, neue Ladebilder ohne HUD
- [x] Teil 5 (18.11.): Controller (Xbox, PS, Switch): analoges Lenken mit Totzone und Empfindlichkeit, Gas/Bremse
  auf den Abzügen, Umsehen mit dem rechten Stick, Vibration, alle Menüs bedienbar, Belegung änderbar, Symbole in der
  Tastenhilfe
- [x] Teil 6 (19.11.): Eigene Autos: GLB-Dateien im Ordner „Eigene Autos“ (Pausemenü öffnet ihn), Laden im
  Hintergrund, Erkennung von Maßstab, Richtung, Rädern, Lack, Glas und Lichtern, Fahrwerte nach Art und in der Garage
  änderbar, Vereinfachen ab 1 Mio. Dreiecken, Zwischenspeicher mit gepackten Bildern, freundliche Meldung bei
  kaputten Dateien, auch in der Download-App
- [x] Eigene Autos mit echten Sketchfab-Modellen (23.11.): Porsche 718 Boxster GTS und 911 GT3 geprüft; Erkennung
  verbessert (Reifen um Bremsscheiben, allgemeine Leuchten vorne/hinten, rotes Glas als Rücklicht, glatter Maßstab
  ×100, klares Glas über den Leuchten, Namen wie „GT3“)
- [x] Teil 1 (24.11.): Scheibenwischer mit Regensensor (Intervall, Stufe 1/2, auch bei Schnee; Tropfen werden
  weggewischt), Tacho im Stil des Autos in HUD und Kombiinstrument (6 Stile, eigene Autos nach Baujahr, Glas
  umschaltbar), Kassetten-Klang für Musik im E30 vorbereitet (noch keine Musik); Testläufe ohne eigene Autos
- [x] Teil 2 (24.11.): Innen- und Außenklang (innen gedämpfter Auspuff, Getriebeheulen, Abrollen; offene Fenster
  dazwischen; gemessen außen −20,1 / offen −23,1 / innen −25,1 dB), Hall-Fehler bei offenem Fenster behoben,
  Burnout mit durchdrehenden Hinterrädern, Rauch, Quietschen und Gummifleck
- [x] Teil 3 (24.11.): KI reagiert auf den Spieler: Hupe beim Schneiden und an der Kreuzung, Bremstipper beim
  Drängeln, Lichthupe von hinten, Platz machen auf der Autobahn; Fahrertypen gelassen/normal/eilig, selten
- [x] Teil 4 (25.11.): Lichtflecken unter Straßenlaternen (Decals) in Dörfern, an Raststätten, auf Staumauern und
  Brücken (dort neue Laternen), bei Nässe heller; Fernsicht mit dichterem Fernnebel und Tal-Dunst (Luftperspektive)
- [x] Teil 5 (26.11.): Gras bis 110 m (Ultra 150) mit 32-m-Feldern und weichem Ausdünnen je Büschel, Wiesenblumen je
  Jahreszeit (Gruppen und Wegrand), Laub fällt im Herbst aus den Kronen, Blütenblätter und Pollen im Frühling,
  Kaminrauch im Winter (Kamine auf den Häusern), Steinschlagnetze an tiefen Einschnitten der Passstraßen, tiefe
  Einschnitte als Fels (ohne Gras)
- [x] Teil 6 (26.11.): Changelog 1.1.0 (Deutsch und Englisch) um Teil 1–5 ergänzt, fehlende Überschrift 1.0.0
  wiederhergestellt, beide Apps gebaut (voll 345 MB in /Applications, Download-ZIP 129 MB), Testlauf mit beiden OK
- [x] Teil 1 (26.11., Version 1.2): HUD wieder mit dem Glas-Tacho für alle Autos, Kombiinstrument bleibt im Stil des
  Autos; Schalter „Tacho“ weg (einstellungen.cfg Version 3 löscht ihn); Kassettenklang hängt am Auto
  (`CarProfile.cassette_radio`, E30)
- [x] Teil 2 (26.11.): Fünf neue Autos (911 GT3, 911 Turbo S, 718 Boxster GTS mit Stoffverdeck, M2 G87 ADRO, M3 E46),
  Marke „Porsche“, Prüfwerkzeug `tools/new_car.gd` und Ablauf „Neues Auto einbauen“, Boxer-Klang, Heckmotor innen,
  Kombiinstrumente `porsche`/`e46`, Skelett-Modelle gebacken, Blinker geschätzt, doppelte eigene Autos ausgeblendet
- [x] Teil 3 (26.11.): Heißluftballone an klaren Morgen über größeren Tälern (Brenner leuchtet und faucht),
  Segelflieger an sonnigen Nachmittagen über Kämmen, Schleppflugzeug mit Seil und Brummen; alles aus Seed und Uhrzeit
- [x] Teil 4 (27.11.): Routenvorschläge in der Karte (Panorama-, Seen-, Dörfer-, Tunneltour, Autobahn-Etappe, abends zum
  Sonnenuntergang) mit Vorschau, Navi mit Stationen, Anzeige der nächsten Station und Zusammenfassung am Ende
- [x] Teil 5 (27.11.): Neue Welt würfeln oder eingeben (Pausemenü), Fortschritt je Welt (1337 wie bisher), alle
  Zufallsquellen am Welt-Seed, `--seed=N`, Welt-Prüfer mit 0, 1, 2147483647 und 4242
