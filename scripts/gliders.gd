class_name Gliders
extends Node3D
## Segelflugzeuge an sonnigen Nachmittagen über den Bergkämmen: In manchen Feldern (cell_size) mit einem hohen Kamm
## über einem Tal steht über dem Kamm ein Aufwind. Ein bis drei Segelflieger kreisen darin lautlos nach oben, gleiten
## dann zum nächsten Aufwind (zweiter hoher Punkt im Feld) und wieder zurück. Manchmal schleppt ein kleines
## Motorflugzeug einen vom Talboden hoch (Seil, Brummen im Code erzeugt) und klinkt ihn über dem Kamm aus.
## Die Wolken am Himmel sind nur im Himmels-Shader gemalt (ohne feste Lage), deshalb hängen die Aufwinde an den
## Kämmen und nicht an Wolken.
## Alles ist eine Rechnung aus Welt-Seed, Spieltag und Uhrzeit (WorldGen.hash_cell); die Bewegung läuft in „echten“
## Sekunden (Spielstunde × Sekunden pro Spielstunde). Modelle im Code (Rumpf, lange Flügel, T-Leitwerk; Schlepp-
## flugzeug mit Hochdecker-Flügel und Propeller), in der Ferne ausgeblendet.

@export var world_gen: WorldGen
@export var weather: Weather
@export var day_night: DayNight
@export var max_gliders: int = 8
## Kämme werden in Feldern dieser Größe (m) gesucht, so viele Felder um die Kamera
@export var cell_size: float = 3000.0
@export var cell_reach: int = 2
@export var cell_chance: float = 0.5
## Nachmittags von bis (Uhr)
@export var start_hour: float = 12.5
@export var end_hour: float = 18.0
## Der Kamm muss so viel höher sein als das Tal im Feld (m)
@export var min_relief: float = 250.0
## Kreisen: Tempo (m/s), Steigen (m/s), Halbmesser (m); Gleiten: Tempo (m/s)
@export var circle_speed: float = 24.0
@export var climb_rate: float = 2.0
@export var circle_radius := Vector2(80.0, 140.0)
@export var glide_speed: float = 30.0
## Schlepp: Anteil der Felder mit einem Schlepp am Tag, Tempo des Schleppflugzeugs (m/s), Seillänge (m), so lange
## fliegt es nach dem Ausklinken noch zurück (s)
@export var tow_chance: float = 0.5
@export var tow_speed: float = 35.0
@export var rope_length: float = 45.0
@export var return_seconds: float = 25.0
@export var visible_distance: float = 8000.0

const WING_SPAN: float = 15.0


class Glider:
	var key: String
	var thermal: Vector3
	var other: Vector3
	var base_altitude: float
	var radius: float
	var circle_time: float
	var glide_time: float
	var offset: float
	var turn: float
	var accent: Color
	var towed: bool = false
	var airfield: Vector3
	var tow_hour: float = 0.0


var _plans: Dictionary = {}
var _plan_day: int = -1
var _shown: Array = []
var _pool: Array = []  # {"node": MeshInstance3D, "key": String}
var _plane: Node3D
var _plane_sound: AudioStreamPlayer3D
var _rope: MeshInstance3D
var _timer: float = 0.0
var _material: StandardMaterial3D
## Für Tests (--balloons): Bedingungen ignorieren
var force: bool = false


## Material der Flugzeuge (auch für die Shader-Vorbereitung beim Laden)
func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.45
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _material


func _ready() -> void:
	var glider_mesh := _make_glider()
	var material := material()
	for i in max_gliders:
		var node := MeshInstance3D.new()
		node.mesh = glider_mesh
		node.material_override = material
		node.visible = false
		node.visibility_range_end = visible_distance
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_pool.append({"node": node, "key": ""})
	_plane = MeshInstance3D.new()
	(_plane as MeshInstance3D).mesh = _make_plane()
	(_plane as MeshInstance3D).material_override = material
	(_plane as MeshInstance3D).visibility_range_end = visible_distance
	_plane.visible = false
	add_child(_plane)
	_plane_sound = AudioStreamPlayer3D.new()
	_plane_sound.stream = _make_drone()
	_plane_sound.bus = "Umgebung"
	_plane_sound.unit_size = 70.0
	_plane_sound.max_distance = 2500.0
	_plane_sound.volume_db = -4.0
	_plane.add_child(_plane_sound)
	_rope = MeshInstance3D.new()
	var rope_mesh := BoxMesh.new()
	rope_mesh.size = Vector3(0.05, 0.05, 1.0)
	_rope.mesh = rope_mesh
	var rope_material := StandardMaterial3D.new()
	rope_material.albedo_color = Color(0.85, 0.85, 0.8)
	_rope.material_override = rope_material
	_rope.visible = false
	add_child(_rope)


func _process(delta: float) -> void:
	if world_gen == null or day_night == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.5
		_choose(camera.global_position, day_night.time_of_day)
	_place(day_night.time_of_day)


## Sonniger Nachmittag ohne Regen, nicht im Winter
func conditions_met() -> bool:
	if force:
		return true
	if weather == null:
		return false
	var hours := day_night.time_of_day
	if hours < start_hour or hours > end_hour:
		return false
	return weather.kind == Weather.Kind.CLEAR and weather.winter_weight() < 0.5 and Weather.rain_now < 0.01


func _choose(spot: Vector3, hours: float) -> void:
	_shown.clear()
	if not conditions_met():
		return
	var day := floori(day_night.moon_age)
	if day != _plan_day:
		_plan_day = day
		_plans.clear()
	var center := Vector2i(floori(spot.x / cell_size), floori(spot.z / cell_size))
	var candidates: Array = []
	for cx in range(center.x - cell_reach, center.x + cell_reach + 1):
		for cz in range(center.y - cell_reach, center.y + cell_reach + 1):
			var cell := Vector2i(cx, cz)
			if not _plans.has(cell):
				_plans[cell] = _plan_cell(cell, day)
			for g: Glider in _plans[cell]:
				var state := state_at(g, hours)
				if state.is_empty():
					continue
				var distance := (state["position"] as Vector3).distance_to(spot)
				if distance < visible_distance:
					candidates.append([distance, g])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry: Array in candidates.slice(0, max_gliders):
		_shown.append(entry[1])


## Segelflieger eines Felds: Aufwind über dem höchsten von 16 Punkten, zweiter Aufwind über dem höchsten Punkt, der
## mindestens 1,2 km weg ist; Tal = tiefster Punkt (dort startet ein Schlepp)
func _plan_cell(cell: Vector2i, day: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_gen.hash_cell(cell.x, cell.y, 9300 + day)
	if rng.randf() > cell_chance:
		return []
	var samples: Array[Vector3] = []
	for k in 16:
		var x := (cell.x + rng.randf()) * cell_size
		var z := (cell.y + rng.randf()) * cell_size
		samples.append(Vector3(x, world_gen.natural_height(x, z), z))
	samples.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)
	var top := samples[0]
	var valley := samples[-1]
	if top.y - valley.y < min_relief:
		return []
	var second := top + Vector3(1800.0, 0.0, 0.0)
	for p in samples.slice(1):
		if Vector2(p.x - top.x, p.z - top.z).length() > 1200.0:
			second = p
			break
	second.y = world_gen.natural_height(second.x, second.z)
	var result: Array = []
	var count := 1 + rng.randi() % 3
	var accents: Array[Color] = [Color("#D62828"), Color("#1D4E89"), Color("#2A9D8F"), Color("#F4A259")]
	for i in count + (1 if rng.randf() < tow_chance else 0):
		var g := Glider.new()
		g.key = "%d_%d_%d_%d" % [cell.x, cell.y, day, i]
		g.thermal = top + Vector3(rng.randf_range(-120.0, 120.0), 0.0, rng.randf_range(-120.0, 120.0))
		g.other = second + Vector3(rng.randf_range(-120.0, 120.0), 0.0, rng.randf_range(-120.0, 120.0))
		g.base_altitude = maxf(top.y, second.y) + rng.randf_range(180.0, 320.0)
		g.radius = rng.randf_range(circle_radius.x, circle_radius.y)
		g.circle_time = rng.randf_range(40.0, 70.0)
		g.glide_time = Vector2(g.other.x - g.thermal.x, g.other.z - g.thermal.z).length() / glide_speed
		g.offset = rng.randf() * (g.circle_time + g.glide_time) * 2.0
		g.turn = 1.0 if rng.randf() < 0.5 else -1.0
		g.accent = accents[rng.randi() % accents.size()]
		if i == count:
			g.towed = true
			g.airfield = valley
			g.tow_hour = start_hour + rng.randf_range(0.2, 2.5)
		result.append(g)
	return result


## Lage und Ausrichtung eines Segelfliegers zur Uhrzeit (leer = nicht in der Luft). Mit Schlepp: vorher am Seil
## hinter dem Motorflugzeug („plane“ im Ergebnis)
func state_at(g: Glider, hours: float) -> Dictionary:
	if hours < start_hour or hours > end_hour:
		return {}
	var per_hour := day_night.day_length_minutes * 60.0 / 24.0
	if g.towed:
		var since := (hours - g.tow_hour) * per_hour
		var tow_time := _tow_path(g)[2] as float
		if since < 0.0:
			return {}
		if since < tow_time:
			return _towed_state(g, since)
		# Ausgeklinkt: ab jetzt normal kreisen (Zeitplan beginnt mit dem Kreisen); das Schleppflugzeug fliegt noch
		# return_seconds sinkend zurück zum Tal
		var state := _free_state(g, since - tow_time, hours)
		var back := since - tow_time
		if back < return_seconds:
			var path := _tow_path(g)
			var release: Vector3 = path[1]
			var home := Vector3(g.airfield.x - release.x, 0.0, g.airfield.z - release.z).normalized()
			var position := release + home * tow_speed * back + Vector3.DOWN * 4.0 * back
			state["plane"] = Transform3D(_attitude(home, 0.12, 0.0), position)
		return state
	return _free_state(g, (hours - start_hour) * per_hour + g.offset, hours)


func _free_state(g: Glider, s: float, _hours: float) -> Dictionary:
	var cycle := g.circle_time + g.glide_time
	var n := floori(s / cycle)
	var u := s - n * cycle
	var from := g.thermal if n % 2 == 0 else g.other
	var to := g.other if n % 2 == 0 else g.thermal
	var low := g.base_altitude
	var high := g.base_altitude + climb_rate * g.circle_time
	if u < g.circle_time:
		var angle := u * circle_speed / g.radius * g.turn
		var position := Vector3(from.x + cos(angle) * g.radius, low + climb_rate * u, from.z + sin(angle) * g.radius)
		var forward := Vector3(-sin(angle), 0.0, cos(angle)) * g.turn
		return {"position": position, "basis": _attitude(forward, 0.0, 28.0 * g.turn), "towed": false}
	var k := (u - g.circle_time) / g.glide_time
	var start := Vector3(from.x + g.radius, 0.0, from.z)
	var end := Vector3(to.x - g.radius, 0.0, to.z)
	var position := start.lerp(end, k)
	position.y = lerpf(high, low, k)
	var forward := (end - start).normalized()
	var descent := (high - low) / maxf(g.glide_time * glide_speed, 1.0)
	return {"position": position, "basis": _attitude(forward, descent, 0.0), "towed": false}


## Schleppweg: [Start über dem Talboden, Ausklinkpunkt über dem Kamm, Dauer in Sekunden]
func _tow_path(g: Glider) -> Array:
	var from := g.airfield + Vector3(0.0, 60.0, 0.0)
	var to := Vector3(g.thermal.x + g.radius, g.base_altitude, g.thermal.z)
	return [from, to, maxf(from.distance_to(to) / tow_speed, 10.0)]


## Im Schlepp: Motorflugzeug fliegt vom Talboden steigend zum Aufwind, der Segelflieger hängt rope_length dahinter
func _towed_state(g: Glider, s: float) -> Dictionary:
	var path := _tow_path(g)
	var from: Vector3 = path[0]
	var to: Vector3 = path[1]
	var k_plane := clampf(s / (path[2] as float), 0.0, 1.0)
	var length := maxf(from.distance_to(to), 1.0)
	var k_glider := clampf(k_plane - rope_length / length, 0.0, 1.0)
	var plane_position := from.lerp(to, k_plane)
	var glider_position := from.lerp(to, k_glider)
	var forward := (to - from).normalized()
	var flat := Vector3(forward.x, 0.0, forward.z).normalized()
	return {"position": glider_position, "basis": _attitude(flat, -forward.y, 0.0), "towed": true,
		"plane": Transform3D(_attitude(flat, -forward.y, 0.0), plane_position)}


## Ausrichtung: Nase nach forward (waagerecht), Nase so weit nach unten (Steigung negativ = steigen), Schräglage in Grad
func _attitude(forward: Vector3, descent: float, bank_deg: float) -> Basis:
	var flat := Vector3(forward.x, 0.0, forward.z)
	if flat.length() < 0.001:
		flat = Vector3.BACK
	flat = flat.normalized()
	var nose := (flat - Vector3.UP * descent).normalized()
	var basis := Basis.looking_at(-nose, Vector3.UP)
	return Basis(nose, deg_to_rad(bank_deg)) * basis


func _place(hours: float) -> void:
	var used := {}
	var plane_state: Variant = null
	for g: Glider in _shown:
		var state := state_at(g, hours)
		if state.is_empty():
			continue
		var slot := _slot_for(g)
		if slot.is_empty():
			continue
		used[g.key] = true
		var node: MeshInstance3D = slot["node"]
		node.visible = true
		node.global_transform = Transform3D(state["basis"], state["position"])
		if state.has("plane"):
			plane_state = [state["plane"], state["position"], state.get("towed", false)]
	for slot: Dictionary in _pool:
		if not used.has(slot["key"]):
			(slot["node"] as MeshInstance3D).visible = false
			slot["key"] = ""
	# Schleppflugzeug und Seil
	_plane.visible = plane_state != null
	_rope.visible = plane_state != null and plane_state[2]
	if plane_state != null:
		var plane_transform: Transform3D = plane_state[0]
		_plane.global_transform = plane_transform
		if not _plane_sound.playing:
			_plane_sound.play()
		var tail := plane_transform.origin - plane_transform.basis.z * 3.5
		var nose: Vector3 = (plane_state[1] as Vector3) + plane_transform.basis.z * 3.6
		var middle := (tail + nose) * 0.5
		var length := tail.distance_to(nose)
		if length > 0.5:
			_rope.global_transform = Transform3D(Basis.looking_at(nose - tail, Vector3.UP).scaled(Vector3(1.0, 1.0, length)),
				middle)
	elif _plane_sound.playing:
		_plane_sound.stop()


func _slot_for(g: Glider) -> Dictionary:
	for slot: Dictionary in _pool:
		if slot["key"] == g.key:
			return slot
	for slot: Dictionary in _pool:
		if slot["key"] == "":
			slot["key"] = g.key
			return slot
	return {}


## Segelflugzeug: schlanker Rumpf (Nase +z), lange schmale Flügel mit etwas V-Form, T-Leitwerk, dunkle Haube
func _make_glider() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.95, 0.95, 0.93)
	_box(st, Vector3(0.0, 0.0, 1.2), Vector3(0.62, 0.75, 3.2), white)
	_box(st, Vector3(0.0, 0.05, -1.8), Vector3(0.3, 0.35, 3.0), white)
	_box(st, Vector3(0.0, 0.42, 1.6), Vector3(0.5, 0.25, 1.3), Color(0.08, 0.1, 0.12))
	for side: float in [1.0, -1.0]:
		# Flügel in zwei Stücken (innen breiter), leicht nach oben
		_panel(st, Vector3(side * 0.3, 0.32, 0.55), Vector3(side * 4.0, 0.45, 0.45), 0.95, 0.75, white)
		_panel(st, Vector3(side * 4.0, 0.45, 0.45), Vector3(side * WING_SPAN * 0.5, 0.7, 0.3), 0.75, 0.4, white)
		_panel(st, Vector3(side * 0.12, 1.25, -3.1), Vector3(side * 1.4, 1.25, -3.2), 0.55, 0.4, white)
	# Seitenleitwerk
	_fin(st, Vector3(0.0, 0.2, -2.9), Vector3(0.0, 1.25, -3.2), 0.9, white)
	return st.commit()


## Schleppflugzeug: Rumpf, Hochdecker-Flügel, Leitwerk, Propellerscheibe (rot-weiß)
func _make_plane() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := Color(0.78, 0.12, 0.1)
	var white := Color(0.95, 0.95, 0.93)
	_box(st, Vector3(0.0, 0.0, 0.6), Vector3(1.0, 1.1, 3.6), white)
	_box(st, Vector3(0.0, 0.1, -2.4), Vector3(0.5, 0.6, 2.8), red)
	_box(st, Vector3(0.0, 0.25, 2.55), Vector3(0.7, 0.7, 0.4), red)
	_box(st, Vector3(0.0, 0.25, 2.8), Vector3(1.9, 0.12, 0.05), Color(0.1, 0.1, 0.1))
	for side: float in [1.0, -1.0]:
		_panel(st, Vector3(side * 0.4, 0.7, 0.8), Vector3(side * 5.2, 0.75, 0.8), 1.5, 1.3, red if side > 0.0 else white)
		_panel(st, Vector3(side * 0.2, 0.25, -3.6), Vector3(side * 1.8, 0.25, -3.6), 0.8, 0.6, white)
	_fin(st, Vector3(0.0, 0.3, -3.4), Vector3(0.0, 1.5, -3.8), 1.0, red)
	return st.commit()


func _box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	for axis in 3:
		for s: float in [1.0, -1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			var c := center + n * h[axis]
			var quad := [c - u - v, c + u - v, c + u + v, c - u + v]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(color)
				st.set_normal(n)
				st.add_vertex(quad[i])


## Flügelstück von root bis tip (Mitte der Vorderkante), Tiefe innen und außen, beidseitig sichtbar
func _panel(st: SurfaceTool, root: Vector3, tip: Vector3, root_chord: float, tip_chord: float, color: Color) -> void:
	var a := root
	var b := tip
	var c := tip - Vector3(0.0, 0.0, tip_chord)
	var d := root - Vector3(0.0, 0.0, root_chord)
	var normal := (b - a).cross(d - a).normalized()
	if normal.y < 0.0:
		normal = -normal
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_color(color)
		st.set_normal(normal)
		st.add_vertex(p)


func _fin(st: SurfaceTool, bottom: Vector3, top: Vector3, chord: float, color: Color) -> void:
	var a := bottom
	var b := top
	var c := top - Vector3(0.0, 0.0, chord * 0.6)
	var d := bottom - Vector3(0.0, 0.0, chord)
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_color(color)
		st.set_normal(Vector3.RIGHT)
		st.add_vertex(p)


## Brummen des Schleppflugzeugs: Vierzylinder bei ~2400/min (80 Hz) mit Obertönen und etwas Rauschen (1 s Schleife)
func _make_drone() -> AudioStreamWAV:
	var rate := 22050
	var count := rate
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var data := PackedByteArray()
	data.resize(count * 2)
	var noise := 0.0
	for i in count:
		var t := float(i) / rate
		var value := 0.0
		for harmonic in range(1, 7):
			value += sin(TAU * 80.0 * harmonic * t) / harmonic
		value += 0.5 * sin(TAU * 40.0 * t)
		noise += (rng.randf_range(-1.0, 1.0) - noise) * 0.2
		value = value * 0.35 + noise * 0.25
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 26000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream


## Für Fotos und Tests: wo fliegen gerade Segelflieger? (dazu alle Schlepps des Tages in der Nähe ausgeben)
func debug_list(spot: Vector3) -> Array:
	_choose(spot, day_night.time_of_day)
	for cell: Vector2i in _plans:
		for g: Glider in _plans[cell]:
			if g.towed:
				print("SCHLEPP um %.2f Uhr vom Tal %s zum Kamm %s" % [g.tow_hour, g.airfield.round(), g.thermal.round()])
	var result: Array = []
	for g: Glider in _shown:
		var state := state_at(g, day_night.time_of_day)
		if not state.is_empty():
			var p: Vector3 = state["position"]
			state["ground"] = world_gen.natural_height(p.x, p.z)
			if g.towed:
				state["tow_hour"] = g.tow_hour
			result.append(state)
	return result
