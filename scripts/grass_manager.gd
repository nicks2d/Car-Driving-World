class_name GrassManager
extends Node3D
## Gras rund um das Auto. Die Umgebung ist in kleine Felder (patch_size) eingeteilt.
## Für jedes Feld in der Nähe werden im Hintergrund viele Grasbüschel verteilt
## (nicht auf Straßen, im Wasser, an steilen Hängen oder im Schnee) und als MultiMesh
## angezeigt. Ferne Felder werden wieder entfernt.
## Nah dicht, nach außen weich ausgedünnt: Jeder Büschel hat einen Rang (Reihenfolge der Verteilung, gleich bei
## jedem Bau). Der Shader zeigt je Entfernung nur die ersten keep(d) Prozent und lässt weitere beim Näherkommen weich
## wachsen. Ein Feld enthält nur so viele Büschel, wie an seiner nächsten Stelle gebraucht werden (Stufen
## FRACTIONS); kommt man näher, wird es dichter neu gebaut (die vorhandenen Büschel bleiben dieselben).
## Ab light_distance nehmen Felder einen leichten Büschel (5 statt 14 Halme).
## Wiesenblumen (flowers.gdshader): in Gruppen (gut jedes dritte Feld) und einzeln am Wegrand, in Felder bis
## flower_radius; welche gerade blühen, entscheidet der Shader nach Jahreszeit.

@export var grass_material: Material
## Höchstens so viele fertige Gras-Felder werden pro Bild eingebaut
@export var max_builds_per_frame: int = 2
## Bis zu dieser Entfernung wächst Gras (Einstellungen > Grafik > Gras: 70 / 110 / 150 m)
@export var radius: float = 110.0
## Kantenlänge eines Gras-Felds in Metern (muss die Kachelgröße glatt teilen)
@export var patch_size: float = 32.0
## Grasbüschel pro Quadratmeter in der Nähe (mehr = dichter, aber langsamer)
@export var density: float = 3.5
## Ausdünnen: bis hier volle Dichte (m), bis zu diesem Anteil des Umkreises auf min_keep, am Rand verschwindet es
@export var full_distance: float = 12.0
@export_range(0.1, 1.0) var thin_until: float = 0.5
@export_range(0.0, 1.0) var min_keep: float = 0.1
## Ab dieser Entfernung (m) der leichte Büschel
@export var light_distance: float = 28.0
## Blumen bis zu dieser Entfernung (höchstens; bei wenig Gras weniger)
@export var flower_distance: float = 65.0
@export var max_parallel_jobs: int = 3

var world_gen: WorldGen
var target: Node3D
var terrain: TerrainManager
var roads: RoadNetwork
var _patches: Dictionary = {}  # Vector2i -> Patch
var _running: int = 0
var _mesh: ArrayMesh
var _light_mesh: ArrayMesh
var _flower_mesh: ArrayMesh
var _flower_material: ShaderMaterial

## Stufen der Dichte eines Felds (Anteil der vollen Dichte)
const FRACTIONS: Array[float] = [1.0, 0.7, 0.5, 0.35, 0.25, 0.16, 0.12, 0.1]


class Patch:
	var instance: MultiMeshInstance3D
	var job: GrassJob
	var task_id: int = -1
	var removed: bool = false
	## Gebaute Dichte-Stufe (Anteil) und ob mit dem leichten Büschel; Blumen
	var fraction: float = 1.0
	var light: bool = false
	var flowers: MultiMeshInstance3D
	var has_flowers: bool = false


## Hintergrund-Auftrag: Grasbüschel eines Felds verteilen
class GrassJob:
	var world_gen: WorldGen
	var patch: Vector2i
	var patch_size: float
	var density: float
	## Anteil der vollen Dichte in diesem Feld; Blumen verteilen?
	var fraction: float = 1.0
	var with_flowers: bool = false
	var flower_buffer := PackedFloat32Array()
	var chunk_origin: Vector2
	var heights: PackedFloat32Array
	var grid_size: int
	var spacing: float
	var road_segments: Array
	var road_pads: PackedVector4Array
	var buffer := PackedFloat32Array()
	## Tiefe Straßeneinschnitte (dort ist Fels, siehe TerrainChunkJob): je 4-m-Zelle des Felds 1 = kein Gras
	var rock := PackedByteArray()
	const ROCK_CELL: float = 4.0

	func run() -> void:
		var origin := Vector2(patch.x * patch_size, patch.y * patch_size)
		var rect := Rect2(origin, Vector2(patch_size, patch_size))
		var roads := RoadQuery.new(road_segments, road_pads, rect)
		var lakes: Array = world_gen.lakes_near(rect)
		var rng := RandomNumberGenerator.new()
		rng.seed = world_gen.hash_cell(patch.x, patch.y, 505)
		var full := int(patch_size * patch_size * density)
		var count := int(ceil(full * fraction))
		var snow := world_gen.snow_height - 150.0
		_find_rock(origin, roads, lakes)
		for i in count:
			var x := origin.x + rng.randf() * patch_size
			var z := origin.y + rng.randf() * patch_size
			var angle := rng.randf() * TAU
			var size := rng.randf()
			var bright := rng.randf()
			var lx := x - chunk_origin.x
			var lz := z - chunk_origin.y
			var h := _height(lx, lz)
			var gx := (_height(lx + spacing, lz) - _height(lx - spacing, lz)) / (2.0 * spacing)
			var gz := (_height(lx, lz + spacing) - _height(lx, lz - spacing)) / (2.0 * spacing)
			# Nicht an steilen Hängen, nicht im Schnee, nicht auf der Straße, nicht im Wasser
			if gx * gx + gz * gz > 0.36 or h > snow or _on_rock(x, z, origin):
				continue
			if not roads.is_empty() and roads.is_on_road(x, z, 0.8):
				continue
			var level := world_gen.water_level_at(x, z, lakes)
			if level > WorldGen.NO_WATER and h < level + 0.5:
				continue
			var height := lerpf(0.28, 0.6, size)
			var width := lerpf(1.0, 1.6, size)
			var c := cos(angle)
			var s := sin(angle)
			var dryness := world_gen.variation(x, z) * 0.5 + 0.5
			# Rang 0–1 (Blau-Kanal): der Shader zeigt je Entfernung nur die vorderen Ränge
			buffer.append_array([c * width, 0.0, s * width, x - origin.x, 0.0, height, 0.0, h - 0.05,
				-s * width, 0.0, c * width, z - origin.y, bright, dryness, float(i) / full, 0.0])

		if with_flowers:
			_add_flowers(origin, roads, lakes, snow)

	## Fels an tiefen Einschnitten: wo das natürliche Gelände weit über der Böschung läge (wie im Gelände-Shader)
	func _find_rock(origin: Vector2, roads: RoadQuery, lakes: Array) -> void:
		var cells := int(patch_size / ROCK_CELL)
		rock.resize(cells * cells)
		rock.fill(0)
		if roads.is_empty():
			return
		for cz in cells:
			for cx in cells:
				var x := origin.x + (cx + 0.5) * ROCK_CELL
				var z := origin.y + (cz + 0.5) * ROCK_CELL
				var natural := world_gen.terrain_height(x, z, lakes)
				if natural - roads.carve(x, z, natural).x > 4.5:
					rock[cz * cells + cx] = 1

	func _on_rock(x: float, z: float, origin: Vector2) -> bool:
		var cells := int(patch_size / ROCK_CELL)
		var cx := clampi(floori((x - origin.x) / ROCK_CELL), 0, cells - 1)
		var cz := clampi(floori((z - origin.y) / ROCK_CELL), 0, cells - 1)
		return rock[cz * cells + cx] == 1

	## Blumen: 0–2 Gruppen je Feld (eine Art je Gruppe) und einzelne am Wegrand (1–3,5 m neben der Fahrbahn)
	func _add_flowers(origin: Vector2, roads: RoadQuery, lakes: Array, snow: float) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = world_gen.hash_cell(patch.x, patch.y, 606)
		var roll := rng.randf()
		# Gruppen je Feld (32 × 32 m): meist 1–2, selten keine oder drei
		var groups := 3 if roll < 0.12 else (2 if roll < 0.45 else (1 if roll < 0.85 else 0))
		for g in groups:
			var cx := origin.x + rng.randf() * patch_size
			var cz := origin.y + rng.randf() * patch_size
			var spread := rng.randf_range(2.0, 4.5)
			var kind := float(rng.randi() % 3) * 0.5
			# Dicht genug, dass die Gruppe auch von weitem als Farbfleck auffällt
			for j in rng.randi_range(70, 150):
				var angle := rng.randf() * TAU
				var r := sqrt(rng.randf()) * spread
				_flower(cx + cos(angle) * r, cz + sin(angle) * r, kind, rng, origin, roads, lakes, snow)
		if roads.is_empty():
			return
		for j in 160:
			var x := origin.x + rng.randf() * patch_size
			var z := origin.y + rng.randf() * patch_size
			var pick := rng.randf()
			var kind := 0.0 if pick < 0.5 else (0.5 if pick < 0.75 else 1.0)
			if roads.is_on_road(x, z, 3.5) and not roads.is_on_road(x, z, 1.0):
				_flower(x, z, kind, rng, origin, roads, lakes, snow)

	func _flower(x: float, z: float, kind: float, rng: RandomNumberGenerator, origin: Vector2, roads: RoadQuery,
			lakes: Array, snow: float) -> void:
		# Höher als das Gras (bis 0,6 m), damit die Blüten darüber stehen
		var size := rng.randf_range(0.5, 0.85)
		var angle := rng.randf() * TAU
		var random := rng.randf()
		var lx := x - chunk_origin.x
		var lz := z - chunk_origin.y
		if lx < 0.0 or lz < 0.0:
			return
		var h := _height(lx, lz)
		var gx := (_height(lx + spacing, lz) - _height(lx - spacing, lz)) / (2.0 * spacing)
		var gz := (_height(lx, lz + spacing) - _height(lx, lz - spacing)) / (2.0 * spacing)
		if gx * gx + gz * gz > 0.25 or h > snow or _on_rock(x, z, origin):
			return
		if not roads.is_empty() and roads.is_on_road(x, z, 0.9):
			return
		var level := world_gen.water_level_at(x, z, lakes)
		if level > WorldGen.NO_WATER and h < level + 0.5:
			return
		var c := cos(angle) * size
		var s := sin(angle) * size
		flower_buffer.append_array([c, 0.0, s, x - origin.x, 0.0, size, 0.0, h - 0.03, -s, 0.0, c, z - origin.y,
			kind, random, 0.0, 0.0])

	## Höhe aus dem feinen Raster der Kachel, genau wie im Mesh (zwei Dreiecke pro Quadrat)
	func _height(lx: float, lz: float) -> float:
		var fx := clampf(lx / spacing, 0.0, grid_size - 1.001)
		var fz := clampf(lz / spacing, 0.0, grid_size - 1.001)
		var ix := floori(fx)
		var iz := floori(fz)
		var tx := fx - ix
		var tz := fz - iz
		var h00 := heights[iz * grid_size + ix]
		var h10 := heights[iz * grid_size + ix + 1]
		var h01 := heights[(iz + 1) * grid_size + ix]
		var h11 := heights[(iz + 1) * grid_size + ix + 1]
		if tx + tz <= 1.0:
			return h00 + (h10 - h00) * tx + (h01 - h00) * tz
		return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


func start(gen: WorldGen, follow: Node3D, terrain_manager: TerrainManager, road_network: RoadNetwork) -> void:
	world_gen = gen
	target = follow
	terrain = terrain_manager
	roads = road_network
	_mesh = VegetationMeshes.grass_clump()
	_light_mesh = VegetationMeshes.grass_clump_light()
	_flower_mesh = VegetationMeshes.flower()
	_apply_shader_params()


func _process(_delta: float) -> void:
	var started := Time.get_ticks_usec()
	_timed_process(_delta)
	FrameCosts.add("Gras", started)


func _timed_process(_delta: float) -> void:
	if world_gen == null:
		return
	var started := Time.get_ticks_usec()
	_collect_finished()
	FrameCosts.add("Gras: Einbauen", started)
	var p := Vector2(target.global_position.x, target.global_position.z)
	var reach := ceili(radius / patch_size)
	var center := Vector2i(floori(p.x / patch_size), floori(p.y / patch_size))
	var todo: Array = []
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var coord := center + Vector2i(dx, dz)
			var distance := _distance_to_patch(p, coord)
			if distance > radius or _patches.has(coord):
				continue
			todo.append([distance, coord])
	todo.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry: Array in todo:
		if _running >= max_parallel_jobs:
			break
		_start_job(entry[1], entry[0])
	for coord: Vector2i in _patches.keys():
		var distance := _distance_to_patch(p, coord)
		if distance > radius + 24.0:
			_remove(coord)
			continue
		# Näher gekommen: dichter (bzw. mit dem vollen Büschel) neu bauen; das alte Gras bleibt, bis das neue da ist
		var patch: Patch = _patches[coord]
		if patch.removed or patch.task_id != -1 or _running >= max_parallel_jobs:
			continue
		if _fraction_for(distance) > patch.fraction + 0.001 or (patch.light and distance < light_distance - 4.0) \
				or (not patch.has_flowers and distance < _flower_radius() - 4.0):
			_start_job(coord, distance, patch)


## Blumen bis hierher (m): höchstens flower_distance, bei kleinem Grasbereich weniger
func _flower_radius() -> float:
	return minf(flower_distance, radius * 0.6)


## Material der Blumen (auch für die Shader-Vorbereitung beim Laden)
func flower_material() -> ShaderMaterial:
	if _flower_material == null:
		_flower_material = ShaderMaterial.new()
		_flower_material.shader = preload("res://shaders/flowers.gdshader")
	return _flower_material


## Wie viel der vollen Dichte zeigt der Shader in dieser Entfernung? (wie keep() im grass.gdshader)
func keep(distance: float) -> float:
	var thinned := smoothstep(full_distance, radius * thin_until, distance)
	return lerpf(1.0, min_keep, thinned)


## Kleinste Dichte-Stufe, die an dieser Entfernung reicht (etwas Vorrat, damit nichts fehlt)
func _fraction_for(distance: float) -> float:
	var wanted := keep(distance) + 0.04
	var best := 1.0
	for f in FRACTIONS:
		if f >= wanted:
			best = f
	return best


func _apply_shader_params() -> void:
	var material := grass_material as ShaderMaterial
	if material == null:
		return
	material.set_shader_parameter("full_distance", full_distance)
	material.set_shader_parameter("thin_end", radius * thin_until)
	material.set_shader_parameter("min_keep", min_keep)
	material.set_shader_parameter("fade_start", radius * 0.82)
	material.set_shader_parameter("fade_end", radius)
	flower_material().set_shader_parameter("fade_start", _flower_radius() * 0.78)
	flower_material().set_shader_parameter("fade_end", _flower_radius())


## Einstellungen: Umkreis (0 = kein Gras) und Dichte; alle Felder werden neu angelegt
func set_level(new_radius: float, new_density: float) -> void:
	if is_equal_approx(new_radius, radius) and is_equal_approx(new_density, density):
		return
	radius = new_radius
	density = new_density
	_apply_shader_params()
	for coord: Vector2i in _patches.keys():
		_remove(coord)


func _exit_tree() -> void:
	for patch: Patch in _patches.values():
		if patch.task_id != -1:
			WorkerThreadPool.wait_for_task_completion(patch.task_id)
			patch.task_id = -1


func _start_job(coord: Vector2i, distance: float, patch: Patch = null) -> void:
	var origin := Vector2(coord.x * patch_size, coord.y * patch_size)
	var chunk_coord := Vector2i(floori(origin.x / terrain.chunk_size), floori(origin.y / terrain.chunk_size))
	var fine := terrain.fine_heights(chunk_coord)
	if fine.is_empty():
		return
	var started := Time.get_ticks_usec()
	var road_data := roads.segments_for_rect(Rect2(origin, Vector2(patch_size, patch_size)))
	FrameCosts.add("Gras: Straßen abfragen", started)
	if road_data.is_empty():
		return
	var job := GrassJob.new()
	job.world_gen = world_gen
	job.patch = coord
	job.patch_size = patch_size
	job.density = density
	job.fraction = _fraction_for(distance)
	job.with_flowers = distance < _flower_radius()
	job.chunk_origin = Vector2(chunk_coord.x * terrain.chunk_size, chunk_coord.y * terrain.chunk_size)
	job.heights = fine["heights"]
	job.grid_size = fine["grid_size"]
	job.spacing = fine["spacing"]
	job.road_segments = road_data["segments"]
	job.road_pads = road_data["pads"]
	if patch == null:
		patch = Patch.new()
	patch.job = job
	patch.fraction = job.fraction
	patch.light = distance >= light_distance
	patch.has_flowers = job.with_flowers
	patch.task_id = WorkerThreadPool.add_task(job.run, false, "Gras")
	_patches[coord] = patch
	_running += 1


func _collect_finished() -> void:
	var built := 0
	for coord: Vector2i in _patches.keys():
		var patch: Patch = _patches[coord]
		if patch.task_id == -1 or not WorkerThreadPool.is_task_completed(patch.task_id):
			continue
		# Höchstens so viele Felder pro Bild einbauen (sonst ruckelt es, wenn viele zugleich fertig werden)
		if built >= max_builds_per_frame:
			break
		built += 1
		WorkerThreadPool.wait_for_task_completion(patch.task_id)
		patch.task_id = -1
		_running -= 1
		if patch.removed:
			_patches.erase(coord)
			continue
		var buffer := patch.job.buffer
		var flower_buffer := patch.job.flower_buffer
		patch.job = null
		# Neu gebaut (dichter): altes Gras und alte Blumen weg
		if patch.instance:
			patch.instance.queue_free()
			patch.instance = null
		if patch.flowers:
			patch.flowers.queue_free()
			patch.flowers = null
		if not flower_buffer.is_empty():
			var flower_multimesh := MultiMesh.new()
			flower_multimesh.transform_format = MultiMesh.TRANSFORM_3D
			flower_multimesh.use_custom_data = true
			flower_multimesh.mesh = _flower_mesh
			flower_multimesh.instance_count = int(flower_buffer.size() / 16.0)
			flower_multimesh.buffer = flower_buffer
			patch.flowers = MultiMeshInstance3D.new()
			patch.flowers.multimesh = flower_multimesh
			patch.flowers.material_override = flower_material()
			patch.flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch.flowers.position = Vector3(coord.x * patch_size, 0.0, coord.y * patch_size)
			add_child(patch.flowers)
		if buffer.is_empty():
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = _light_mesh if patch.light else _mesh
		multimesh.instance_count = int(buffer.size() / 16.0)
		multimesh.buffer = buffer
		patch.instance = MultiMeshInstance3D.new()
		patch.instance.multimesh = multimesh
		patch.instance.material_override = grass_material
		patch.instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.instance.position = Vector3(coord.x * patch_size, 0.0, coord.y * patch_size)
		add_child(patch.instance)


func _remove(coord: Vector2i) -> void:
	var patch: Patch = _patches[coord]
	if patch.instance:
		patch.instance.queue_free()
		patch.instance = null
	if patch.flowers:
		patch.flowers.queue_free()
		patch.flowers = null
	if patch.task_id != -1:
		patch.removed = true
	else:
		_patches.erase(coord)


func _distance_to_patch(point: Vector2, coord: Vector2i) -> float:
	var low := Vector2(coord.x * patch_size, coord.y * patch_size)
	return point.distance_to(point.clamp(low, low + Vector2(patch_size, patch_size)))
