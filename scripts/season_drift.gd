class_name SeasonDrift
extends Node3D
## Was je nach Jahreszeit durch die Luft treibt:
##  - Herbst: Laub fällt aus den Kronen der Laubbäume in der Nähe (überall, nicht nur hinter dem Auto wie bei
##    AutumnLeaves), taumelt und treibt mit dem Wind.
##  - Frühling: weiße und rosa Blütenblätter aus denselben Kronen; leichter, sie treiben weiter (auch über die Straße).
##  - Frühling (etwas auch im Sommer) bei Tag und trocken: Pollen, winzige helle Pünktchen rund um die Kamera.
## Die Laubbäume in der Nähe sucht ein Hintergrund-Auftrag aus den Kacheln (TerrainManager.broadleaf_buffers_near),
## sobald man ein Stück weitergefahren ist; jede Krone bekommt ein paar Startpunkte. Ohne Laubbäume fällt nichts.

@export var terrain: TerrainManager
@export var weather: Weather
@export var day_night: DayNight
## Kronen so weit um die Kamera (m), höchstens so viele (die nächsten)
@export var tree_radius: float = 55.0
@export var max_trees: int = 90
## Teilchen höchstens gleichzeitig: Blätter bzw. Blüten, Pollen
@export var max_leaves: int = 700
@export var max_pollen: int = 180
## So viele Laubbäume in der Nähe ergeben die volle Menge
@export var full_trees: float = 25.0
## Neu suchen, wenn sich die Kamera so weit bewegt hat (m)
@export var refresh_distance: float = 15.0

const POINTS_PER_TREE: int = 4

var _from_trees: GPUParticles3D
var _pollen: GPUParticles3D
var _leaf_mesh: QuadMesh
var _petal_mesh: QuadMesh
var _leaf_ramp: GradientTexture1D
var _petal_ramp: GradientTexture1D
var _petals: bool = false
var _task_id: int = -1
## Ergebnis des Hintergrund-Auftrags: Startpunkte (relativ zu _found_at) und Zahl der Bäume
var _found_points := PackedVector3Array()
var _found_trees: int = 0
var _found_at := Vector3.ZERO
var _last_search := Vector3(INF, 0.0, INF)
var _tree_count: int = 0
var _timer: float = 0.0


func _ready() -> void:
	_leaf_mesh = _quad(Vector2(0.2, 0.14), 1.5, 4.0)
	_petal_mesh = _quad(Vector2(0.09, 0.07), 0.8, 2.0)
	_leaf_ramp = _ramp([Color(0.85, 0.45, 0.08), Color(0.9, 0.7, 0.15), Color(0.55, 0.12, 0.05)])
	_petal_ramp = _ramp([Color(1.0, 1.0, 0.97), Color(1.0, 0.86, 0.9), Color(0.98, 0.74, 0.82)])

	_from_trees = GPUParticles3D.new()
	_from_trees.amount = max_leaves
	_from_trees.lifetime = 10.0
	_from_trees.local_coords = false
	_from_trees.emitting = false
	_from_trees.visibility_aabb = AABB(Vector3(-80.0, -40.0, -80.0), Vector3(160.0, 60.0, 160.0))
	_from_trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	process.spread = 30.0
	process.angular_velocity_min = -240.0
	process.angular_velocity_max = 240.0
	process.scale_min = 0.7
	process.scale_max = 1.3
	# Flattern: leichte Wirbel
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 1.5
	process.turbulence_noise_scale = 3.0
	process.turbulence_influence_min = 0.04
	process.turbulence_influence_max = 0.12
	# Am Ende schrumpfen (dann sind sie meist am Boden angekommen)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.85, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	var shrink_texture := CurveTexture.new()
	shrink_texture.curve = shrink
	process.scale_curve = shrink_texture
	_from_trees.process_material = process
	_from_trees.draw_pass_1 = _leaf_mesh
	process.color_initial_ramp = _leaf_ramp
	add_child(_from_trees)

	_pollen = GPUParticles3D.new()
	_pollen.amount = max_pollen
	_pollen.lifetime = 6.0
	_pollen.local_coords = false
	_pollen.emitting = false
	_pollen.visibility_aabb = AABB(Vector3(-40.0, -15.0, -40.0), Vector3(80.0, 30.0, 80.0))
	_pollen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(22.0, 3.5, 22.0)
	drift.direction = Vector3(0.0, 1.0, 0.0)
	drift.spread = 180.0
	drift.initial_velocity_min = 0.05
	drift.initial_velocity_max = 0.3
	drift.turbulence_enabled = true
	drift.turbulence_noise_strength = 1.0
	drift.turbulence_noise_scale = 5.0
	drift.turbulence_influence_min = 0.03
	drift.turbulence_influence_max = 0.08
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.2, 1.0))
	fade.add_point(Vector2(0.8, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	var fade_texture := CurveTexture.new()
	fade_texture.curve = fade
	drift.scale_curve = fade_texture
	drift.color = Color(1.0, 0.95, 0.75)
	_pollen.process_material = drift
	var mote := QuadMesh.new()
	mote.size = Vector2(0.03, 0.03)
	var mote_material := StandardMaterial3D.new()
	mote_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_material.vertex_color_use_as_albedo = true
	mote_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mote_material.albedo_texture = _round_texture()
	mote_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mote_material.alpha_scissor_threshold = 0.5
	mote_material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	mote_material.distance_fade_min_distance = 0.4
	mote_material.distance_fade_max_distance = 1.2
	mote.material = mote_material
	_pollen.draw_pass_1 = mote
	add_child(_pollen)


func _exit_tree() -> void:
	if _task_id != -1:
		WorkerThreadPool.wait_for_task_completion(_task_id)
		_task_id = -1


func _process(delta: float) -> void:
	if terrain == null or weather == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var spot := camera.global_position
	if _task_id != -1 and WorkerThreadPool.is_task_completed(_task_id):
		WorkerThreadPool.wait_for_task_completion(_task_id)
		_task_id = -1
		_apply_points()
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.25
	var autumn := weather.autumn_weight()
	var spring := weather.spring_weight()
	var wind := weather.wind_vector()
	var wet := clampf(weather.wetness, 0.0, 1.0)
	# Bäume in der Nähe neu suchen (im Hintergrund), wenn Herbst oder Frühling ist und man weitergefahren ist
	if autumn + spring > 0.05 and _task_id == -1 \
			and Vector2(spot.x - _last_search.x, spot.z - _last_search.z).length() > refresh_distance:
		_last_search = spot
		var buffers := terrain.broadleaf_buffers_near(spot, tree_radius)
		_task_id = WorkerThreadPool.add_task(_find_crowns.bind(spot, buffers), false, "Laubbäume suchen")
	_update_from_trees(autumn, spring, wind, wet)
	# Pollen: Frühling (Sommer ein wenig), nur bei Tag und trocken, rund um die Kamera
	var summer := clampf(1.0 - autumn - spring - weather.snow_ground, 0.0, 1.0)
	var daylight := day_night.daylight if day_night else 1.0
	var pollen := (spring + 0.25 * summer) * smoothstep(0.3, 0.7, daylight) * (1.0 - wet) * (1.0 - weather.shelter)
	_pollen.emitting = pollen > 0.03
	_pollen.amount_ratio = clampf(pollen, 0.0, 1.0)
	_pollen.global_position = spot
	var drift := _pollen.process_material as ParticleProcessMaterial
	drift.gravity = Vector3(wind.x * 0.06, 0.01, wind.z * 0.06)


## Laub (Herbst) oder Blüten (Frühling): was gerade überwiegt; Menge nach Jahreszeit, Bäumen und Wind
func _update_from_trees(autumn: float, spring: float, wind: Vector3, wet: float) -> void:
	var petals := spring > autumn
	if petals != _petals:
		_petals = petals
		_from_trees.draw_pass_1 = _petal_mesh if petals else _leaf_mesh
		(_from_trees.process_material as ParticleProcessMaterial).color_initial_ramp = \
			_petal_ramp if petals else _leaf_ramp
	var season := spring if petals else autumn
	var gust := 0.6 + 0.4 * clampf(wind.length() / 2.0, 0.0, 1.5)
	# Blüten fallen bei Regen kaum (sie kleben), Laub schon
	var ratio := season * clampf(_tree_count / full_trees, 0.0, 1.0) * gust * (1.0 - wet * 0.6 if petals else 1.0)
	_from_trees.emitting = ratio > 0.03 and _tree_count > 0
	_from_trees.amount_ratio = clampf(ratio * (0.7 if petals else 1.0), 0.0, 1.0)
	var process := _from_trees.process_material as ParticleProcessMaterial
	if petals:
		# Leicht: langsam nach unten, weit mit dem Wind
		process.direction = Vector3(wind.x, -0.5, wind.z).normalized()
		process.initial_velocity_min = 0.4
		process.initial_velocity_max = 1.0
		process.gravity = Vector3(wind.x * 0.15, -0.05, wind.z * 0.15)
	else:
		process.direction = Vector3(wind.x * 0.6, -1.0, wind.z * 0.6).normalized()
		process.initial_velocity_min = 0.6
		process.initial_velocity_max = 1.2
		process.gravity = Vector3(wind.x * 0.08, -0.12, wind.z * 0.08)


## Hintergrund: Laubbäume um center, die nächsten max_trees; je Krone ein paar Startpunkte darin (relativ zu center)
func _find_crowns(center: Vector3, buffers: Array) -> void:
	var crowns: Array[Vector4] = []
	var limit := tree_radius * tree_radius
	for entry: Array in buffers:
		var origin: Vector3 = entry[0]
		var buffer: PackedFloat32Array = entry[1]
		for i in range(0, buffer.size(), 16):
			var x := origin.x + buffer[i + 3]
			var z := origin.z + buffer[i + 11]
			if (x - center.x) * (x - center.x) + (z - center.z) * (z - center.z) < limit:
				# Höhe des Baums steht in der Y-Skalierung; die Krone sitzt bei 62 % der Höhe
				crowns.append(Vector4(x, buffer[i + 7], z, buffer[i + 5]))
	if crowns.size() > max_trees:
		crowns.sort_custom(func(a: Vector4, b: Vector4) -> bool:
			return Vector2(a.x - center.x, a.z - center.z).length_squared() \
				< Vector2(b.x - center.x, b.z - center.z).length_squared())
		crowns.resize(max_trees)
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldGen.world_mix(hash(Vector2i(floori(center.x), floori(center.z))), SaveFiles.current_world())
	var points := PackedVector3Array()
	for crown in crowns:
		var middle := Vector3(crown.x, crown.y + crown.w * 0.62, crown.z) - center
		var reach := crown.w * 0.25
		for k in POINTS_PER_TREE:
			points.append(middle + Vector3(rng.randf_range(-reach, reach), rng.randf_range(-reach * 0.6, reach * 0.4),
				rng.randf_range(-reach, reach)))
	_found_points = points
	_found_trees = crowns.size()
	_found_at = center


## Ergebnis übernehmen: neue Startpunkte (der Sender steht dort, wo gesucht wurde; Fallendes bleibt, wo es ist)
func _apply_points() -> void:
	_tree_count = _found_trees
	if _found_points.is_empty():
		return
	var image := Image.create_from_data(_found_points.size(), 1, false, Image.FORMAT_RGBF,
		_found_points.to_byte_array())
	var process := _from_trees.process_material as ParticleProcessMaterial
	process.emission_point_texture = ImageTexture.create_from_image(image)
	process.emission_point_count = _found_points.size()
	_from_trees.global_position = _found_at


func _quad(size: Vector2, fade_min: float, fade_max: float) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = size
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.8
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_texture = _round_texture()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	# Direkt vor der Kamera unsichtbar (sonst fliegen dort große Flächen durchs Bild)
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	material.distance_fade_min_distance = fade_min
	material.distance_fade_max_distance = fade_max
	quad.material = material
	return quad


## Runde bzw. ovale Form (je nach Seitenverhältnis des Quads), hart abgeschnitten
func _round_texture() -> GradientTexture2D:
	var shape := Gradient.new()
	shape.set_color(0, Color(1, 1, 1, 1))
	shape.set_color(1, Color(1, 1, 1, 0))
	shape.add_point(0.85, Color(1, 1, 1, 1))
	var texture := GradientTexture2D.new()
	texture.gradient = shape
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 32
	texture.height = 32
	return texture


func _ramp(colors: Array[Color]) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.set_color(0, colors[0])
	gradient.set_color(1, colors[2])
	gradient.add_point(0.5, colors[1])
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture
