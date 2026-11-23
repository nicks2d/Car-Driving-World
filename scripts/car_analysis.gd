class_name CarAnalysis
extends RefCounted
## Erkennt an einem fremden Automodell (eigene Autos, CustomCars), so gut es geht: Drehung (vorne = +z wie bei den
## Profilen), Maßstab, Räder, Lack, Glas, Scheinwerfer, Rücklichter, Reifen, Felgen, Kennzeichen, Maße und die Art des
## Autos. Läuft im Hintergrund auf der frisch geladenen Szene (noch nicht im Baum). Ergebnis als Dictionary mit
## deutschen Schlüsseln (so steht es auch in Eigene Autos/.cache/*.cfg).
## Materialien werden einzeln geprüft (mit ihrer eigenen Lage im Auto), Räder als ganze Teile: Ein Teil zählt als
## Rad, wenn sein Name passt oder alle seine Materialien passen; Teile, die genau um ein Rad liegen (Reifen um die
## Felge, Bremsscheibe), gehören dazu.

## Namen von Teilen und Materialien (klein geschrieben geprüft)
const WHEEL_WORDS := "(wheel|tire|tyre|felge|reifen|rims?$|(^|[^a-z])rims?([^a-z]|$)|alloy|brake.?dis[ck]|dis[ck]s?$)"
const TIRE_WORDS := "(tire|tyre|rubber|reifen)"
const RIM_WORDS := "(rims?$|(^|[^a-z])rims?([^a-z]|$)|felge|alloy)"
const PAINT_WORDS := "(paint|(^|[^a-z])lack|lackierung|body.?col|livery)"
const GLASS_WORDS := "(glass|(^|[^a-z])glas([^a-z]|$)|window|windshield|windscreen|scheibe)"
const HEAD_WORDS := "(head.?light|head.?lamp|front.?light|front.?lamp|scheinwerfer|(^|[^a-z])hl([^a-z]|$)|high.?beam|low.?beam)"
const TAIL_WORDS := "(tail.?light|tail.?lamp|rear.?light|rear.?lamp|brake.?light|stop.?light|rueck|rück|(^|[^a-z])tl([^a-z]|$)|(^|[^a-z])brake([^a-z]|$)|red.?(glass|lens))"
const PLATE_WORDS := "(plate|licen[cs]e|kennzeichen|nummernschild)"
## Leuchten ohne vorne/hinten im Namen („MAT_Light“): leuchten vorne als Scheinwerfer, hinten als Rücklicht
const LIGHT_WORDS := "(light|lamp|leuchte|(^|[^a-z])led([^a-z]|$))"
## So viel der Fläche einer allgemeinen Leuchte muss im vorderen oder hinteren Drittel liegen (sonst z. B. Farbe)
const LIGHT_AT_ENDS := 0.6


static func analyze(root: Node3D) -> Dictionary:
	var parts: Array = []
	_collect(root, Transform3D.IDENTITY, parts)
	if parts.is_empty():
		return {"fehler": "Die Datei enthält kein Modell"}
	# Längste waagerechte Achse nach z (die Profile erwarten vorne = +z)
	var box := _merged(parts)
	var rotation := 0.0
	if box.size.x > box.size.z * 1.1:
		rotation = 90.0
		_turn(parts, Basis(Vector3.UP, deg_to_rad(90.0)))
		box = _merged(parts)
	# Räder: erst über Namen, sonst runde Teile unten an den Ecken
	var wheels := _wheels_by_name(parts, box)
	if wheels.is_empty():
		wheels = _wheels_by_shape(parts, box)
	if not wheels.is_empty():
		wheels = _with_concentric(parts, wheels, box)
	# Vorne oder hinten? Scheinwerfer/Rücklichter, sonst liegt die Kabine (Glas) eher hinter der Mitte
	var head := _without_wheel_materials(_materials(parts, HEAD_WORDS), parts, wheels)
	var tail := _without_wheel_materials(_materials(parts, TAIL_WORDS), parts, wheels)
	var glass := _glass(parts, head, tail)
	var front_sign := 0.0
	var middle_z := box.get_center().z
	if not head.is_empty():
		front_sign += signf(_center_z(parts, head) - middle_z)
	if not tail.is_empty():
		front_sign -= signf(_center_z(parts, tail) - middle_z)
	if front_sign == 0.0 and not glass.is_empty():
		front_sign = -signf(_center_z(parts, glass) - middle_z)
	if front_sign < 0.0:
		rotation += 180.0
		_turn(parts, Basis(Vector3.UP, PI))
		box = _merged(parts)
	# Allgemeine Leuchten (erst jetzt, die Richtung steht fest): vorne Scheinwerfer, hinten Rücklicht
	var lights := _end_lights(parts, wheels, box, head + tail)
	head.append_array(lights)
	tail.append_array(lights)
	for material in lights:
		if glass.has(material):
			glass.remove_at(glass.find(material))
	# Maßstab: echte Länge 2,6–6,5 m bleibt, sonst auf 4,4 m (bzw. glatter Faktor wie 100 bei cm)
	var length := box.size.z
	var scale := 1.0 if length >= 2.6 and length <= 6.5 else _scale_for(length)
	# Ecken (Mitte der Räder): gemessen oder geschätzt
	var corners := _corner_centers(wheels, box)
	if corners.is_empty():
		corners = estimated_corners(box)
	var radius := 0.0
	for part: Dictionary in wheels:
		for b: AABB in _corner_boxes(part, box.get_center()).values():
			radius = maxf(radius, b.size.y * 0.5)
	if radius <= 0.0:
		radius = box.size.z * 0.07
	var body_bottom := INF
	for part: Dictionary in parts:
		if not wheels.has(part):
			body_bottom = minf(body_bottom, (part["box"] as AABB).position.y)
	var size := box.size * scale
	var paint := _paint(parts, wheels, glass + head + tail)
	var result := {
		"drehung": fposmod(rotation, 360.0),
		"massstab": scale,
		"raeder": _names(wheels),
		"lack": paint,
		"glas": glass,
		"reifen": _materials(parts, TIRE_WORDS),
		"felgen": _materials(parts, RIM_WORDS),
		"scheinwerfer": head,
		"ruecklichter": tail,
		"kennzeichen": _names(_parts_named(parts, PLATE_WORDS)),
		"radstand": ((corners[0].z + corners[1].z) - (corners[2].z + corners[3].z)) * 0.5 * scale,
		"spur": absf(corners[0].x - corners[1].x) * scale,
		"radius": clampf(radius * scale, 0.22, 0.5),
		"groesse": size,
		"bodenfreiheit": clampf((body_bottom - box.position.y) * scale, 0.08, 0.35) if body_bottom < INF else 0.15,
		"raeder_einzeln": not wheels.is_empty(),
		"lackfarbe": _paint_color(parts, paint),
		"art": _kind(size),
	}
	return result


## Räder ohne eigene Teile: an den üblichen Stellen (gut 30 % der Länge vor und hinter der Mitte, Spur etwa
## 80 % der Breite, Radius 7 % der Länge über dem Boden). Ecken wie bei CarModel: 0 vorne links (+x, +z) …
static func estimated_corners(box: AABB) -> Array[Vector3]:
	var c := box.get_center()
	var dz := box.size.z * 0.31
	var dx := box.size.x * 0.4
	var y := box.position.y + box.size.z * 0.07
	return [Vector3(c.x + dx, y, c.z + dz), Vector3(c.x - dx, y, c.z + dz), Vector3(c.x + dx, y, c.z - dz),
		Vector3(c.x - dx, y, c.z - dz)]


# ---------------------------------------------------------------------------

## Alle Meshes mit Lage (Kiste im Raum der Szene), Namen und ihren Flächen (Material, eigene Kiste, Dreiecke)
static func _collect(node: Node, parent_transform: Transform3D, parts: Array) -> void:
	var here := parent_transform
	if node is Node3D:
		here = parent_transform * (node as Node3D).transform
	var mi := node as MeshInstance3D
	if mi and mi.mesh and mi.visible:
		var names: Array[String] = []
		var n: Node = mi
		while n:
			names.append(String(n.name).to_lower())
			n = n.get_parent()
		var surfaces: Array = []
		var array_mesh := mi.mesh as ArrayMesh
		for s in mi.mesh.get_surface_count():
			var material := mi.get_active_material(s)
			var standard := material as BaseMaterial3D
			var vertices: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] if array_mesh else PackedVector3Array()
			var surface_box := AABB()
			if not vertices.is_empty():
				surface_box = AABB(vertices[0], Vector3.ZERO)
				for v in vertices:
					surface_box = surface_box.expand(v)
			surfaces.append({"material": material.resource_name if material else "",
				"lower": material.resource_name.to_lower() if material else "",
				"transparent": standard != null and (standard.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
					or standard.albedo_color.a < 0.95),
				"albedo": standard.albedo_color if standard else Color.WHITE,
				"box": here * surface_box, "triangles": _surface_size(mi.mesh, s) / 3})
		parts.append({"node": String(mi.name), "names": names, "box": here * mi.mesh.get_aabb(), "surfaces": surfaces,
			"mesh": mi.mesh, "transform": here})
	for child in node.get_children():
		_collect(child, here, parts)


## Indizes (bzw. Punkte) einer Fläche: Maß für die Zahl der Dreiecke
static func _surface_size(mesh: Mesh, surface: int) -> int:
	var array_mesh := mesh as ArrayMesh
	if array_mesh == null:
		return 0
	var indices := array_mesh.surface_get_array_index_len(surface)
	return indices if indices > 0 else array_mesh.surface_get_array_len(surface)


static func _merged(parts: Array) -> AABB:
	var box: AABB = parts[0]["box"]
	for part: Dictionary in parts:
		box = box.merge(part["box"])
	return box


static func _turn(parts: Array, basis: Basis) -> void:
	for part: Dictionary in parts:
		part["box"] = Transform3D(basis) * (part["box"] as AABB)
		part["transform"] = Transform3D(basis) * (part["transform"] as Transform3D)
		for surface: Dictionary in part["surfaces"]:
			surface["box"] = Transform3D(basis) * (surface["box"] as AABB)


static func _regex(words: String) -> RegEx:
	var regex := RegEx.new()
	regex.compile(words)
	return regex


## Materialien, deren Name passt (jedes Material einzeln)
static func _materials(parts: Array, words: String) -> PackedStringArray:
	var regex := _regex(words)
	var result := PackedStringArray()
	for part: Dictionary in parts:
		for surface: Dictionary in part["surfaces"]:
			if surface["material"] != "" and regex.search(surface["lower"]) and not result.has(surface["material"]):
				result.append(surface["material"])
	return result


## Materialien, die nur an Rädern vorkommen, aus der Liste nehmen
static func _without_wheel_materials(materials: PackedStringArray, parts: Array, wheels: Array) -> PackedStringArray:
	var on_body := {}
	for part: Dictionary in parts:
		if wheels.has(part):
			continue
		for surface: Dictionary in part["surfaces"]:
			on_body[surface["material"]] = true
	var result := PackedStringArray()
	for material in materials:
		if on_body.has(material):
			result.append(material)
	return result


## Glas: Name passt, oder das Material ist durchsichtig (aber keine Leuchte)
static func _glass(parts: Array, head: PackedStringArray, tail: PackedStringArray) -> PackedStringArray:
	var result := PackedStringArray()
	for material in _materials(parts, GLASS_WORDS):
		if not head.has(material) and not tail.has(material):
			result.append(material)
	for part: Dictionary in parts:
		for surface: Dictionary in part["surfaces"]:
			var material: String = surface["material"]
			if surface["transparent"] and material != "" and not result.has(material) and not head.has(material) \
					and not tail.has(material):
				result.append(material)
	return result


## Mitte (z) der Flächen mit diesen Materialien, nach Dreiecken gewichtet
static func _center_z(parts: Array, materials: PackedStringArray) -> float:
	var sum := 0.0
	var weight := 0.0
	for part: Dictionary in parts:
		for surface: Dictionary in part["surfaces"]:
			if materials.has(surface["material"]):
				var w := maxf(float(surface["triangles"]), 1.0)
				sum += (surface["box"] as AABB).get_center().z * w
				weight += w
	return sum / weight if weight > 0.0 else 0.0


## Teile, deren Name (bis zwei Ebenen darüber) passt oder deren Materialien alle passen
static func _parts_named(parts: Array, words: String) -> Array:
	var regex := _regex(words)
	var result: Array = []
	for part: Dictionary in parts:
		var hit := false
		for text: String in (part["names"] as Array).slice(0, 3):
			if regex.search(text):
				hit = true
		var all_materials := not (part["surfaces"] as Array).is_empty()
		for surface: Dictionary in part["surfaces"]:
			if not regex.search(surface["lower"]):
				all_materials = false
		if hit or all_materials:
			result.append(part)
	return result


static func _wheels_by_name(parts: Array, box: AABB) -> Array:
	var result: Array = []
	for part: Dictionary in _parts_named(parts, WHEEL_WORDS):
		var part_box: AABB = part["box"]
		# Nur niedrige Teile unten (sonst wäre es die Karosserie); ein Teil darf alle vier Räder enthalten
		if part_box.size.y < box.size.z * 0.3 and part_box.get_center().y < box.position.y + box.size.y * 0.55:
			result.append(part)
	return result if _corners_covered(result, box) >= 3 else []


## Runde Teile (Seitenansicht etwa so hoch wie lang, schmal) unten an den Ecken
static func _wheels_by_shape(parts: Array, box: AABB) -> Array:
	var result: Array = []
	for part: Dictionary in parts:
		var b: AABB = part["box"]
		var round_side := absf(b.size.y - b.size.z) < maxf(b.size.y, b.size.z) * 0.25
		var narrow := b.size.x < b.size.y * 0.75
		var sized := b.size.y > box.size.z * 0.08 and b.size.y < box.size.z * 0.3
		var low := b.get_center().y < box.position.y + box.size.y * 0.45
		var outside := absf(b.get_center().x - box.get_center().x) > box.size.x * 0.25
		if round_side and narrow and sized and low and outside:
			result.append(part)
	return result if _corners_covered(result, box) >= 4 else []


## Teile, die genau um ein erkanntes Rad liegen (gleiche Achse, ähnliche Größe): Reifen um die Felge, Bremsscheibe,
## auch der Reifen um eine Bremsscheibe (bis doppelt so groß; seitlich darf er etwas weiter außen sitzen)
static func _with_concentric(parts: Array, wheels: Array, box: AABB) -> Array:
	var result := wheels.duplicate()
	for part: Dictionary in parts:
		if result.has(part):
			continue
		var b: AABB = part["box"]
		if b.size.y > box.size.z * 0.25:
			continue
		for wheel: Dictionary in wheels:
			var w: AABB = wheel["box"]
			var radius := maxf(w.size.y, b.size.y) * 0.5
			var offset := b.get_center() - w.get_center()
			var close := Vector2(offset.y, offset.z).length() < radius * 0.35 and absf(offset.x) < radius * 0.8
			var similar := b.size.y < w.size.y * 2.0 and b.size.y > w.size.y * 0.45 and b.size.z < w.size.z * 2.2
			if close and similar:
				result.append(part)
				break
	return result


static func _corner_of(p: Vector3, middle: Vector3) -> int:
	return (0 if p.z > middle.z else 2) + (0 if p.x > middle.x else 1)


static func _corners_covered(wheels: Array, box: AABB) -> int:
	var corners := {}
	for part: Dictionary in wheels:
		for corner: int in _corner_boxes(part, box.get_center()):
			corners[corner] = true
	return corners.size()


## Kiste des Teils je Ecke (ein Teil mit allen vier Rädern zerfällt in vier): Ecke -> AABB
static func _corner_boxes(part: Dictionary, middle: Vector3) -> Dictionary:
	var b: AABB = part["box"]
	var spans_x := b.position.x < middle.x and b.end.x > middle.x
	var spans_z := b.position.z < middle.z and b.end.z > middle.z
	if not spans_x and not spans_z:
		return {_corner_of(b.get_center(), middle): b}
	# Über die Mitte hinweg: Punkte nach Ecken sortieren
	var result := {}
	var mesh: Mesh = part["mesh"]
	var to_root: Transform3D = part["transform"]
	for s in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for i in range(0, vertices.size(), 3):
			var p := to_root * vertices[i]
			var corner := _corner_of(p, middle)
			result[corner] = AABB(p, Vector3.ZERO) if not result.has(corner) else (result[corner] as AABB).expand(p)
	return result


## Mitte der Räder je Ecke (fehlende Ecken geschätzt; leer ohne Räder)
static func _corner_centers(wheels: Array, box: AABB) -> Array[Vector3]:
	if wheels.is_empty():
		return []
	var sums: Array[AABB] = [AABB(), AABB(), AABB(), AABB()]
	var used := [false, false, false, false]
	for part: Dictionary in wheels:
		var boxes := _corner_boxes(part, box.get_center())
		for corner: int in boxes:
			var b: AABB = boxes[corner]
			sums[corner] = b if not used[corner] else sums[corner].merge(b)
			used[corner] = true
	var result: Array[Vector3] = []
	var estimate := estimated_corners(box)
	for corner in 4:
		result.append(sums[corner].get_center() if used[corner] else estimate[corner])
	return result


## Allgemeine Leuchten-Materialien (Name passt, nicht schon Scheinwerfer/Rücklicht, nicht nur am Rad), deren Fläche
## zum größten Teil im vorderen oder hinteren Drittel liegt
static func _end_lights(parts: Array, wheels: Array, box: AABB, known: PackedStringArray) -> PackedStringArray:
	var result := PackedStringArray()
	var third := box.size.z / 3.0
	for material in _without_wheel_materials(_materials(parts, LIGHT_WORDS), parts, wheels):
		if known.has(material):
			continue
		# Punkte zählen (eine Fläche kann Scheinwerfer und Rücklichter zugleich enthalten, ihre Kiste läge dann mittig)
		var at_ends := 0
		var total := 0
		for part: Dictionary in parts:
			var surfaces: Array = part["surfaces"]
			for s in surfaces.size():
				if surfaces[s]["material"] != material:
					continue
				var to_root: Transform3D = part["transform"]
				var vertices: PackedVector3Array = (part["mesh"] as Mesh).surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for i in range(0, vertices.size(), 4):
					var z := (to_root * vertices[i]).z
					total += 1
					if z > box.end.z - third or z < box.position.z + third:
						at_ends += 1
		if total > 0 and float(at_ends) / total >= LIGHT_AT_ENDS:
			result.append(material)
	return result


## Maßstab für Modelle in falscher Einheit: liegt der Faktor auf 4,4 m nahe an 10, 100, 1000 (oder 0,1 …), diesen
## nehmen (dann stimmt die echte Größe), sonst auf 4,4 m
static func _scale_for(length: float) -> float:
	var wanted := 4.4 / maxf(length, 0.000001)
	var power := pow(10.0, roundf(log(wanted) / log(10.0)))
	if length * power >= 2.6 and length * power <= 6.5:
		return power
	return wanted


static func _names(parts: Array) -> PackedStringArray:
	var result := PackedStringArray()
	for part: Dictionary in parts:
		if not result.has(part["node"]):
			result.append(part["node"])
	return result


## Lack: Materialname mit paint/Lack…, sonst das helle Material mit der größten Fläche an der Karosserie
static func _paint(parts: Array, wheels: Array, excluded: PackedStringArray) -> PackedStringArray:
	var named := _materials(parts, PAINT_WORDS)
	if not named.is_empty():
		return named
	var skip := _regex(TIRE_WORDS + "|" + RIM_WORDS)
	var weight := {}
	for part: Dictionary in parts:
		if wheels.has(part):
			continue
		for surface: Dictionary in part["surfaces"]:
			var material: String = surface["material"]
			if material == "" or excluded.has(material) or surface["transparent"] or skip.search(surface["lower"]):
				continue
			var c: Color = surface["albedo"]
			if c.r * 0.3 + c.g * 0.59 + c.b * 0.11 < 0.06:
				continue
			# Große Flächen zählen mehr als viele kleine Dreiecke
			var b: AABB = surface["box"]
			var area := b.size.x * b.size.z + b.size.y * b.size.z + b.size.x * b.size.y
			weight[material] = float(weight.get(material, 0.0)) + area
	var best := ""
	for material: String in weight:
		if best == "" or weight[material] > weight[best]:
			best = material
	return PackedStringArray([best]) if best != "" else PackedStringArray()


static func _paint_color(parts: Array, paint: PackedStringArray) -> Color:
	for part: Dictionary in parts:
		for surface: Dictionary in part["surfaces"]:
			if paint.has(surface["material"]):
				var c: Color = surface["albedo"]
				return Color(c.r, c.g, c.b, 1.0)
	return Color(0.6, 0.6, 0.62)


## Art nach Maßen (Meter): SUV hoch, Sportwagen flach, Kleinwagen kurz, sonst Limousine
static func _kind(size: Vector3) -> String:
	if size.y > 1.58:
		return "suv"
	if size.y < 1.33:
		return "sportwagen"
	if size.z < 4.1:
		return "kleinwagen"
	return "limousine"
