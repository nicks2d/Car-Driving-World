class_name HotAirBalloons
extends Node3D
## Heißluftballons an ruhigen, klaren Morgen (Frühling bis Herbst, wenig Wind, kein Regen) von Sonnenaufgang bis
## etwa end_hour: In manchen größeren Tälern starten ein bis drei Ballone (insgesamt höchstens max_balloons in der
## Nähe), steigen auf, fahren langsam auf und ab, treiben mit dem Wind und landen gegen end_hour wieder.
## Alles ist eine Rechnung aus Welt-Seed, Spieltag und Uhrzeit (WorldGen.hash_cell): Dieselbe Uhrzeit zeigt dieselben
## Ballone am selben Ort, auch nach Zeitraffer. Ab und zu feuert der Brenner: Die Hülle leuchtet unten von innen
## (balloon.gdshader), ein Licht flackert, und aus der Nähe faucht es (Ton im Code erzeugt).
## Modell im Code: Hülle mit 16 Bahnen (Farben und Muster aus dem Seed), Korb und Seile; ab lod_distance eine
## einfachere Hülle.

@export var world_gen: WorldGen
@export var weather: Weather
@export var day_night: DayNight
@export var max_balloons: int = 5
## Täler werden in Feldern dieser Größe (m) gesucht, so viele Felder um die Kamera
@export var cell_size: float = 4000.0
@export var cell_reach: int = 2
## Anteil der Felder mit Ballonen an einem passenden Morgen
@export var cell_chance: float = 0.45
## Bis zu dieser Uhrzeit fahren sie (dann sind sie gelandet)
@export var end_hour: float = 10.0
## Tempo im Wind (m/s), Reisehöhe über dem Startplatz (m)
@export var drift_speed := Vector2(1.8, 3.5)
@export var cruise_height := Vector2(180.0, 600.0)
## Sichtweite (m), ab hier die einfache Hülle
@export var visible_distance: float = 10000.0
@export var lod_distance: float = 1500.0
## Brenner: alle so viele Sekunden für burn_seconds
@export var burn_period := Vector2(18.0, 40.0)
@export var burn_seconds: float = 3.5

const ENVELOPE_HEIGHT: float = 18.0
const ENVELOPE_RADIUS: float = 8.5
## Umriss der Hülle von unten (Öffnung) nach oben: (Höhe, Halbmesser) als Anteil
const PROFILE: Array[Vector2] = [Vector2(0.0, 0.2), Vector2(0.07, 0.33), Vector2(0.18, 0.6), Vector2(0.32, 0.85),
	Vector2(0.47, 0.97), Vector2(0.6, 1.0), Vector2(0.72, 0.96), Vector2(0.83, 0.82), Vector2(0.91, 0.6),
	Vector2(0.97, 0.3), Vector2(1.0, 0.0)]
const PALETTES: Array = [
	[Color("#E63B2E"), Color("#F6C23E"), Color("#2E5FA8")], [Color("#1F8A70"), Color("#F2E8CF"), Color("#E07A1F")],
	[Color("#7B2CBF"), Color("#F72585"), Color("#FFD166")], [Color("#0B6E99"), Color("#FFFFFF"), Color("#E63946")],
	[Color("#F4A259"), Color("#5B8E7D"), Color("#BC4B51")], [Color("#FFD60A"), Color("#003566"), Color("#FFFFFF")],
	[Color("#2A9D8F"), Color("#E9C46A"), Color("#E76F51")], [Color("#D62828"), Color("#FFFFFF"), Color("#003049")]]


## Ein Ballon des Tages (alles fest aus dem Seed)
class Balloon:
	var key: String
	var start: Vector3
	var launch_hour: float
	var direction: Vector2
	var speed: float
	var cruise: float
	var phase: float
	var burn_period: float
	var palette: Array
	var pattern: int


var _plans: Dictionary = {}  # Feld -> Array[Balloon] (für _plan_day)
var _plan_day: int = -1
## Pool: Knoten je Ballon (Wurzel, Hülle nah, Hülle fern, Licht, Ton), belegt mit einem Schlüssel
var _pool: Array = []
var _timer: float = 0.0
var _shown: Array = []  # [Balloon, Position, Brennen] der gezeigten
var _material: ShaderMaterial
var _basket_mesh: ArrayMesh
var _roar: AudioStreamWAV
## Für Tests (--balloons): Bedingungen ignorieren, Ballone ausgeben
var force: bool = false


## Material der Hülle (auch für die Shader-Vorbereitung beim Laden)
func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/balloon.gdshader")
		_material.set_shader_parameter("envelope_height", ENVELOPE_HEIGHT)
	return _material


func _ready() -> void:
	material()
	_basket_mesh = _make_basket()
	_roar = _make_roar()
	for i in max_balloons:
		var root := Node3D.new()
		root.visible = false
		add_child(root)
		var near := MeshInstance3D.new()
		near.material_override = _material
		near.visibility_range_end = lod_distance
		near.visibility_range_end_margin = 100.0
		near.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		root.add_child(near)
		var far := MeshInstance3D.new()
		far.material_override = _material
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		far.visibility_range_begin = lod_distance
		far.visibility_range_begin_margin = 100.0
		far.visibility_range_end = visible_distance
		far.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		root.add_child(far)
		var basket := MeshInstance3D.new()
		basket.mesh = _basket_mesh
		basket.visibility_range_end = lod_distance * 2.0
		root.add_child(basket)
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 2.0, 0.0)
		light.light_color = Color(1.0, 0.6, 0.25)
		light.omni_range = 16.0
		light.light_energy = 0.0
		light.shadow_enabled = false
		light.visible = false
		root.add_child(light)
		var sound := AudioStreamPlayer3D.new()
		sound.stream = _roar
		sound.bus = "Umgebung"
		sound.unit_size = 25.0
		sound.max_distance = 700.0
		sound.volume_db = -80.0
		root.add_child(sound)
		_pool.append({"root": root, "near": near, "far": far, "light": light, "sound": sound, "key": ""})


func _process(delta: float) -> void:
	if world_gen == null or day_night == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var hours := day_night.time_of_day
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.5
		_choose(camera.global_position, hours)
	_place(hours)


## Passt das Wetter? Morgens zwischen Sonnenaufgang und end_hour, klar und ruhig, nicht im Winter
func conditions_met() -> bool:
	if force:
		return true
	if weather == null:
		return false
	var hours := day_night.time_of_day
	if hours < day_night.sunrise_hour or hours > end_hour + 0.2:
		return false
	return weather.kind == Weather.Kind.CLEAR and weather.winter_weight() < 0.5 and weather.wind_vector().length() < 1.25 \
		and Weather.rain_now < 0.01 and Weather.snow_now < 0.01


## Welche Ballone sind gerade in der Luft und am nächsten? (zweimal pro Sekunde)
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
			for b: Balloon in _plans[cell]:
				var state := state_at(b, hours)
				if state.is_empty():
					continue
				var p: Vector3 = state["position"]
				var distance := p.distance_to(spot)
				if distance < visible_distance:
					candidates.append([distance, b])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry: Array in candidates.slice(0, max_balloons):
		_shown.append(entry[1])


## Ballone eines Felds an diesem Tag: in einem größeren Tal (tiefster von 16 Punkten, ringsum im Mittel mindestens
## 90 m höher, nicht im See), ein bis drei, gemeinsam mit dem Wind
func _plan_cell(cell: Vector2i, day: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_gen.hash_cell(cell.x, cell.y, 9100 + day)
	if rng.randf() > cell_chance:
		return []
	var best := Vector3(0.0, INF, 0.0)
	for k in 16:
		var x := (cell.x + rng.randf()) * cell_size
		var z := (cell.y + rng.randf()) * cell_size
		var h := world_gen.natural_height(x, z)
		if h < best.y:
			best = Vector3(x, h, z)
	var ring := 0.0
	for k in 8:
		var a := TAU * k / 8.0
		ring += world_gen.natural_height(best.x + cos(a) * 1500.0, best.z + sin(a) * 1500.0)
	if ring / 8.0 < best.y + 90.0:
		return []
	var lakes := world_gen.lakes_near(Rect2(best.x - 500.0, best.z - 500.0, 1000.0, 1000.0))
	var result: Array = []
	var wind := Vector2(1.6, 0.9).normalized()
	for i in 1 + rng.randi() % 3:
		var b := Balloon.new()
		b.key = "%d_%d_%d_%d" % [cell.x, cell.y, day, i]
		var offset := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 400.0)
		var x := best.x + offset.x
		var z := best.z + offset.y
		var ground := world_gen.natural_height(x, z)
		if world_gen.water_level_at(x, z, lakes) > ground:
			continue
		b.start = Vector3(x, ground, z)
		b.launch_hour = day_night.sunrise_hour + rng.randf_range(0.1, 0.9)
		b.direction = wind.rotated(rng.randf_range(-0.25, 0.25))
		b.speed = rng.randf_range(drift_speed.x, drift_speed.y)
		b.cruise = rng.randf_range(cruise_height.x, cruise_height.y)
		b.phase = rng.randf() * TAU
		b.burn_period = rng.randf_range(burn_period.x, burn_period.y)
		b.palette = PALETTES[rng.randi() % PALETTES.size()]
		b.pattern = rng.randi() % 4
		result.append(b)
	return result


## Lage und Brenner eines Ballons zur Uhrzeit (leer = nicht in der Luft). Die Bewegung läuft in „echten“ Sekunden
## (Spielstunde × Sekunden pro Spielstunde), sonst würden die Ballone bei schnellem Spieltag davonrasen.
func state_at(b: Balloon, hours: float) -> Dictionary:
	var per_hour := day_night.day_length_minutes * 60.0 / 24.0
	var s := (hours - b.launch_hour) * per_hour
	var flight := (end_hour - b.launch_hour) * per_hour
	if s < 0.0 or s > flight:
		return {}
	var up := smoothstep(0.0, 40.0, s)
	var down := 1.0 - smoothstep(flight - 40.0, flight, s)
	var height := (b.cruise + sin(s / 18.0 + b.phase) * 45.0) * up * down + 2.0
	var drift := b.direction * b.speed * s
	var x := b.start.x + drift.x
	var z := b.start.z + drift.y
	var ground := world_gen.natural_height(x, z)
	var y := maxf(b.start.y + height, ground + 2.0 + 30.0 * up * down)
	# Brenner: regelmäßig, beim Aufsteigen öfter
	var period := b.burn_period * (0.5 if up < 1.0 else 1.0)
	var burn := 1.0 if fposmod(s + b.phase * 10.0, period) < burn_seconds else 0.0
	if down < 1.0:
		burn = 0.0
	return {"position": Vector3(x, y, z), "burn": burn}


## Gezeigte Ballone auf die Knoten verteilen und hinstellen (jedes Bild)
func _place(hours: float) -> void:
	var used := {}
	for b: Balloon in _shown:
		var state := state_at(b, hours)
		if state.is_empty():
			continue
		var slot := _slot_for(b, used)
		if slot.is_empty():
			continue
		used[b.key] = true
		var root: Node3D = slot["root"]
		root.visible = true
		root.global_position = state["position"]
		var burn: float = state["burn"]
		var shown_burn: float = slot.get("burn", 0.0)
		shown_burn = move_toward(shown_burn, burn, get_process_delta_time() * 6.0)
		slot["burn"] = shown_burn
		(slot["near"] as MeshInstance3D).set_instance_shader_parameter("burn", shown_burn)
		(slot["far"] as MeshInstance3D).set_instance_shader_parameter("burn", shown_burn)
		var light: OmniLight3D = slot["light"]
		light.visible = shown_burn > 0.02
		light.light_energy = shown_burn * (5.0 + sin(Time.get_ticks_msec() * 0.03) * 1.2)
		var sound: AudioStreamPlayer3D = slot["sound"]
		if shown_burn > 0.02:
			if not sound.playing:
				sound.play()
			sound.volume_db = linear_to_db(shown_burn) + 2.0
		elif sound.playing:
			sound.stop()
	for slot: Dictionary in _pool:
		if not used.has(slot["key"]):
			(slot["root"] as Node3D).visible = false
			(slot["sound"] as AudioStreamPlayer3D).stop()
			slot["key"] = ""


## Knoten für einen Ballon: derselbe wie zuletzt, sonst ein freier (Hülle mit seinen Farben neu bauen)
func _slot_for(b: Balloon, used: Dictionary) -> Dictionary:
	for slot: Dictionary in _pool:
		if slot["key"] == b.key:
			return slot
	for slot: Dictionary in _pool:
		if slot["key"] == "" or (not used.has(slot["key"]) and not _is_shown(slot["key"])):
			slot["key"] = b.key
			(slot["near"] as MeshInstance3D).mesh = _make_envelope(b, 16, PROFILE.size())
			(slot["far"] as MeshInstance3D).mesh = _make_envelope(b, 8, 6)
			return slot
	return {}


func _is_shown(key: String) -> bool:
	for b: Balloon in _shown:
		if b.key == key:
			return true
	return false


## Hülle: gores Bahnen rundum, rings Ringe von unten nach oben (aus PROFILE), Farben nach Muster
func _make_envelope(b: Balloon, gores: int, rings: int) -> ArrayMesh:
	var profile: Array[Vector2] = []
	for i in rings:
		var t := float(i) / (rings - 1)
		profile.append(_profile_at(t))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for g in gores:
		var a0 := TAU * g / gores
		var a1 := TAU * (g + 1) / gores
		for r in rings - 1:
			var color := _gore_color(b, g, r, rings)
			var p00 := _ring_point(profile[r], a0)
			var p01 := _ring_point(profile[r], a1)
			var p10 := _ring_point(profile[r + 1], a0)
			var p11 := _ring_point(profile[r + 1], a1)
			for p: Vector3 in [p00, p10, p11, p00, p11, p01]:
				st.set_color(color)
				st.set_normal(Vector3(p.x, (p.y - ENVELOPE_HEIGHT * 0.55) * 0.6, p.z).normalized())
				st.add_vertex(p)
	return st.commit()


func _profile_at(t: float) -> Vector2:
	for i in PROFILE.size() - 1:
		if t <= PROFILE[i + 1].x:
			var k := (t - PROFILE[i].x) / maxf(PROFILE[i + 1].x - PROFILE[i].x, 0.0001)
			return PROFILE[i].lerp(PROFILE[i + 1], k)
	return PROFILE[-1]


func _ring_point(point: Vector2, angle: float) -> Vector3:
	return Vector3(cos(angle) * point.y * ENVELOPE_RADIUS, point.x * ENVELOPE_HEIGHT, sin(angle) * point.y * ENVELOPE_RADIUS)


## Muster: 0 = Bahnen abwechselnd, 1 = Bahnen und breites Band, 2 = Zickzack, 3 = drei Farben im Wechsel
func _gore_color(b: Balloon, gore: int, ring: int, rings: int) -> Color:
	var p: Array = b.palette
	var t := float(ring) / (rings - 1)
	match b.pattern:
		0:
			return p[gore % 2]
		1:
			return p[2] if t > 0.35 and t < 0.6 else p[gore % 2]
		2:
			return p[(gore + ring) % 2]
		_:
			return p[gore % 3]


## Korb mit Seilen und Brennergestell (ein Mesh, Punktfarben)
func _make_basket() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wicker := Color("#7A5230")
	_box(st, Vector3(0.0, -5.2, 0.0), Vector3(1.4, 1.1, 1.4), wicker)
	_box(st, Vector3(0.0, -2.2, 0.0), Vector3(0.6, 0.35, 0.6), Color("#3A3A3C"))
	var mouth := ENVELOPE_RADIUS * PROFILE[0].y
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var from := Vector3(corner.x * 0.65, -4.65, corner.y * 0.65)
		var to := Vector3(corner.x * mouth * 0.7, 0.1, corner.y * mouth * 0.7)
		_rope(st, from, to, Color("#2A2A2A"))
	return st.commit()


func _box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f: Array in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var c := center + n * h
		var du := u * h
		var dv := v * h
		var quad := [c - du - dv, c + du - dv, c + du + dv, c - du + dv]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(color)
			st.set_normal(n)
			st.add_vertex(quad[i])


func _rope(st: SurfaceTool, from: Vector3, to: Vector3, color: Color) -> void:
	var direction := (to - from).normalized()
	var side := direction.cross(Vector3.UP).normalized() * 0.03
	for pair: Array in [[side, Vector3.ZERO], [Vector3.ZERO, side]]:
		var a := from - side
		var b := from + side
		var c := to + side
		var d := to - side
		for p: Vector3 in [a, b, c, a, c, d]:
			st.set_color(color)
			st.set_normal(side.normalized().cross(direction))
			st.add_vertex(p)
		side = side.cross(direction).normalized() * 0.03


## Fauchen des Brenners: Rauschen, tief gefiltert, mit Flackern (1,5 s, Schleife)
func _make_roar() -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * 1.5)
	var fade := int(rate * 0.15)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var samples := PackedFloat32Array()
	samples.resize(count)
	var a := 0.0
	var b := 0.0
	for i in count:
		var flicker := 0.75 + 0.25 * sin(i * TAU * 9.0 / rate) * sin(i * TAU * 3.3 / rate)
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.35
		b += (a - b) * 0.08
		samples[i] = (a * 0.5 + b * 2.0) * flicker
	for i in fade:
		var w := float(i) / fade
		samples[i] = samples[i] * w + samples[count - fade + i] * (1.0 - w)
	var data := PackedByteArray()
	data.resize((count - fade) * 2)
	for i in count - fade:
		data.encode_s16(i * 2, int(clampf(samples[i] * 0.8, -1.0, 1.0) * 30000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count - fade
	return stream


## Für Fotos und Tests: wo fliegen gerade Ballone? (Lage, Brenner)
func debug_list(spot: Vector3) -> Array:
	_choose(spot, day_night.time_of_day)
	var result: Array = []
	for b: Balloon in _shown:
		var state := state_at(b, day_night.time_of_day)
		if not state.is_empty():
			var p: Vector3 = state["position"]
			state["ground"] = world_gen.natural_height(p.x, p.z)
			result.append(state)
	return result
