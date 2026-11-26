class_name RoutePlanner
extends Node
## Routenvorschläge vom Navi (Karte M > „Routenvorschläge“): drei bis fünf Touren ab der Position des Autos –
## Panoramarunde (Pässe, Aussichtspunkte, Talsperren), Seenrunde, Dörfertour, Tunneltour als Rundkurs zurück zum
## Start, Autobahn-Etappe von A nach B und abends „Zum Sonnenuntergang“ (endet rechtzeitig an einem Aussichtspunkt
## mit Blick nach Westen, wenn einer erreichbar ist).
## Geplant wird auf dem Orts-Graphen des Straßennetzes (Orte und Verbindungen stehen ohne Wegsuche fest, wie beim
## Navi): Erst sammelt der Hauptthread die Orte und Verbindungen im Umkreis (in Häppchen, die Karte ist pausiert),
## dann sucht ein Hintergrund-Auftrag (WorkerThreadPool) die Touren: Merkmale je Verbindung aus der Welt-Formel
## (Aussichtspunkt nach Viewpoints.has_spot, Staumauer, See in der Nähe, Pass = die Luftlinie steigt weit über beide
## Orte, Tunnel wahrscheinlich, wenn sie sehr weit darüber steigt), Rundkurs = Start → Station A → Station B →
## Start (kürzeste Wege, schon gefahrene Stücke zählen viermal). Alles aus Seed und Startpunkt (gleicher Start =
## gleiche Vorschläge). Gefahren wird über das Navi (Navigation.start_tour), das jede Etappe auf echten Straßen
## plant und bei einem weggefallenen Abschnitt neu plant.

signal finished

@export var roads: RoadNetwork
@export var world_gen: WorldGen
@export var navigation: Navigation
@export var day_night: DayNight
@export var car: Car
## Umkreis in Ortszellen (je cell_size, 1,2 km), so viele Orte pro Bild sammeln
@export var radius_cells: int = 12
@export var cells_per_frame: int = 90
## Durchschnittstempo für die Dauer (km/h), Umweg-Faktor gegenüber der Luftlinie
@export var road_kmh: float = 65.0
@export var highway_kmh: float = 125.0
@export var detour_factor: float = 1.3
## Wunschlänge der Rundkurse (m)
@export var loop_length := Vector2(18000.0, 70000.0)
@export var loop_target: float = 40000.0

var busy: bool = false
var suggestions: Array = []

var _cells_todo: Array[Vector2i] = []
## Ort -> {"node": Vector3, "name": String, "big": bool}
var _places: Dictionary = {}
## Verbindungen: Schlüssel (Vector3i wie im RoadNetwork)
var _keys: Array[Vector3i] = []
var _start_cell := Vector2i.ZERO
var _start := Vector3.ZERO
var _hours: float = 12.0
var _per_hour: float = 25.0
var _highway: Dictionary = {}
var _task: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Vorschläge ab der aktuellen Position berechnen (Ergebnis in suggestions, dann Signal finished)
func request() -> void:
	if busy or roads == null or car == null:
		return
	busy = true
	suggestions = []
	_places.clear()
	_keys.clear()
	_start = car.global_position
	_start_cell = Vector2i(floori(_start.x / roads.cell_size), floori(_start.z / roads.cell_size))
	_hours = day_night.time_of_day if day_night else 12.0
	_per_hour = (day_night.day_length_minutes if day_night else 10.0) * 60.0 / 24.0
	_cells_todo.clear()
	for dz in range(-radius_cells, radius_cells + 1):
		for dx in range(-radius_cells, radius_cells + 1):
			if dx * dx + dz * dz <= radius_cells * radius_cells:
				_cells_todo.append(_start_cell + Vector2i(dx, dz))
	_highway = {}


func _process(_delta: float) -> void:
	if not busy:
		return
	if not _cells_todo.is_empty():
		for i in mini(cells_per_frame, _cells_todo.size()):
			_collect(_cells_todo.pop_back())
		if _cells_todo.is_empty():
			_highway = _find_highway_stage()
			_task = WorkerThreadPool.add_task(_compute, false, "Routenvorschläge")
		return
	if _task != -1 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		busy = false
		finished.emit()


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Ort und seine Verbindungen nach rechts und nach vorne (Hauptthread: das Straßennetz merkt sich Orte)
func _collect(cell: Vector2i) -> void:
	var node: Variant = roads.node_at(cell)
	if node == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = world_gen.hash_cell(cell.x, cell.y, 2207)
	rng.randi_range(3, 8)
	_places[cell] = {"node": node, "name": roads.highways.place_name(cell) if roads.highways else "Ort",
		"big": rng.randf() < 0.1}
	# Wie das Navi: nur Verbindungen, deren Straße nicht schon weggefallen ist (zu steil, Überlappung)
	for dir in 2:
		var key := Vector3i(cell.x, cell.y, dir)
		if roads._edge_exists(cell, dir) and not roads._missing.has(key) and roads.edge_status(key) != 2:
			_keys.append(key)


## Autobahn-Etappe: nächste Anschlussstelle (bis 6 km) und eine 18–40 km weiter auf derselben Autobahn
func _find_highway_stage() -> Dictionary:
	if roads.highways == null or navigation == null:
		return {}
	var best: Variant = null
	var best_distance := 6000.0
	for cell: Vector2i in _places:
		var node: Vector3 = _places[cell]["node"]
		var distance := Vector2(node.x - _start.x, node.z - _start.z).length()
		if distance > best_distance:
			continue
		var ids: Array = navigation._interchanges_of(cell)
		if not ids.is_empty():
			best_distance = distance
			best = [cell, ids[0]]
	if best == null:
		return {}
	var id: Vector3i = best[1]
	var from: Vector3 = _places[best[0]]["node"]
	for step: int in [1, -1]:
		for n in range(4, 40):
			var k := id.z + step * n * HighwayLayout.INTERCHANGE_EVERY
			var other := roads.highways.interchange_at(id.x, id.y, k)
			if other.is_empty():
				continue
			var cell: Vector2i = other["cell"]
			var node: Variant = roads.node_at(cell)
			if node == null:
				continue
			var distance := Vector2((node as Vector3).x - from.x, (node as Vector3).z - from.z).length()
			if distance >= 18000.0 and distance <= 40000.0:
				return {"entry": best[0], "entry_node": from, "exit": cell, "exit_node": node,
					"name": roads.highways.place_name(cell), "distance": distance}
			if distance > 40000.0:
				break
	return {}


# ---------------------------------------------------------------------------
# Hintergrund: Merkmale und Touren
# ---------------------------------------------------------------------------

func _compute() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_gen.hash_cell(_start_cell.x, _start_cell.y, 9700)
	# Nachbarn je Ort: [Nachbar, Schlüssel]
	var links: Dictionary = {}
	var features: Dictionary = {}
	for key: Vector3i in _keys:
		var a := Vector2i(key.x, key.y)
		var b := a + (Vector2i(1, 0) if key.z == 0 else Vector2i(0, 1))
		if not _places.has(a) or not _places.has(b):
			continue
		if not links.has(a):
			links[a] = []
		if not links.has(b):
			links[b] = []
		(links[a] as Array).append([b, key])
		(links[b] as Array).append([a, key])
		features[key] = _features(key, _places[a]["node"], _places[b]["node"])
	if not links.has(_start_cell):
		# Auto steht nicht an einem Ort mit Straßen: nächsten Ort mit Verbindungen nehmen
		var best := INF
		for cell: Vector2i in links:
			var node: Vector3 = _places[cell]["node"]
			var d := Vector2(node.x - _start.x, node.z - _start.z).length()
			if d < best:
				best = d
				_start_cell = cell
	if not links.has(_start_cell):
		return
	var result: Array = []
	for theme: String in ["panorama", "seen", "doerfer", "tunnel"]:
		var tour := _best_loop(theme, links, features, rng)
		if not tour.is_empty():
			result.append(tour)
	if not _highway.is_empty():
		result.append(_highway_tour())
	var sunset := _sunset_tour(links, features)
	if not sunset.is_empty():
		result.insert(0, sunset)
	# Gleiche Strecke unter zwei Namen? Dann nur die erste behalten
	var seen := {}
	for tour: Dictionary in result:
		var signature := str(tour["cells"])
		if seen.has(signature):
			continue
		seen[signature] = true
		suggestions.append(tour)


## Merkmale einer Verbindung aus der Welt-Formel (geschätzt, die Straße ist noch nicht berechnet)
func _features(key: Vector3i, a: Vector3, b: Vector3) -> Dictionary:
	var top := -INF
	for i in range(1, 10):
		var p := a.lerp(b, i / 10.0)
		top = maxf(top, world_gen.natural_height(p.x, p.z))
	var ends := maxf(a.y, b.y)
	var climb := top - ends
	var middle := (a + b) * 0.5
	var lakes := world_gen.lakes_near(Rect2(middle.x - 500.0, middle.z - 500.0, 1000.0, 1000.0), true, false)
	var reservoir := false
	var lake_ids: Array[Vector2i] = []
	for lake: WorldGen.Lake in lakes:
		reservoir = reservoir or lake.reservoir
		lake_ids.append(Vector2i(roundi(lake.center.x), roundi(lake.center.y)))
	return {"length": a.distance_to(b) * detour_factor, "viewpoint": Viewpoints.has_spot(world_gen, key),
		"dam": world_gen.dam_for_road(key) != null, "lake": not lakes.is_empty(), "reservoir": reservoir,
		"lakes": lake_ids,
		"pass": climb > 120.0 and climb < 300.0, "tunnel": climb >= 300.0,
		"highest": ends + clampf(climb, 0.0, 300.0) * 0.8}


## Wie interessant eine Verbindung für ein Thema ist (0 = gar nicht)
func _bonus(theme: String, f: Dictionary) -> float:
	match theme:
		"panorama":
			return (2.0 if f["pass"] else 0.0) + (1.5 if f["viewpoint"] else 0.0) + (1.5 if f["dam"] else 0.0)
		"seen":
			return (2.0 if f["lake"] else 0.0) + (2.0 if f["dam"] else 0.0) + (0.5 if f["reservoir"] else 0.0)
		"tunnel":
			return 3.0 if f["tunnel"] else 0.0
	return 0.0


## Bester Rundkurs für ein Thema: Stationen A und B unter den interessanten Orten (3–12 km weit, verschiedene
## Richtungen), Wege dazwischen nach Thema gewichtet
func _best_loop(theme: String, links: Dictionary, features: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var start_node: Vector3 = _places[_start_cell]["node"]
	var spots: Array[Vector2i] = []
	for cell: Vector2i in links:
		var node: Vector3 = _places[cell]["node"]
		var distance := Vector2(node.x - start_node.x, node.z - start_node.z).length()
		if distance < 3000.0 or distance > 12000.0:
			continue
		var interesting := false
		if theme == "doerfer":
			interesting = true
		else:
			for link: Array in links[cell]:
				interesting = interesting or _bonus(theme, features[link[1]]) > 0.0
		if interesting:
			spots.append(cell)
	if spots.size() < 2:
		return {}
	var best: Dictionary = {}
	var best_score := -INF
	for attempt in 24:
		var a: Vector2i = spots[rng.randi() % spots.size()]
		var b: Vector2i = spots[rng.randi() % spots.size()]
		if a == b:
			continue
		var pa: Vector3 = _places[a]["node"]
		var pb: Vector3 = _places[b]["node"]
		var angle := absf(Vector2(pa.x - start_node.x, pa.z - start_node.z).angle_to(
			Vector2(pb.x - start_node.x, pb.z - start_node.z)))
		if angle < 0.6 or angle > 2.6:
			continue
		var used := {}
		var path: Array[Vector2i] = [_start_cell]
		var ok := true
		for goal: Vector2i in [a, b, _start_cell]:
			var leg := _shortest(path[-1], goal, links, features, theme, used)
			if leg.is_empty():
				ok = false
				break
			for i in range(1, leg.size()):
				path.append(leg[i])
		if not ok:
			continue
		var tour := _describe(theme, path, links, features)
		var length: float = tour["length"]
		if length < loop_length.x or length > loop_length.y:
			continue
		var score: float = tour["score"] - absf(length - loop_target) / 15000.0
		if score > best_score:
			best_score = score
			best = tour
	return best


## Kürzester Weg (Dijkstra) mit Gewicht Länge / (1 + Bonus); schon benutzte Verbindungen zählen viermal
func _shortest(from: Vector2i, to: Vector2i, links: Dictionary, features: Dictionary, theme: String,
		used: Dictionary) -> Array[Vector2i]:
	var cost := {from: 0.0}
	var previous := {}
	var open: Array[Vector2i] = [from]
	var done := {}
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if cost[open[i]] < cost[open[best]]:
				best = i
		var cell: Vector2i = open[best]
		open.remove_at(best)
		if cell == to:
			break
		if done.has(cell):
			continue
		done[cell] = true
		for link: Array in links.get(cell, []):
			var next: Vector2i = link[0]
			var f: Dictionary = features[link[1]]
			var weight: float = f["length"] / (1.0 + 0.6 * _bonus(theme, f))
			if used.has(link[1]):
				weight *= 4.0
			var total: float = cost[cell] + weight
			if total < cost.get(next, INF):
				cost[next] = total
				previous[next] = [cell, link[1]]
				open.append(next)
	if not previous.has(to) and from != to:
		return []
	var path: Array[Vector2i] = [to]
	var at := to
	while at != from:
		var step: Array = previous[at]
		used[step[1]] = true
		at = step[0]
		path.push_front(at)
	return path


## Tour beschreiben: Länge, Dauer, Merkmale, Stationen (für das Navi), Linie für die Vorschau
func _describe(theme: String, path: Array[Vector2i], links: Dictionary, features: Dictionary) -> Dictionary:
	var length := 0.0
	var counts := {"pass": 0, "viewpoint": 0, "dam": 0, "lake": 0, "tunnel": 0, "village": 0}
	var highest := 0.0
	var points := PackedVector3Array()
	var stops: Array = []
	var seen_keys := {}
	var villages := {}
	var lakes := {}
	for i in path.size():
		var cell := path[i]
		points.append(_places[cell]["node"])
		if i > 0 and i < path.size() - 1 and cell != _start_cell:
			villages[cell] = true
		if i == 0:
			continue
		var key := _key_between(path[i - 1], cell, links)
		if seen_keys.has(key):
			length += features[key]["length"]
			continue
		seen_keys[key] = true
		var f: Dictionary = features[key]
		length += f["length"]
		highest = maxf(highest, f["highest"])
		var label := ""
		for name: String in ["pass", "viewpoint", "dam", "tunnel"]:
			if f[name]:
				counts[name] += 1
		for id: Vector2i in f["lakes"]:
			lakes[id] = true
		if f["dam"]:
			label = "Talsperre bei %s"
		elif f["viewpoint"] and theme != "tunnel":
			label = "Aussichtspunkt bei %s"
		elif f["pass"] and theme == "panorama":
			label = "Pass bei %s"
		elif f["lake"] and theme == "seen":
			label = "See bei %s"
		elif f["tunnel"] and theme == "tunnel":
			label = "Tunnel bei %s"
		if label != "" and stops.size() < 5:
			stops.append({"position": _places[cell]["node"], "name": label, "place": _places[cell]["name"]})
	counts["village"] = villages.size() if theme == "doerfer" else 0
	counts["lake"] = lakes.size()
	# Dörfertour: die größeren Dörfer als Stationen
	if theme == "doerfer":
		for cell: Vector2i in villages:
			if stops.size() < 4 and (_places[cell]["big"] or stops.size() < 2):
				stops.append({"position": _places[cell]["node"], "name": "%s", "place": _places[cell]["name"]})
	# Stationen in Fahrreihenfolge, am Ende zurück zum Start
	stops.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return _index_on(points, x["position"]) < _index_on(points, y["position"]))
	stops.append({"position": _start, "name": "Zurück zum Start", "place": ""})
	var score := 0.0
	match theme:
		"panorama":
			score = counts["pass"] * 2.0 + counts["viewpoint"] * 1.5 + counts["dam"] * 1.5
		"seen":
			score = counts["lake"] * 1.5 + counts["dam"] * 2.0
		"doerfer":
			score = counts["village"] * 1.0
		"tunnel":
			score = counts["tunnel"] * 3.0
	if score <= 0.0:
		score = -100.0
	return {"theme": theme, "title": _title(theme), "loop": true, "length": length,
		"minutes": length / (road_kmh / 3.6) / 60.0, "counts": counts, "highest": highest, "score": score,
		"points": points, "stops": stops, "cells": path}


func _key_between(a: Vector2i, b: Vector2i, links: Dictionary) -> Vector3i:
	for link: Array in links.get(a, []):
		if link[0] == b:
			return link[1]
	return Vector3i.ZERO


func _index_on(points: PackedVector3Array, p: Vector3) -> int:
	for i in points.size():
		if points[i].distance_to(p) < 1.0:
			return i
	return points.size()


func _title(theme: String) -> String:
	return {"panorama": "Panoramarunde", "seen": "Seenrunde", "doerfer": "Dörfertour", "tunnel": "Tunneltour",
		"autobahn": "Autobahn-Etappe", "sonne": "Zum Sonnenuntergang"}.get(theme, theme)


## Autobahn-Etappe: zur nächsten Anschlussstelle, dann 18–40 km auf der Autobahn bis zur Ausfahrt
func _highway_tour() -> Dictionary:
	var entry: Vector3 = _highway["entry_node"]
	var exit: Vector3 = _highway["exit_node"]
	var access := Vector2(entry.x - _start.x, entry.z - _start.z).length() * detour_factor
	var stretch: float = _highway["distance"] * 1.08
	var length := access + stretch
	var minutes := (access / (road_kmh / 3.6) + stretch / (highway_kmh / 3.6)) / 60.0
	return {"theme": "autobahn", "title": _title("autobahn"), "loop": false, "length": length, "minutes": minutes,
		"counts": {}, "highest": 0.0, "score": 0.0, "points": PackedVector3Array([_start, entry, exit]),
		"stops": [{"position": exit, "name": "Ausfahrt %s", "place": _highway["name"]}],
		"cells": [_highway["entry"], _highway["exit"]], "highway": true}


## Abends: Aussichtspunkt mit Blick nach Westen (Gelände 2 km westlich deutlich tiefer), vor Sonnenuntergang
## erreichbar (Rest-Spielzeit × Sekunden pro Spielstunde × Tempo)
func _sunset_tour(links: Dictionary, features: Dictionary) -> Dictionary:
	var sunset := day_night.sunset_hour if day_night else 20.0
	if _hours < sunset - 5.0 or _hours > sunset - 0.2:
		return {}
	var reach := (sunset - 0.2 - _hours) * _per_hour * road_kmh / 3.6
	var best: Variant = null
	var best_distance := INF
	for cell: Vector2i in links:
		var node: Vector3 = _places[cell]["node"]
		var distance := Vector2(node.x - _start.x, node.z - _start.z).length() * detour_factor
		if distance > reach or distance > best_distance:
			continue
		var has_view := false
		for link: Array in links[cell]:
			has_view = has_view or features[link[1]]["viewpoint"]
		if not has_view:
			continue
		if world_gen.natural_height(node.x - 2000.0, node.z) > node.y - 40.0:
			continue
		best = cell
		best_distance = distance
	if best == null:
		return {}
	var node: Vector3 = _places[best]["node"]
	return {"theme": "sonne", "title": _title("sonne"), "loop": false, "length": best_distance,
		"minutes": best_distance / (road_kmh / 3.6) / 60.0, "counts": {"viewpoint": 1}, "highest": node.y,
		"score": 0.0, "points": PackedVector3Array([_start, node]),
		"stops": [{"position": node, "name": "Aussichtspunkt bei %s", "place": _places[best]["name"]}],
		"cells": [best]}


## Kurzer Text, was unterwegs kommt (für die Karte): „2 Pässe · 1 Talsperre · 3 Aussichtspunkte · höchster Punkt 820 m“
static func summary(tour: Dictionary) -> String:
	var parts: Array[String] = []
	var counts: Dictionary = tour.get("counts", {})
	var names := [["pass", "Pass", "Pässe"], ["dam", "Talsperre", "Talsperren"], ["viewpoint", "Aussichtspunkt",
		"Aussichtspunkte"], ["lake", "See", "Seen"], ["tunnel", "Tunnel", "Tunnel"], ["village", "Dorf", "Dörfer"]]
	for entry: Array in names:
		var n: int = counts.get(entry[0], 0)
		if n > 0:
			# Tunnel sind geschätzt (ob einer gebaut wird, entscheidet erst die Wegsuche der Straße)
			parts.append((Lang.t("ca. %d %s") if entry[0] == "tunnel" else "%d %s") % [n,
				Lang.t(entry[1] if n == 1 else entry[2])])
	if tour.get("highway", false):
		parts.append(Lang.t("Autobahn bis %s") % tour["stops"][0]["place"])
	if tour.get("highest", 0.0) > 200.0:
		parts.append(Lang.t("höchster Punkt ca. %d m") % (roundi(tour["highest"] / 10.0) * 10))
	return "  ·  ".join(parts)


## Name einer Station („Talsperre bei Tannbach“)
static func stop_name(stop: Dictionary) -> String:
	var text: String = stop["name"]
	return Lang.t(text) % stop["place"] if text.contains("%s") else Lang.t(text)
