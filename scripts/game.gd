class_name Game
extends Node3D
## Startet die Welt: richtet die Welt-Formel ein, sucht einen Startplatz für das Auto
## und lässt es erst losfahren, wenn das Gelände drumherum geladen ist.

## Name der App im Fenstertitel
const APP_TITLE := "Car Driving World"

## Die Welt-Formel mit allen Einstellungen (Seed, Bergeshöhe, ...)
@export var world_gen: WorldGen
@export var terrain: TerrainManager
@export var horizon: HorizonRing
@export var car: VehicleBody3D
@export var loading_screen: Control
@export var debug_tools: DebugTools
@export var day_night: DayNight
@export var garage: Garage
@export var map_tiles: MapTiles
@export var roads: RoadNetwork
@export var water: WaterManager
@export var grass: GrassManager
@export var weather: Weather
## Fenster „Was ist neu“ (einmal pro Version beim Start)
@export var whats_new: WhatsNew
## Spielstand (Weiterspielen, wo man aufgehört hat)
@export var save_game: SaveGame
## So nah an der gespeicherten Stelle muss die nächste Straße liegen, damit das Auto genau dort weiterfährt (m)
@export var resume_road_distance: float = 12.0

## Lade-Wächter: Geht der Ladebalken so lange nicht weiter, schreibt das Spiel einen Bericht ins Log und hilft
## sich selbst (Straßen neu rechnen, beim zweiten Mal das Auto trotzdem absetzen)
@export var stall_seconds: float = 20.0
## Erst so weit um den Startpunkt fertige Straßen abwarten; liegt darin eine Straße, kommt das Auto gleich
## dorthin (meist der Fall, viel schneller). Sonst so weit (start_road_radius).
@export var quick_road_radius: float = 400.0
@export var start_road_radius: float = 1200.0
## Notlösung: so lange auf eine Straße warten, dann das Auto trotzdem absetzen (Sekunden)
@export var place_timeout: float = 45.0

var world_is_ready: bool = false
var _car_on_road: bool = false
var _start_point: Vector2 = Vector2.ZERO
var _start_heading: float = 0.0
var _place_timer: float = 0.0
var _last_car_position := Vector3.ZERO
var _started: bool = false
var _warmup: ShaderWarmup
var _road_status: Dictionary = {"ready": false, "progress": 0.0}
## Im kleinen Umkreis lag keine Straße: jetzt im großen suchen
var _quick_failed: bool = false
## Wächter: Welt trotzdem starten (Gelände oder Fernsicht hingen)
var _force_ready: bool = false
## Spielstand: genau hierhin, wenn dort eine Straße ist
var _resume: Transform3D
var _has_resume: bool = false
var _load_value: float = 0.0
var _stall_timer: float = 0.0
var _stall_count: int = 0
## Startzeit: Zeitpunkte (ms seit Programmstart) der einzelnen Schritte
var _times: Dictionary = {}


func _ready() -> void:
	_times["engine"] = Time.get_ticks_msec()
	# Name der App (der Projektname „Endlose Welt“ bleibt, nach ihm heißt der Speicherordner user://)
	get_window().title = APP_TITLE
	# Welt: zuletzt gespielte bzw. --seed=N (SaveFiles hat sie beim ersten Lesen bestimmt)
	world_gen.use_seed(SaveFiles.current_world())
	world_gen.setup()
	var start_point := Vector2.ZERO
	var heading := 0.0
	if debug_tools.has_start_position:
		start_point = debug_tools.start_position
		heading = debug_tools.start_heading
	if debug_tools.time_of_day >= 0.0:
		day_night.time_of_day = debug_tools.time_of_day
		day_night.paused = true
	if debug_tools.volumetric_fog:
		day_night.set_volumetric_fog(true)
	# Tests fahren immer mit dem angegebenen Auto oder dem ersten (nicht dem gespeicherten)
	if debug_tools.car_id.begins_with("eigen_") and CustomCars.instance:
		# Eigenes Auto (muss schon einmal erkannt worden sein, siehe Eigene Autos/.cache)
		for profile in CustomCars.instance.profiles:
			if profile.id == debug_tools.car_id:
				car.apply_profile(profile)
	elif debug_tools.car_id != "":
		car.apply_profile(load("res://cars/%s.tres" % debug_tools.car_id))
	elif debug_tools.is_active() and garage and not garage.cars.is_empty():
		car.apply_profile(garage.cars[0])
	# Spielstand: dort weiter, wo man aufgehört hat (nicht in Testläufen, siehe SaveFiles)
	if not debug_tools.has_start_position and save_game:
		var state := save_game.start_state()
		if not state.is_empty():
			var saved: Vector3 = state["position"]
			start_point = Vector2(saved.x, saved.z)
			heading = state["heading"]
			_resume = Transform3D(Basis(Vector3.UP, deg_to_rad(heading)), saved)
			_has_resume = true
			print("Spielstand: weiter bei %s, Blick %d°" % [saved.round(), roundi(heading)])
		save_game.apply_world()
	_start_point = start_point
	_start_heading = heading
	car.freeze = true
	# Vorläufiger Platz, bis die Straßen in der Nähe berechnet sind
	car.teleport(find_start(start_point, heading), true)
	roads.start(world_gen, car)
	if map_tiles:
		map_tiles.world_gen = world_gen
	if weather:
		weather.world_gen = world_gen
		# Tests: festes Wetter (Standard klar, Sommer), damit Bilder und Messungen vergleichbar sind
		# (außer ein Spielstand im Prüf-Ordner --savedir hat das Wetter schon gesetzt)
		var from_save := _has_resume and debug_tools.weather_id == "" and debug_tools.season_id == ""
		if debug_tools.is_active() and not from_save:
			weather.set_debug(debug_tools.weather_id, debug_tools.season_id)
	# Vergleichsmessungen (DebugTools): ohne nahe Detail-Bäume bzw. ohne Impostoren
	if OS.get_cmdline_user_args().has("--nonear"):
		terrain.near_tree_distance = 0.0
	if OS.get_cmdline_user_args().has("--noimpostor"):
		terrain.use_impostors = false
	# Die Welt bleibt deutsch (Ortsnamen, Schilder, Tunnelnamen): keine automatische Übersetzung darin
	for world_node: Node in [roads, terrain, water, grass, horizon]:
		if world_node:
			world_node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	terrain.start(world_gen, car, roads)
	if debug_tools.stall_test:
		_start_stall_test()
	horizon.start(world_gen, car, terrain)
	water.start(world_gen, car, roads)
	grass.start(world_gen, car, terrain, roads)
	loading_screen.visible = true
	# Shader, die erst später gebraucht werden (Regen, Tunnel, Übergänge …), hinter dem Ladebildschirm übersetzen
	if not OS.get_cmdline_user_args().has("--nowarmup"):
		_warmup = ShaderWarmup.new()
		add_child(_warmup)
		# Auch die Materialien der Welt selbst: Beim ersten Start einer neuen App (oder nach einem Update)
		# übersetzt Godot sonst erst, wenn Gelände und Straßen erscheinen, und der Balken stünde still
		var extra: Array[Material] = []
		for material: Material in [terrain.terrain_material, terrain.water_material, terrain.foliage_material,
				terrain.rock_material, terrain.bare_tree_material, roads.road_material, roads.highway_material,
				roads.ramp_material, roads.parking_material, roads.bridge_material, roads.rail_material,
				roads.post_material, roads.reflector_material, roads.tunnel_material, roads.lamp_material,
				grass.grass_material, grass.flower_material(), water.water_material, roads.net_material(),
				(get_node("HotAirBalloons") as HotAirBalloons).material(), (get_node("Gliders") as Gliders).material()]:
			if material and not extra.has(material):
				extra.append(material)
		_warmup.start(get_viewport().get_camera_3d(), extra)
	# Die Garage öffnet sich, sobald die Welt geladen ist (siehe _process)


func _process(delta: float) -> void:
	var started := Time.get_ticks_usec()
	_timed_process(delta)
	FrameCosts.add("Spiel", started)


func _timed_process(delta: float) -> void:
	if world_is_ready:
		_check_for_jump()
		return
	roads.loading = true
	if not _car_on_road:
		_road_status = _start_road_status()
	_update_loading(delta)
	if not _car_on_road:
		_place_car_on_road(delta)
		return
	_note_time("strassen")
	var ground_ready := terrain.is_area_ready(car.global_position)
	if ground_ready:
		_note_time("gelaende")
	if (ground_ready and horizon.is_ready_at(car.global_position)) or _force_ready:
		_force_ready = false
		_note_time("fernsicht")
		world_is_ready = true
		roads.loading = false
		_print_start_time()
		_stall_timer = 0.0
		_stall_count = 0
		var screen := loading_screen as LoadingScreen
		if screen:
			screen.finish(not debug_tools.is_active())
		else:
			loading_screen.visible = false
		car.freeze = false
		_last_car_position = car.global_position
		# Test-Werkzeuge nur beim ersten Mal starten (nicht nach jedem Sprung).
		# Beim Spielstart (ohne Tests) erst einmal in die Garage.
		if not _started:
			_started = true
			debug_tools.on_world_ready(self)
			# Kaputte Speicherdateien wurden ersetzt: Bescheid sagen
			for problem in SaveFiles.problems:
				Toasts.post(get_tree(), "warning", "Speicherdatei ersetzt",
					Lang.t("%s war beschädigt, Kopie gesichert") % problem)
			SaveFiles.problems.clear()
			if garage and not debug_tools.is_active():
				garage.open()
			if whats_new:
				whats_new.show_if_new()


## Straßen am Start: erst im kleinen Umkreis; liegt dort keine Straße, im großen. progress steigt dabei immer
## weiter (kleiner Umkreis bis 0,5, großer von 0,5 bis 1), damit Balken und Wächter keinen Rückschritt sehen.
func _start_road_status() -> Dictionary:
	if not _quick_failed and not debug_tools.on_highway:
		var quick := roads.area_status(_start_point, quick_road_radius)
		if not quick["ready"]:
			return {"ready": false, "progress": float(quick["progress"]) * 0.5, "radius": quick_road_radius}
		if _road_near_start(quick_road_radius)["found"]:
			return {"ready": true, "progress": 1.0, "radius": quick_road_radius}
		_quick_failed = true
	var full := roads.area_status(_start_point, start_road_radius)
	return {"ready": full["ready"], "progress": 0.5 + float(full["progress"]) * 0.5, "radius": start_road_radius}


## Nächste fertige Straße am Startpunkt, aber nur, wenn sie höchstens max_distance entfernt ist
func _road_near_start(max_distance: float) -> Dictionary:
	var forward := Vector3(sin(deg_to_rad(_start_heading)), 0.0, cos(deg_to_rad(_start_heading)))
	var result := roads.nearest_road_transform(Vector3(_start_point.x, 0.0, _start_point.y), forward,
		debug_tools.on_highway)
	if result["found"]:
		var spot: Vector3 = (result["transform"] as Transform3D).origin
		if Vector2(spot.x, spot.z).distance_to(_start_point) > max_distance:
			result["found"] = false
	return result


## Fortschrittsbalken im Ladebildschirm: Shader vorbereiten (nur beim Start), Straßen rund um den Start
## (gleiche Rechnung wie das Absetzen des Autos), Gelände-Kacheln am Auto, Fernsicht (Horizont-Ring); das
## Automodell lädt nebenher. Dazu der Wächter: Geht der Balken stall_seconds lang nicht weiter, Bericht und
## Selbsthilfe.
func _update_loading(delta: float) -> void:
	var shader := 1.0
	if is_instance_valid(_warmup):
		shader = _warmup.progress
	else:
		_note_time("shader")
	var road := 1.0 if _car_on_road else float(_road_status["progress"])
	var ground := terrain.area_progress(car.global_position) if _car_on_road else 0.0
	var far := 1.0 if _car_on_road and horizon.is_ready_at(car.global_position) else 0.0
	var model := car.get_node_or_null("Model") as CarModel
	if model and not model.is_loading():
		_note_time("auto")
	var status := "Straßen werden geplant …"
	if shader < 1.0:
		status = Lang.t("Grafik wird vorbereitet … %d %%") % roundi(shader * 100.0)
		# Erster Start nach Installation oder Update: macOS übersetzt alle Grafik-Programme einmal (bis zu
		# 1–2 Minuten), danach geht es in wenigen Sekunden
		if _warmup.first_start:
			status = Lang.t("Erster Start: Grafik wird einmalig vorbereitet (bis zu 2 Minuten) … %d %%") % \
				roundi(shader * 100.0)
	if _car_on_road:
		status = "Gelände, Bäume und Wasser werden erzeugt …"
		if ground >= 1.0:
			status = "Fernsicht wird berechnet …"
	if model and model.is_loading() and road >= 1.0:
		status = "Auto wird geladen …"
	var value := shader * 0.1 + road * 0.35 + ground * 0.4 + far * 0.15
	var screen := loading_screen as LoadingScreen
	if screen:
		screen.set_progress(value, status)
	# Wächter: Fortschritt seit dem letzten Mal?
	if value > _load_value + 0.0005:
		_load_value = value
		_stall_timer = 0.0
		return
	# Lange Bilder (macOS übersetzt gerade Grafik, das Spiel steht kurz) zählen nicht als Hänger
	_stall_timer += minf(delta, 0.5)
	if _stall_timer >= stall_seconds:
		_stall_timer = 0.0
		_on_loading_stalled()


## Laden hängt: genauen Bericht ins Log, dann selbst helfen. Erstes Mal: hängende Straßen verwerfen und neu
## rechnen lassen. Ab dem zweiten Mal: das Auto trotzdem absetzen (nächste fertige Straße oder im Gelände).
func _on_loading_stalled() -> void:
	_stall_count += 1
	var seconds := (Time.get_ticks_msec() - int(_times.get("laden_start", _times["engine"]))) / 1000.0
	print("LADEN HÄNGT (%d. Mal, nach %.0f s, Balken %d %%):" % [_stall_count, seconds, roundi(_load_value * 100.0)])
	if not _car_on_road:
		var radius: float = _road_status.get("radius", start_road_radius)
		print(roads.debug_report(_start_point, radius))
		if _stall_count == 1:
			print("Selbsthilfe: %d hängende Straßenabschnitte verworfen, werden neu berechnet" %
				roads.repair_area(_start_point, radius))
		else:
			print("Selbsthilfe: Auto wird ohne fertige Straßen abgesetzt")
			_place_anyway()
		return
	print(terrain.debug_report(car.global_position))
	print("Fernsicht bereit: %s" % horizon.is_ready_at(car.global_position))
	print(roads.debug_report(Vector2(car.global_position.x, car.global_position.z), terrain.collision_distance))
	if _stall_count == 1:
		print("Selbsthilfe: %d hängende Straßenabschnitte am Auto verworfen, werden neu berechnet" %
			roads.repair_area(Vector2(car.global_position.x, car.global_position.z), terrain.collision_distance))
	else:
		# Nie endlos warten: Welt trotzdem starten. Fehlt Gelände unter dem Auto, fängt das Sicherheitsnetz von
		# CarReset es auf, und die Kacheln kommen nach.
		print("Selbsthilfe: Welt wird ohne fertiges Gelände gestartet")
		_force_ready = true


## Test des Wächters (--stalltest): Straßen 14 s lang anhalten, Wächter schon nach 4 s
func _start_stall_test() -> void:
	stall_seconds = 4.0
	roads.process_mode = Node.PROCESS_MODE_DISABLED
	print("STALLTEST: Straßen angehalten")
	await get_tree().create_timer(14.0).timeout
	roads.process_mode = Node.PROCESS_MODE_INHERIT
	print("STALLTEST: Straßen laufen wieder")


## Startzeit: einen Schritt als erledigt merken (nur das erste Mal zählt)
func _note_time(step: String) -> void:
	if not _times.has(step):
		_times[step] = Time.get_ticks_msec()


## Nach dem Laden: wann war welcher Schritt fertig (Sekunden seit Programmstart)?
func _print_start_time() -> void:
	_note_time("auto")
	var parts: Array[String] = []
	for step: String in ["engine", "shader", "auto", "strassen", "gelaende", "fernsicht"]:
		if _times.has(step):
			parts.append("%s %.1f" % [step, _times[step] / 1000.0])
	# Beim Start ab Programmstart, nach einem Sprung ab dem Sprung
	var total := (Time.get_ticks_msec() - int(_times.get("laden_start", 0))) / 1000.0
	print("STARTZEIT %.1f s (fertig bei, s seit Programmstart): %s" % [total, " · ".join(parts)])
	# Nach einem Sprung neu messen
	_times = {"engine": _times["engine"]}


## Ist das Auto gerade weit gesprungen (Reset, Teleport) und fehlt dort noch Gelände?
## Dann kurz den Ladebildschirm zeigen, bis es da ist (sonst sähe man Löcher und den
## Horizont-Ring, und das Auto könnte durch den Boden fallen).
func _check_for_jump() -> void:
	var here := car.global_position
	var jumped := here.distance_to(_last_car_position) > 50.0
	_last_car_position = here
	if not jumped:
		return
	if terrain.is_area_ready(here) and horizon.is_ready_at(here):
		return
	world_is_ready = false
	_car_on_road = true
	car.freeze = true
	loading_screen.visible = true
	_begin_loading()


## Weiter Sprung (z. B. Teleport im Test): wie beim Start den Ladebildschirm zeigen und
## warten, bis Straßen und Gelände an der neuen Stelle da sind
func jump_to(point: Vector2) -> void:
	world_is_ready = false
	_car_on_road = false
	_place_timer = 0.0
	_start_point = point
	car.freeze = true
	car.teleport(find_start(point, _start_heading), true)
	loading_screen.visible = true
	_begin_loading()


## Pausemenü „Am Startpunkt neu beginnen“: zurück an den Anfang der Welt (0, 0), Blick nach Norden
## Neue Welt (Pausemenü): Spielstand dieser Welt sichern, Seed merken, Szene neu laden (Ladebildschirm). Die Welt
## startet an ihrem Startpunkt oder, wenn man schon einmal dort war, an ihrem Spielstand.
func switch_world(seed_value: int) -> void:
	seed_value = clampi(seed_value, 0, 2147483647)
	if save_game:
		save_game.save_now()
	var settings := get_node_or_null("Settings") as GameSettings
	if settings:
		settings.set_value("welt", "seed", seed_value)
	SaveFiles.set_world(seed_value)
	get_tree().paused = false
	get_tree().reload_current_scene()


func restart_at_origin() -> void:
	if save_game:
		save_game.reset_position()
	_has_resume = false
	_start_heading = 0.0
	jump_to(Vector2.ZERO)


## Neues Laden (Sprung): Wächter und Zeitmessung von vorn
func _begin_loading() -> void:
	_load_value = 0.0
	_stall_timer = 0.0
	_stall_count = 0
	_road_status = {"ready": false, "progress": 0.0}
	_quick_failed = false
	_times["laden_start"] = Time.get_ticks_msec()


## Setzt das Auto auf die nächste Straße, sobald die Straßen in der Nähe berechnet sind
func _place_car_on_road(delta: float) -> void:
	_place_timer += delta
	if not _road_status["ready"]:
		# Notlösung (vor dem Warten prüfen, sonst käme sie nie dran): zu lange keine fertigen Straßen
		if _place_timer > place_timeout:
			print("Notlösung: nach %d s keine fertigen Straßen am Start, Auto wird trotzdem abgesetzt" % place_timeout)
			_place_anyway()
		return
	# Im großen Umkreis ohne Grenze (wie bisher: dann auch eine weiter entfernte fertige Straße)
	var limit: float = quick_road_radius if _road_status.get("radius", 0.0) == quick_road_radius else INF
	var result := _road_near_start(limit)
	if result["found"]:
		var spot: Transform3D = result["transform"]
		# Spielstand: stand das Auto auf (oder direkt an) einer Straße, genau dort weiter
		if _has_resume and spot.origin.distance_to(_resume.origin) < resume_road_distance:
			spot = _resume.translated(Vector3.UP * 0.3)
		_has_resume = false
		car.teleport(spot, true)
		_car_on_road = true
	elif _place_timer > 15.0:
		# Notfall: weit und breit keine Straße, dann eben im Gelände starten
		push_warning("Keine Straße in der Nähe gefunden, Auto startet im Gelände.")
		_car_on_road = true


## Auto absetzen, obwohl die Straßen am Start nicht fertig sind: auf die nächste fertige Straße, sonst bleibt es
## an der flachen Stelle im Gelände, die find_start gesucht hat
func _place_anyway() -> void:
	var forward := Vector3(sin(deg_to_rad(_start_heading)), 0.0, cos(deg_to_rad(_start_heading)))
	var result := roads.nearest_road_transform(Vector3(_start_point.x, 0.0, _start_point.y), forward, false)
	if result["found"]:
		car.teleport(result["transform"], true)
	_car_on_road = true
	_stall_count = 0


## Geländehöhe an einer Stelle (ohne Straßen)
func ground_height(x: float, z: float) -> float:
	var lakes: Array = world_gen.lakes_near(Rect2(x - 1.0, z - 1.0, 2.0, 2.0))
	return world_gen.terrain_height(x, z, lakes)


## Sucht in der Nähe eine flache, trockene Stelle für das Auto
func find_start(near: Vector2, heading_degrees: float) -> Transform3D:
	var best := near
	var best_score := INF
	for iz in range(-8, 9):
		for ix in range(-8, 9):
			var p := near + Vector2(ix, iz) * 40.0
			var lakes: Array = world_gen.lakes_near(Rect2(p.x - 1.0, p.y - 1.0, 2.0, 2.0))
			if world_gen.water_level_at(p.x, p.y, lakes) > WorldGen.NO_WATER:
				continue
			var h := world_gen.terrain_height(p.x, p.y, lakes)
			var bumpiness := absf(world_gen.terrain_height(p.x + 4.0, p.y, lakes) - h) \
				+ absf(world_gen.terrain_height(p.x, p.y + 4.0, lakes) - h)
			var score := bumpiness * 10.0 + p.distance_to(near) * 0.01
			if score < best_score:
				best_score = score
				best = p
	var start_position := Vector3(best.x, ground_height(best.x, best.y) + 1.2, best.y)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(heading_degrees)), start_position)
