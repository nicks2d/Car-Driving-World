class_name ShaderWarmup
extends Node3D
## Shader vorher übersetzen: Während des Ladebildschirms zeigt dieser Knoten ein paar Bilder lang kleine Flächen
## mit allen Materialien, die erst später gebraucht werden (Regen auf den Scheiben, Tropfen und Schnee auf dem
## Lack, Ausblenden beim Wechsel der Detailstufe, Impostoren, Tunnel, Spiegel, Rücklauf …), dazu Regen- und
## Schneepartikel. Godot übersetzt einen Shader erst, wenn er zum ersten Mal gezeichnet wird; ohne das ruckelt
## es beim ersten Regen oder im ersten Tunnel. Danach verschwindet der Knoten wieder.

## In Gruppen: so viele Flächen auf einmal, je so viele Bilder lang (dazwischen kann der Ladebalken weiterlaufen;
## beim allerersten Start dauert jede Gruppe merklich, weil Godot dann wirklich übersetzt)
@export var batch_size: int = 3
@export var frames_per_batch: int = 2
## Dauert eine Gruppe länger (ms), übersetzt macOS gerade wirklich (erster Start nach Installation oder Update)
@export var slow_batch_msec: int = 700

## Wie weit das Vorbereiten ist (0–1), für den Ladebalken
var progress: float = 0.0
## Erster Start nach Installation oder Update erkannt (eine Gruppe brauchte lange): Ladebildschirm sagt es
var first_start: bool = false
var _batch_started: int = 0

var _camera: Camera3D
var _pending: Array[Node3D] = []
var _total: int = 0
var _batch_left: int = 0


## Vor der Kamera aufbauen (game.gd ruft das beim Start auf, solange der Ladebildschirm zu sehen ist)
func start(camera: Camera3D, extra_materials: Array[Material]) -> void:
	_camera = camera
	var materials: Array[Material] = []
	for path: String in ["res://shaders/car_glass_rain.gdshader", "res://shaders/car_glass.gdshader",
			"res://shaders/car_paint_fx.gdshader", "res://shaders/foliage_fade.gdshader",
			"res://shaders/terrain_fade.gdshader", "res://shaders/impostor.gdshader",
			"res://shaders/impostor_fade.gdshader", "res://shaders/tunnel_fan.gdshader",
			"res://shaders/car_lamp.gdshader", "res://shaders/car_mirror.gdshader"]:
		var material := ShaderMaterial.new()
		material.shader = load(path)
		materials.append(material)
	materials.append_array(extra_materials)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	for k in materials.size():
		var mesh := MeshInstance3D.new()
		mesh.mesh = quad
		mesh.material_override = materials[k]
		# Auch mit Schatten (eigene Varianten der Shader)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mesh.position = Vector3((k % batch_size - 1.5) * 0.06, 0.0, -1.0)
		_pending.append(mesh)
	# Partikel: Regen- und Schnee-Shader des Niederschlags, Funken
	for path: String in ["res://shaders/precipitation.gdshader", "res://shaders/precipitation_motion.gdshader"]:
		var particles := GPUParticles3D.new()
		particles.amount = 4
		particles.lifetime = 0.2
		var process := ParticleProcessMaterial.new()
		particles.process_material = process
		var draw := QuadMesh.new()
		draw.size = Vector2(0.02, 0.02)
		var material := ShaderMaterial.new()
		material.shader = load(path)
		draw.material = material
		particles.draw_pass_1 = draw
		particles.position = Vector3(0.0, -0.15, -1.0)
		_pending.append(particles)
	_total = _pending.size()


func _process(_delta: float) -> void:
	if _camera == null:
		return
	# Immer direkt vor der Kamera (hinter dem Ladebildschirm, deshalb unsichtbar für den Spieler)
	global_transform = _camera.global_transform
	if _batch_left > 0:
		_batch_left -= 1
		return
	# Die vorige Gruppe ist gezeichnet (also übersetzt): weg damit, die nächste zeigen
	if _batch_started > 0 and Time.get_ticks_msec() - _batch_started > slow_batch_msec:
		first_start = true
	_batch_started = Time.get_ticks_msec()
	for child in get_children():
		child.queue_free()
	progress = 1.0 - float(_pending.size()) / maxf(_total, 1.0)
	if _pending.is_empty():
		progress = 1.0
		queue_free()
		return
	for k in batch_size:
		if not _pending.is_empty():
			add_child(_pending.pop_front())
	_batch_left = frames_per_batch


func _exit_tree() -> void:
	# Nicht mehr gezeigte Flächen freigeben (z. B. beim Beenden mitten im Vorbereiten)
	for node in _pending:
		node.free()
	_pending.clear()
