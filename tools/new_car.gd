extends SceneTree
## Neues Auto prüfen, bevor es eingebaut wird (Ablauf: docs/autos.md, „Neues Auto einbauen“):
##   Godot --headless --path . -s res://tools/new_car.gd -- --file=/Pfad/zu/auto.glb
## Liest die Datei nur (ändert nichts, kopiert nichts) und schreibt einen Bericht nach
## screenshots/neues_auto_NAME.md (und ins Terminal):
##  - Titel, Autor, Lizenz und Link (bei Sketchfab-GLBs in asset.extras) und ob das Auto in die Download-Version
##    darf (nur CC BY, ohne NC/ND/SA)
##  - Maße, Dreiecke, Teile, Materialien, Skelett, Räder (einzeln oder mehrere in einem Teil), Lichter, Blinker,
##    Kennzeichen-Platz (Material oder Teil mit „plate“), Verdeck, Lenkrad, Auspuff
##  - Entwurf fürs Profil (cars/ID.tres) und die Zeile für assets/CREDITS.md
## Lagen im Bericht: Auto-Koordinaten wie in den Profilen (vorne = +z, links = +x), Mitte zwischen den Achsen;
## Höhe relativ zur Radmitte und zusätzlich mit der üblichen Federung (Radmitte bei y = -0,14) umgerechnet.

## Übliche Radmitte im Auto (Federweg 0,2 m, Härte 40, siehe CustomCars._set_body)
const WHEEL_CENTER_Y: float = -0.139
const INDICATOR_WORDS := "(indicator|blinker|turn.?sig|turnlight|signal)"
const TOP_WORDS := "(soft.?top|verdeck|convertible|cabrio|(^|[^a-z])roof([^a-z]|$))"
const STEER_WORDS := "(steering|lenkrad|(^|[^a-z])wheel.?steer)"
const EXHAUST_WORDS := "(exhaust|tail.?pipe|muffler|auspuff)"


func _initialize() -> void:
	var file := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--file="):
			file = arg.trim_prefix("--file=")
	if file == "" or not FileAccess.file_exists(file):
		print("Aufruf: Godot --headless --path . -s res://tools/new_car.gd -- --file=/Pfad/zu/auto.glb")
		quit(1)
		return
	var report := _report(file)
	print(report)
	var out_dir := ProjectSettings.globalize_path("res://screenshots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var out := out_dir.path_join("neues_auto_%s.md" % file.get_file().get_basename())
	var handle := FileAccess.open(out, FileAccess.WRITE)
	if handle:
		handle.store_string(report)
		print("Bericht: " + out)
	quit()


func _report(file: String) -> String:
	var lines: Array[String] = []
	var doc := _gltf_json(file)
	if doc.is_empty():
		return "Keine gültige GLB/glTF-Datei: " + file
	var extras: Dictionary = (doc.get("asset", {}) as Dictionary).get("extras", {})
	var title: String = extras.get("title", file.get_file().get_basename())
	var author: String = extras.get("author", "?")
	var license: String = extras.get("license", "?")
	var source: String = extras.get("source", "")
	var download := _download_allowed(license)
	lines.append("# Neues Auto: %s" % title)
	lines.append("")
	lines.append("- Datei: %s (%.1f MB)" % [file.get_file(), FileAccess.get_file_as_bytes(file).size() / 1048576.0])
	lines.append("- Titel: %s" % title)
	lines.append("- Autor: %s" % author)
	lines.append("- Lizenz: %s" % license)
	lines.append("- Link: %s" % (source if source != "" else "(keiner in der Datei)"))
	lines.append("- Download-Version: %s" % ("ja (CC BY)" if download else "nein (nur Vollversion: NC, ND oder SA bzw. unbekannt)"))
	# Zahlen direkt aus der Datei
	var meshes: Array = doc.get("meshes", [])
	var nodes: Array = doc.get("nodes", [])
	var materials: Array = doc.get("materials", [])
	var accessors: Array = doc.get("accessors", [])
	var triangles := 0
	for mesh: Dictionary in meshes:
		for primitive: Dictionary in mesh.get("primitives", []):
			if primitive.has("indices"):
				triangles += int(accessors[int(primitive["indices"])]["count"]) / 3
			else:
				triangles += int(accessors[int(primitive["attributes"]["POSITION"])]["count"]) / 3
	var material_names: Array[String] = []
	for m: Dictionary in materials:
		material_names.append(m.get("name", "?"))
	lines.append("")
	lines.append("## Modell")
	lines.append("")
	lines.append("- Dreiecke: %d · Meshes: %d · Knoten: %d · Materialien: %d · Skelett (Skin): %s" % [triangles,
		meshes.size(), nodes.size(), materials.size(), "ja" if not (doc.get("skins", []) as Array).is_empty() else "nein"])
	if triangles > 300000:
		lines.append("  - Viele Dreiecke: `merge_static_parts = true` und `low_detail_parts` für Innenraum/Räder setzen")
	lines.append("- Materialien: " + ", ".join(material_names))
	# Szene laden und wie bei den eigenen Autos erkennen
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(file, state) != OK:
		lines.append("- Laden fehlgeschlagen")
		return "\n".join(lines)
	var root := document.generate_scene(state) as Node3D
	var analysis := CarAnalysis.analyze(root)
	if analysis.has("fehler"):
		lines.append("- Erkennung: " + str(analysis["fehler"]))
		root.free()
		return "\n".join(lines)
	var parts: Array = []
	CarAnalysis._collect(root, Transform3D.IDENTITY, parts)
	var turn := Basis(Vector3.UP, deg_to_rad(float(analysis["drehung"])))
	CarAnalysis._turn(parts, turn)
	var scale: float = analysis["massstab"]
	var box := CarAnalysis._merged(parts)
	var wheel_names: PackedStringArray = analysis["raeder"]
	var wheel_parts: Array = []
	for part: Dictionary in parts:
		if wheel_names.has(part["node"]):
			wheel_parts.append(part)
	var corners := CarAnalysis._corner_centers(wheel_parts, box)
	if corners.is_empty():
		corners = CarAnalysis.estimated_corners(box)
	var middle := (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
	var size: Vector3 = analysis["groesse"]
	lines.append("- Drehung: %d° · Maßstab im Modell: %s" % [int(analysis["drehung"]), str(scale)])
	lines.append("- Maße (Modell): Länge %.2f m, Breite %.2f m, Höhe %.2f m (Art: %s)" % [size.z, size.x, size.y,
		analysis["art"]])
	lines.append("- Radstand %.3f m, Spur %.3f m, Radradius %.3f m (gemessen; im Spiel wird das Modell auf den Radstand "
		% [analysis["radstand"], analysis["spur"], analysis["radius"]] + "des Profils skaliert)")
	# Räder: einzeln oder mehrere Ecken in einem Teil
	var shared: Array[String] = []
	for part: Dictionary in wheel_parts:
		if CarAnalysis._corner_boxes(part, middle).size() > 1:
			shared.append("%s (%d Ecken)" % [part["node"], CarAnalysis._corner_boxes(part, middle).size()])
	if wheel_parts.is_empty():
		lines.append("- Räder: nicht erkannt (Teile von Hand im Profil eintragen)")
	elif shared.is_empty():
		lines.append("- Räder: einzeln (%d Teile): %s" % [wheel_parts.size(), _short(wheel_names)])
	else:
		lines.append("- Räder: zum Teil zusammen in einem Teil (CarModel teilt sie nach Ecken): " + ", ".join(shared))
		lines.append("  - alle Radteile: " + _short(wheel_names))
	lines.append("- Reifen: %s · Felgen: %s" % [_short(analysis["reifen"]), _short(analysis["felgen"])])
	lines.append("- Lack: %s · Glas: %s" % [_short(analysis["lack"]), _short(analysis["glas"])])
	lines.append("- Scheinwerfer: %s" % _short(analysis["scheinwerfer"]))
	lines.append("- Rücklichter: %s" % _short(analysis["ruecklichter"]))
	lines.append("- Blinker (Materialien): %s" % _short(_materials(parts, INDICATOR_WORDS)))
	lines.append("- Auspuff (Materialien): %s" % _short(_materials(parts, EXHAUST_WORDS)))
	lines.append("- Lenkrad (Teile): %s" % _short(_part_names(parts, STEER_WORDS)))
	lines.append("- Verdeck/Dach (Teile): %s" % _short(_part_names(parts, TOP_WORDS)))
	# Kennzeichen: Flächen mit passendem Material oder Teil, vorne und hinten getrennt
	var plates := _plates(parts, middle, scale)
	if plates.is_empty():
		lines.append("- Kennzeichen-Platz: keiner gefunden (Lage von Hand messen)")
	for plate: Dictionary in plates:
		lines.append("- Kennzeichen %s: Mitte %s, Größe %.2f × %.2f m (%s)" % [plate["side"], _v(plate["center"]),
			plate["size"].x, plate["size"].y, plate["name"]])
	root.free()
	# Entwurf fürs Profil
	var id := file.get_file().get_basename().to_lower().replace("-", "_")
	lines.append("")
	lines.append("## Entwurf fürs Profil (cars/%s.tres, Werte prüfen und Fahrdaten recherchieren)" % id)
	lines.append("")
	lines.append("```")
	lines.append('id = "%s"' % id)
	lines.append('display_name = "%s"' % title)
	lines.append('model_folder = "%s"' % file.get_file().get_basename())
	lines.append('credit = "%s"' % _credit(title, source, author, license).c_escape())
	lines.append("model_rotation_deg = %s" % str(analysis["drehung"]))
	lines.append("wheel_parts = %s" % _packed(wheel_names))
	lines.append("paint_materials = %s" % _packed(analysis["lack"]))
	lines.append("glass_materials = %s" % _packed(analysis["glas"]))
	lines.append("tire_materials = %s" % _packed(analysis["reifen"]))
	lines.append("rim_materials = %s" % _packed(analysis["felgen"]))
	lines.append("headlight_materials = %s" % _packed(analysis["scheinwerfer"]))
	lines.append("taillight_materials = %s" % _packed(analysis["ruecklichter"]))
	lines.append("merge_static_parts = %s" % ("true" if triangles > 200000 else "false"))
	lines.append("wheelbase = %.3f" % float(analysis["radstand"]))
	lines.append("track_front = %.3f" % float(analysis["spur"]))
	lines.append("track_rear = %.3f" % float(analysis["spur"]))
	lines.append("wheel_radius = %.3f" % float(analysis["radius"]))
	for plate: Dictionary in plates:
		var key := "plate_front" if plate["side"] == "vorne" else "plate_rear"
		var c: Vector3 = plate["center"]
		lines.append("%s_position = Vector3(%.3f, %.3f, %.3f)" % [key, c.x, c.y + WHEEL_CENTER_Y, c.z])
		lines.append("%s_size = Vector2(%.2f, %.2f)" % [key, plate["size"].x, plate["size"].y])
	lines.append("```")
	lines.append("")
	lines.append("## Zeile für assets/CREDITS.md")
	lines.append("")
	lines.append("- " + _credit(title, source, author, license))
	return "\n".join(lines) + "\n"


## JSON-Teil einer GLB (bzw. einer .gltf-Datei)
func _gltf_json(file: String) -> Dictionary:
	var handle := FileAccess.open(file, FileAccess.READ)
	if handle == null:
		return {}
	var text := ""
	if handle.get_buffer(4).get_string_from_ascii() == "glTF":
		handle.get_32()
		handle.get_32()
		var length := handle.get_32()
		handle.get_32()
		text = handle.get_buffer(length).get_string_from_utf8()
	else:
		handle.seek(0)
		text = handle.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}


## Nur reines CC BY (Namensnennung) darf in die Download-Version
func _download_allowed(license: String) -> bool:
	var upper := license.to_upper()
	return upper.begins_with("CC-BY") and not ("-NC" in upper or "-ND" in upper or "-SA" in upper)


func _credit(title: String, source: String, author: String, license: String) -> String:
	return 'This work is based on "%s" (%s) by %s licensed under %s' % [title, source, author, license]


func _materials(parts: Array, words: String) -> PackedStringArray:
	return CarAnalysis._materials(parts, words)


func _part_names(parts: Array, words: String) -> PackedStringArray:
	var regex := CarAnalysis._regex(words)
	var result := PackedStringArray()
	for part: Dictionary in parts:
		var matched := regex.search(String(part["node"]).to_lower()) != null
		for surface: Dictionary in part["surfaces"]:
			matched = matched or regex.search(surface["lower"]) != null
		if matched and not result.has(part["node"]):
			result.append(part["node"])
	return result


## Kennzeichen-Flächen (Material oder Teil mit „plate“ usw.), je Seite zusammengefasst, relativ zur Achsmitte
func _plates(parts: Array, middle: Vector3, scale: float) -> Array:
	var regex := CarAnalysis._regex(CarAnalysis.PLATE_WORDS)
	var sides := {}
	for part: Dictionary in parts:
		var part_match := regex.search(String(part["node"]).to_lower()) != null
		for surface: Dictionary in part["surfaces"]:
			if not part_match and regex.search(surface["lower"]) == null:
				continue
			var b: AABB = surface["box"]
			if b.size == Vector3.ZERO:
				continue
			var side := "vorne" if b.get_center().z > middle.z else "hinten"
			if sides.has(side):
				sides[side]["box"] = (sides[side]["box"] as AABB).merge(b)
			else:
				sides[side] = {"box": b, "name": surface["material"] if not part_match else part["node"]}
	var result: Array = []
	for side: String in sides:
		var b: AABB = sides[side]["box"]
		result.append({"side": side, "center": (b.get_center() - middle) * scale,
			"size": Vector2(b.size.x, maxf(b.size.y, b.size.z * 0.2)) * scale, "name": sides[side]["name"]})
	return result


func _short(list: Variant) -> String:
	var items := PackedStringArray(list)
	if items.is_empty():
		return "–"
	if items.size() > 12:
		return ", ".join(items.slice(0, 12)) + " … (%d)" % items.size()
	return ", ".join(items)


func _packed(list: Variant) -> String:
	var quoted: Array[String] = []
	for item: String in PackedStringArray(list):
		quoted.append('"%s"' % item)
	return "PackedStringArray(%s)" % ", ".join(quoted)


func _v(v: Vector3) -> String:
	return "(%.3f, %.3f, %.3f)" % [v.x, v.y, v.z]
