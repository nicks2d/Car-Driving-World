class_name CustomCars
extends Node
## Eigene Autos: GLB- oder glTF-Dateien (z. B. von Sketchfab) im Ordner „Eigene Autos“ der Spieldaten. Das Spiel lädt
## sie zur Laufzeit (GLTFDocument, in der App sind sie ja nicht importiert), im Hintergrund, und erkennt selbst, so gut
## es geht:
##  - Maßstab (Länge 2,6–6,5 m gilt als echt, sonst auf 4,4 m) und Vorwärtsrichtung (längste Achse; vorne über
##    Namen von Scheinwerfern/Rücklichtern, sonst liegt die Kabine eher hinten)
##  - Räder (Namen wie wheel, tire, rim, Felge, sonst runde Teile unten an den vier Ecken; ohne Räder fährt das Auto
##    mit festen Rädern)
##  - Lack, Glas, Scheinwerfer, Rücklichter, Kennzeichen (Namen der Teile und Materialien; Lack sonst das größte
##    helle Material)
##  - Fahrwerte nach Größe und Art: Kleinwagen, Limousine, Sportwagen, SUV (in der Garage änderbar: Leistung,
##    Antrieb, Gewicht, Richtung)
## Über 1 Mio. Dreiecke wird beim ersten Laden vereinfacht. Jedes geladene Auto landet als fertige Szene im
## Zwischenspeicher (Eigene Autos/.cache), danach geht es schnell. Kaputte Dateien: freundliche Meldung.
## In der Garage unter der Marke „Eigene Autos“ (Garage.refresh_cars).

signal changed

const FOLDER_NAME := "Eigene Autos"
const BRAND := "Eigene Autos"
## Vorlagen für Fahrwerte und Klang je Art
const TEMPLATES := {"kleinwagen": "res://cars/e30.tres", "limousine": "res://cars/e92.tres",
	"sportwagen": "res://cars/m4csl.tres", "suv": "res://cars/f90.tres"}
const CLASS_NAMES := {"kleinwagen": "Kleinwagen", "limousine": "Limousine", "sportwagen": "Sportwagen", "suv": "SUV"}
## Standardwerte je Art: Leistung (PS), Gewicht (kg), Antrieb, Höchsttempo (km/h)
const CLASS_STATS := {"kleinwagen": [150, 1150, "front", 205], "limousine": [300, 1600, "heck", 250],
	"sportwagen": [480, 1450, "heck", 290], "suv": [340, 2050, "allrad", 230]}

## Fassung des Zwischenspeichers (2: Bilder gepackt, 4: Erkennung mit Leuchten, Reifen um Bremsscheiben, glattem Maßstab, 5: rotes Glas = Rücklicht, 6: Leuchten nicht im Glas)
const CACHE_FORMAT := 6
## Ab so vielen Dreiecken wird vereinfacht (auf etwa diesen Anteil)
@export var max_triangles: int = 1000000
@export var simplify_target: float = 0.6

static var instance: CustomCars

## Profile aller eigenen Autos (auch die, die noch laden oder kaputt sind: state)
var profiles: Array[CarProfile] = []
## id -> {"file", "profile", "scene", "state" (laedt/bereit/fehler), "message", "task", "job"}
var _entries: Dictionary = {}


func _enter_tree() -> void:
	instance = self


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Test: --custommax=N vereinfacht schon ab N Dreiecken (Vereinfachen prüfen, ohne Riesen-Modell)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--custommax="):
			max_triangles = int(arg.trim_prefix("--custommax="))
	scan()


func folder() -> String:
	return SaveFiles.path(FOLDER_NAME)


func _cache_folder() -> String:
	return folder().path_join(".cache")


## Ordner im Finder öffnen (legt ihn an)
func open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(folder())
	OS.shell_open(ProjectSettings.globalize_path(folder()))


## Ordner durchsehen: neue Dateien laden, verschwundene entfernen
func scan() -> void:
	# Testläufe (Argumente ohne --savedir) lassen die eigenen Dateien des Spielers weg: gleiche Bedingungen bei jedem Test
	if not SaveFiles.can_save():
		return
	var files := _files()
	var seen := {}
	for file in files:
		var id := _id_for(file)
		seen[id] = true
		if _entries.has(id):
			continue
		# Schon einmal erkannt (gültiger Zwischenspeicher): sofort in der Garage, das Modell lädt erst, wenn es
		# gebraucht wird (scene_for). Sonst gleich im Hintergrund laden und erkennen.
		var profile := _profile_from_cache(id, file)
		var cached := profile != null and FileAccess.file_exists(_cache_folder().path_join(id + ".scn"))
		var simplified: bool = SaveFiles.load_config(_config_name(id)).get_value("analyse", "vereinfacht", false)
		_entries[id] = {"file": file, "profile": profile, "scene": null, "state": "bereit" if cached else "laedt",
			"message": "vereinfacht" if cached and simplified else "", "task": -1, "job": null}
		if not cached:
			_start_job(id)
	for id: String in _entries.keys():
		if not seen.has(id) and _entries[id]["task"] == -1:
			_entries.erase(id)
	_update_profiles()


func _files() -> PackedStringArray:
	var result := PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder()):
		return result
	for file in DirAccess.get_files_at(folder()):
		var extension := file.get_extension().to_lower()
		if extension == "glb" or extension == "gltf":
			result.append(folder().path_join(file))
	return result


static func _id_for(file: String) -> String:
	var base := file.get_file().get_basename().to_lower()
	var clean := ""
	for c in base:
		clean += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
	return "eigen_" + clean


## Liste der fertigen Profile (für die Garage) neu zusammenstellen
func _update_profiles() -> void:
	profiles.clear()
	for id: String in _entries:
		var entry: Dictionary = _entries[id]
		if entry["profile"] != null and entry["state"] != "fehler":
			profiles.append(entry["profile"])
	changed.emit()


## Für die Liste im Pausemenü: [Name, Zustand, Meldung]
func status_list() -> Array:
	var result: Array = []
	for id: String in _entries:
		var entry: Dictionary = _entries[id]
		result.append([(entry["file"] as String).get_file(), entry["state"], entry["message"]])
	return result


## Fertige Szene eines eigenen Autos (null, solange es lädt; startet das Laden aus dem Zwischenspeicher)
func scene_for(profile: CarProfile) -> PackedScene:
	var entry: Dictionary = _entries.get(profile.id, {})
	if entry.is_empty():
		return null
	if entry["scene"] == null and entry["state"] == "bereit" and entry["task"] == -1:
		_start_job(profile.id)
	return entry["scene"]


func is_ready(profile: CarProfile) -> bool:
	var entry: Dictionary = _entries.get(profile.id, {})
	return not entry.is_empty() and entry["state"] == "bereit"


## Lädt noch (erstes Erkennen oder Modell aus dem Zwischenspeicher)?
func is_loading(profile: CarProfile) -> bool:
	var entry: Dictionary = _entries.get(profile.id, {})
	return not entry.is_empty() and entry["state"] != "fehler" and entry["scene"] == null


# ---------------------------------------------------------------------------
# Fahrwerte (Garage)
# ---------------------------------------------------------------------------

## Leistung (PS), Antrieb (heck/front/allrad), Gewicht (kg), umdrehen (vorne/hinten vertauscht) setzen
func set_stats(profile: CarProfile, power_ps: int, drive: String, mass: float, flipped: bool) -> void:
	var config := SaveFiles.load_config(_config_name(profile.id))
	var was_flipped: bool = config.get_value("fahrwerte", "umdrehen", false)
	config.set_value("fahrwerte", "leistung", power_ps)
	config.set_value("fahrwerte", "antrieb", drive)
	config.set_value("fahrwerte", "gewicht", mass)
	config.set_value("fahrwerte", "umdrehen", flipped)
	SaveFiles.save_config(config, _config_name(profile.id))
	_apply_stats(profile, config)
	if flipped != was_flipped:
		profile.model_rotation_deg = fposmod(profile.model_rotation_deg + 180.0, 360.0)


## Aktuelle Fahrwerte: [Leistung PS, Antrieb, Gewicht kg, umgedreht]
func stats(profile: CarProfile) -> Array:
	var config := SaveFiles.load_config(_config_name(profile.id))
	var kind: String = config.get_value("analyse", "art", "limousine")
	var base: Array = CLASS_STATS[kind]
	return [int(config.get_value("fahrwerte", "leistung", base[0])), str(config.get_value("fahrwerte", "antrieb", base[2])),
		float(config.get_value("fahrwerte", "gewicht", base[1])), bool(config.get_value("fahrwerte", "umdrehen", false))]


func _config_name(id: String) -> String:
	return FOLDER_NAME.path_join(".cache").path_join(id + ".cfg")


# ---------------------------------------------------------------------------
# Laden im Hintergrund
# ---------------------------------------------------------------------------

func _start_job(id: String) -> void:
	var entry: Dictionary = _entries[id]
	var job := CarImportJob.new()
	job.file = entry["file"]
	job.cache_path = _cache_folder().path_join(id + ".scn")
	job.max_triangles = max_triangles
	job.simplify_target = simplify_target
	# Zwischenspeicher gilt, solange die Datei gleich groß und gleich alt ist
	var config := SaveFiles.load_config(_config_name(id))
	var stamp := _stamp(entry["file"])
	job.use_cache = config.get_value("datei_info", "stempel", "") == stamp and FileAccess.file_exists(job.cache_path)
	DirAccess.make_dir_recursive_absolute(_cache_folder())
	entry["job"] = job
	entry["task"] = WorkerThreadPool.add_task(job.run, false, "Eigenes Auto")


static func _stamp(file: String) -> String:
	var handle := FileAccess.open(file, FileAccess.READ)
	var size := handle.get_length() if handle else 0
	# Am Ende die Fassung des Zwischenspeichers (erhöhen, wenn sich sein Aufbau ändert: dann wird neu erkannt)
	return "%d:%d:%d" % [size, FileAccess.get_modified_time(file), CACHE_FORMAT]


func _process(_delta: float) -> void:
	for id: String in _entries.keys():
		var entry: Dictionary = _entries[id]
		if entry["task"] == -1 or not WorkerThreadPool.is_task_completed(entry["task"]):
			continue
		WorkerThreadPool.wait_for_task_completion(entry["task"])
		entry["task"] = -1
		var job: CarImportJob = entry["job"]
		entry["job"] = null
		_finish(id, entry, job)


func _finish(id: String, entry: Dictionary, job: CarImportJob) -> void:
	var file_name := (entry["file"] as String).get_file()
	if job.error != "":
		entry["state"] = "fehler"
		entry["message"] = job.error
		push_warning("Eigenes Auto %s: %s" % [file_name, job.error])
		Toasts.post(get_tree(), "warning", Lang.t("Eigenes Auto lässt sich nicht laden"),
			"%s: %s" % [file_name, Lang.t(job.error)])
		_update_profiles()
		return
	entry["scene"] = job.scene
	entry["state"] = "bereit"
	if job.used_cache and entry["profile"] != null:
		# Profil gab es schon (aus dem Zwischenspeicher), jetzt ist nur das Modell dazugekommen
		return
	var config := SaveFiles.load_config(_config_name(id))
	if not job.used_cache:
		# Neu erkannt: Ergebnis merken (Zwischenspeicher gilt für diese Fassung der Datei)
		config.set_value("datei_info", "stempel", _stamp(entry["file"]))
		for key: String in job.analysis:
			config.set_value("analyse", key, job.analysis[key])
		SaveFiles.save_config(config, _config_name(id))
		print("Eigenes Auto %s: %s" % [file_name, job.analysis])
		Toasts.post(get_tree(), "check", Lang.t("Eigenes Auto bereit"), "%s · %s" % [
			_display_name(entry["file"]), Lang.t(CLASS_NAMES[job.analysis.get("art", "limousine")])])
	if job.simplified:
		entry["message"] = "vereinfacht"
	var profile := _make_profile(id, entry["file"], config)
	entry["profile"] = profile
	_update_profiles()


## Profil aus dem Zwischenspeicher (falls die Datei schon einmal erkannt wurde), sonst null bis zum Laden
func _profile_from_cache(id: String, file: String) -> CarProfile:
	var config := SaveFiles.load_config(_config_name(id))
	if config.get_value("datei_info", "stempel", "") != _stamp(file) or not config.has_section("analyse"):
		return null
	return _make_profile(id, file, config)


## Name aus dem Dateinamen: „2022_porsche_911_gt3_992“ → „2022 Porsche 911 GT3 992“ (kurze Kürzel mit Ziffer oder
## ohne Selbstlaut groß: GT3, M4, CSL, BMW; sonst nur der erste Buchstabe). Schon gemischt geschriebene Namen bleiben.
static func _display_name(file: String) -> String:
	var base := file.get_file().get_basename().replace("_", " ").replace("-", " ").strip_edges()
	if base != base.to_lower():
		return base
	var words := PackedStringArray()
	for word in base.split(" ", false):
		var has_digit := false
		var has_vowel := false
		for c in word:
			has_digit = has_digit or (c >= "0" and c <= "9")
			has_vowel = has_vowel or "aeiouäöüy".contains(c)
		var letters := word.to_upper() != word
		if letters and word.length() <= 4 and (has_digit or not has_vowel):
			words.append(word.to_upper())
		else:
			words.append(word.substr(0, 1).to_upper() + word.substr(1))
	return " ".join(words)


## Profil bauen: Vorlage der Art (Fahrwerk, Getriebe, Klang), darüber Maße und Namen aus der Erkennung
func _make_profile(id: String, file: String, config: ConfigFile) -> CarProfile:
	var kind: String = config.get_value("analyse", "art", "limousine")
	var template := load(TEMPLATES[kind]) as CarProfile
	var p := template.duplicate(true) as CarProfile
	p.id = id
	p.display_name = _display_name(file)
	p.brand = BRAND
	# Baujahr aus dem Dateinamen („2022_porsche_…“), sonst unbekannt (9999); bestimmt den Tacho-Stil
	p.year = 9999
	var year_match := RegEx.create_from_string("(^|[^0-9])(19[5-9][0-9]|20[0-4][0-9])([^0-9]|$)").search(file.get_file())
	if year_match:
		p.year = int(year_match.get_string(2))
	p.model_folder = ""
	p.custom_file = file
	p.credit = Lang.t("Eigenes Modell: %s") % file.get_file()
	# Sketchfab-Link aus der Datei: Ist dasselbe Modell schon als Garagen-Auto eingebaut, zeigt die Garage es nicht
	# doppelt (Garage._add_custom_cars)
	p.set_meta("source_url", source_url(file))
	var value := func(key: String, fallback: Variant) -> Variant: return config.get_value("analyse", key, fallback)
	p.model_rotation_deg = value.call("drehung", 0.0)
	p.wheel_parts = PackedStringArray(value.call("raeder", PackedStringArray()))
	p.caliper_parts = PackedStringArray()
	p.hidden_parts = PackedStringArray()
	p.interior_parts = PackedStringArray()
	p.sticker_parts = PackedStringArray()
	p.paint_materials = PackedStringArray(value.call("lack", PackedStringArray()))
	p.glass_materials = PackedStringArray(value.call("glas", PackedStringArray()))
	p.tire_materials = PackedStringArray(value.call("reifen", PackedStringArray()))
	p.rim_materials = PackedStringArray(value.call("felgen", PackedStringArray()))
	p.exhaust_materials = PackedStringArray()
	p.headlight_materials = PackedStringArray(value.call("scheinwerfer", PackedStringArray()))
	p.taillight_materials = PackedStringArray(value.call("ruecklichter", PackedStringArray()))
	p.indicator_materials = PackedStringArray()
	p.indicator_points = PackedVector3Array()
	p.shadow_parts = PackedStringArray()
	p.low_detail_parts = PackedStringArray()
	p.steering_wheel_parts = PackedStringArray()
	p.steering_wheel_center = Vector3.ZERO
	p.merge_static_parts = int(value.call("dreiecke", 0)) > 200000
	p.straighten_front_wheels = false
	p.plate_hide = PackedStringArray(value.call("kennzeichen", PackedStringArray()))
	p.plate_front_position = Vector3.ZERO
	p.plate_rear_position = Vector3.ZERO
	p.exhaust_tips = PackedVector3Array()
	p.cluster_position = Vector3.ZERO
	p.mirror_inner_position = Vector3.ZERO
	p.mirror_side_position = Vector3.ZERO
	var paint_color: Color = value.call("lackfarbe", Color(0.6, 0.6, 0.62))
	p.paint_colors = [paint_color, Color(0.92, 0.92, 0.9), Color(0.04, 0.04, 0.05), Color(0.55, 0.57, 0.6),
		Color(0.7, 0.05, 0.04), Color(0.05, 0.16, 0.45)]
	# Maße (Meter, schon im richtigen Maßstab)
	p.wheelbase = value.call("radstand", 2.7)
	p.track_front = value.call("spur", 1.6)
	p.track_rear = p.track_front
	p.wheel_radius = value.call("radius", 0.33)
	var size: Vector3 = value.call("groesse", Vector3(1.85, 1.4, 4.5))
	var floor_height: float = value.call("bodenfreiheit", 0.15)
	_set_body(p, size, floor_height)
	_apply_stats(p, config)
	if config.get_value("fahrwerte", "umdrehen", false):
		p.model_rotation_deg = fposmod(p.model_rotation_deg + 180.0, 360.0)
	p.subtitle = "%s · %s" % [Lang.t(CLASS_NAMES[kind]), file.get_file()]
	return p


## Herkunft eines Modells (Sketchfab-GLBs: asset.extras.source), leer wenn unbekannt. Liest nur den JSON-Teil am
## Anfang der Datei.
static func source_url(file: String) -> String:
	var handle := FileAccess.open(file, FileAccess.READ)
	if handle == null or handle.get_length() < 20:
		return ""
	if handle.get_buffer(4).get_string_from_ascii() != "glTF":
		return ""
	handle.get_32()
	handle.get_32()
	var length := handle.get_32()
	handle.get_32()
	if length <= 0 or length > 64 * 1024 * 1024:
		return ""
	var parsed: Variant = JSON.parse_string(handle.get_buffer(length).get_string_from_utf8())
	if not parsed is Dictionary:
		return ""
	var extras: Variant = ((parsed as Dictionary).get("asset", {}) as Dictionary).get("extras", {})
	return str((extras as Dictionary).get("source", "")) if extras is Dictionary else ""


## Kollision: Karosserie unten bis zur Gürtellinie, Kabine darüber (Höhen relativ zum Auto-Ursprung)
static func _set_body(p: CarProfile, size: Vector3, floor_height: float) -> void:
	var sag := 9.81 / (4.0 * p.suspension_stiffness)
	var wheel_y := -(p.suspension_rest_length - sag)
	var ground := wheel_y - p.wheel_radius
	var belt := ground + size.y * 0.55
	var bottom := ground + maxf(floor_height, 0.1)
	p.body_size = Vector3(size.x * 0.96, belt - bottom, size.z * 0.97)
	p.body_center = Vector3(0.0, (belt + bottom) * 0.5, 0.0)
	var roof := ground + size.y * 0.97
	p.cabin_size = Vector3(size.x * 0.75, maxf(roof - belt, 0.2), size.z * 0.45)
	p.cabin_center = Vector3(0.0, (roof + belt) * 0.5, -size.z * 0.05)
	# Augen für Cockpit und Ego-Sicht: links (Linkslenker), gut drei Viertel der Höhe, etwas hinter der Mitte
	p.eye_position = Vector3(size.x * 0.2, ground + size.y * 0.78, -p.wheelbase * 0.08)


## Leistung, Antrieb, Gewicht und Höchsttempo aus den Fahrwerten (oder dem Standard der Art)
static func _apply_stats(p: CarProfile, config: ConfigFile) -> void:
	var kind: String = config.get_value("analyse", "art", "limousine")
	var base: Array = CLASS_STATS[kind]
	var power_ps: int = config.get_value("fahrwerte", "leistung", base[0])
	var drive: String = config.get_value("fahrwerte", "antrieb", base[2])
	p.power_ps = power_ps
	p.max_power_kw = power_ps * 0.7355
	p.max_torque_nm = power_ps * 1.45
	p.max_drive_force = clampf(power_ps * 24.0, 3500.0, 16000.0)
	p.mass = config.get_value("fahrwerte", "gewicht", base[1])
	p.front_drive_share = {"heck": 0.0, "front": 1.0, "allrad": 0.4}.get(drive, 0.0)
	p.drive_text = {"heck": "Heckantrieb", "front": "Frontantrieb", "allrad": "Allrad"}.get(drive, "Heckantrieb")
	p.top_speed_kmh = clampf(base[3] * pow(power_ps / float(base[0]), 0.33), 150.0, 340.0)
	p.measured_0_100 = 0.0
	p.measured_top_kmh = 0.0


# ---------------------------------------------------------------------------
# Hintergrund-Auftrag: Laden, Vereinfachen, Erkennen, Zwischenspeichern
# ---------------------------------------------------------------------------

class CarImportJob extends RefCounted:
	var file: String
	var cache_path: String
	var max_triangles: int = 1000000
	var simplify_target: float = 0.6
	var use_cache: bool = false
	# Ergebnisse
	var scene: PackedScene
	var analysis: Dictionary = {}
	var error: String = ""
	var used_cache: bool = false
	var simplified: bool = false

	func run() -> void:
		if use_cache:
			scene = ResourceLoader.load(cache_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
			if scene:
				used_cache = true
				return
		# Erst den Dateianfang prüfen (GLB beginnt mit „glTF“, .gltf mit „{“): kaputte Dateien gar nicht erst an
		# den Godot-Leser geben, der sonst Fehler ins Protokoll schreibt
		if not _looks_like_gltf():
			error = "Keine gültige GLB/glTF-Datei"
			return
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var result := document.append_from_file(file, state)
		if result != OK:
			error = "Keine gültige GLB/glTF-Datei"
			return
		var triangles := _count_triangles(state)
		if triangles == 0:
			error = "Die Datei enthält kein Modell"
			return
		if triangles > max_triangles:
			simplified = _simplify(state, triangles)
		var root := document.generate_scene(state) as Node3D
		if root == null:
			error = "Modell ließ sich nicht aufbauen"
			return
		analysis = CarAnalysis.analyze(root)
		analysis["dreiecke"] = mini(triangles, max_triangles) if simplified else triangles
		analysis["vereinfacht"] = simplified
		if analysis.has("fehler"):
			error = analysis["fehler"]
			root.free()
			return
		_pack_textures(root)
		_set_owner(root, root)
		scene = PackedScene.new()
		if scene.pack(root) != OK:
			error = "Modell ließ sich nicht aufbauen"
			root.free()
			return
		ResourceSaver.save(scene, cache_path)
		root.free()

	## Bilder der Materialien gepackt speichern (WebP; Normalen verlustfrei), sonst landen sie roh im
	## Zwischenspeicher (ein Auto mit großen Texturen hätte sonst schnell 300 MB)
	static func _pack_textures(root: Node) -> void:
		var done := {}
		var materials: Array[BaseMaterial3D] = []
		for mesh_node in root.find_children("*", "MeshInstance3D", true, false):
			var mesh := (mesh_node as MeshInstance3D).mesh
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var material := mesh.surface_get_material(s) as BaseMaterial3D
				if material and material not in materials:
					materials.append(material)
		for material in materials:
			for slot in BaseMaterial3D.TEXTURE_MAX:
				var texture := material.get_texture(slot) as ImageTexture
				if texture == null:
					continue
				if not done.has(texture):
					var image := texture.get_image()
					if image == null or image.is_compressed():
						done[texture] = texture
						continue
					var packed := PortableCompressedTexture2D.new()
					# Sonst verwirft Godot die gepackten Daten nach dem Hochladen, und gespeichert würde nichts
					packed.keep_compressed_buffer = true
					if slot == BaseMaterial3D.TEXTURE_NORMAL:
						packed.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
					else:
						packed.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.9)
					done[texture] = packed
				material.set_texture(slot, done[texture])

	## Sieht der Dateianfang nach GLB („glTF“) bzw. glTF-Text („{“) aus?
	func _looks_like_gltf() -> bool:
		var handle := FileAccess.open(file, FileAccess.READ)
		if handle == null or handle.get_length() < 12:
			return false
		var head := handle.get_buffer(4)
		if file.get_extension().to_lower() == "glb":
			return head.get_string_from_ascii() == "glTF"
		return head.get_string_from_utf8().strip_edges().begins_with("{")

	static func _count_triangles(state: GLTFState) -> int:
		var total := 0
		for gltf_mesh: GLTFMesh in state.get_meshes():
			var mesh := gltf_mesh.mesh
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var arrays := mesh.get_surface_arrays(s)
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				total += indices.size() / 3 if not indices.is_empty() else vertices.size() / 3
		return total

	## Zu viele Dreiecke: Detailstufen erzeugen lassen und je Fläche die passende nehmen
	func _simplify(state: GLTFState, triangles: int) -> bool:
		var ratio := float(max_triangles) * simplify_target / triangles
		var done := false
		for gltf_mesh: GLTFMesh in state.get_meshes():
			var mesh := gltf_mesh.mesh
			if mesh == null:
				continue
			mesh.generate_lods(25.0, 60.0, [])
			var simpler := ImporterMesh.new()
			simpler.set_blend_shape_mode(mesh.get_blend_shape_mode())
			for b in mesh.get_blend_shape_count():
				simpler.add_blend_shape(mesh.get_blend_shape_name(b))
			for s in mesh.get_surface_count():
				var arrays := mesh.get_surface_arrays(s)
				var original: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var best := original
				for lod in mesh.get_surface_lod_count(s):
					var indices := mesh.get_surface_lod_indices(s, lod)
					if indices.size() >= original.size() * ratio * 0.7:
						best = indices
				if best.size() < original.size():
					done = true
				arrays[Mesh.ARRAY_INDEX] = best
				var blend_shapes: Array = []
				for b in mesh.get_blend_shape_count():
					blend_shapes.append(mesh.get_surface_blend_shape_arrays(s, b))
				simpler.add_surface(mesh.get_surface_primitive_type(s), arrays, blend_shapes, {},
					mesh.get_surface_material(s), mesh.get_surface_name(s), mesh.get_surface_format(s))
			gltf_mesh.mesh = simpler
		return done

	static func _set_owner(node: Node, owner_node: Node) -> void:
		for child in node.get_children():
			child.owner = owner_node
			_set_owner(child, owner_node)
