class_name ChimneySmoke
extends Node3D
## Rauch aus den Kaminen der Dorfhäuser, im Winter (und ein wenig im Spätherbst). Ein kleiner Vorrat an
## Teilchen-Sendern wird jede Sekunde auf die nächsten Kamine um die Kamera verteilt (RoadNetwork.chimneys_near).
## Der Rauch steigt auf, wird breiter und heller und zieht mit dem Wind (bei Sturm fast waagerecht).
## Bereits aufgestiegener Rauch bleibt in der Welt, wenn ein Sender zum nächsten Kamin wechselt.

@export var roads: RoadNetwork
@export var weather: Weather
## So viele Kamine rauchen höchstens gleichzeitig, bis zu dieser Entfernung (m)
@export var max_plumes: int = 10
@export var radius: float = 380.0
## Rauchwölkchen je Kamin, Lebensdauer (s)
@export var puffs: int = 50
@export var puff_lifetime: float = 9.0

var _plumes: Array[GPUParticles3D] = []
var _timer: float = 0.0


func _ready() -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.15
	process.direction = Vector3.UP
	process.spread = 8.0
	process.initial_velocity_min = 0.7
	process.initial_velocity_max = 1.1
	process.damping_min = 0.05
	process.damping_max = 0.15
	process.angle_min = 0.0
	process.angle_max = 360.0
	process.angular_velocity_min = -15.0
	process.angular_velocity_max = 15.0
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.6
	process.turbulence_noise_scale = 6.0
	process.turbulence_influence_min = 0.02
	process.turbulence_influence_max = 0.06
	# Wird breiter, je höher er steigt
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	process.scale_min = 3.0
	process.scale_max = 4.5
	# Grau aus dem Kamin, oben heller und durchsichtig
	var colors := Gradient.new()
	colors.set_color(0, Color(0.6, 0.6, 0.62, 0.0))
	colors.set_color(1, Color(0.95, 0.95, 0.97, 0.0))
	colors.add_point(0.06, Color(0.66, 0.66, 0.68, 0.8))
	colors.add_point(0.5, Color(0.85, 0.85, 0.87, 0.45))
	var ramp := GradientTexture1D.new()
	ramp.gradient = colors
	process.color_ramp = ramp

	var puff := QuadMesh.new()
	puff.size = Vector2(1.0, 1.0)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.albedo_texture = _soft_texture()
	# Gegenlicht scheint durch (sonst wirkt der Rauch vor der Sonne fast schwarz)
	material.backlight_enabled = true
	material.backlight = Color(0.55, 0.55, 0.55)
	# Weich, wo er Dach oder Kamin schneidet
	material.proximity_fade_enabled = true
	material.proximity_fade_distance = 0.8
	puff.material = material

	for i in max_plumes:
		var plume := GPUParticles3D.new()
		plume.amount = puffs
		plume.lifetime = puff_lifetime
		plume.local_coords = false
		plume.emitting = false
		plume.process_material = process
		plume.draw_pass_1 = puff
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.visibility_aabb = AABB(Vector3(-30.0, -2.0, -30.0), Vector3(60.0, 30.0, 60.0))
		add_child(plume)
		_plumes.append(plume)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 1.0
	if roads == null or weather == null or _plumes.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	var amount := clampf(weather.winter_weight() + weather.autumn_weight() * 0.3, 0.0, 1.0)
	if camera == null or amount < 0.05:
		for plume in _plumes:
			plume.emitting = false
		return
	var spot := camera.global_position
	var tops := Array(roads.chimneys_near(spot, radius))
	tops.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(spot) < b.distance_squared_to(spot))
	# Wind: Rauch zieht mit (Stärke wie für Bäume und Gras), steigt aber auch (warm)
	var wind := weather.wind_vector()
	var process := _plumes[0].process_material as ParticleProcessMaterial
	process.gravity = Vector3(wind.x * 0.45, 0.12, wind.z * 0.45)
	for i in _plumes.size():
		var plume := _plumes[i]
		if i >= tops.size():
			plume.emitting = false
			continue
		var top: Vector3 = tops[i]
		if plume.global_position.distance_squared_to(top) > 0.01:
			plume.global_position = top
		plume.amount_ratio = amount
		plume.emitting = true


## Weicher runder Fleck (Mitte deckend, Rand durchsichtig)
func _soft_texture() -> GradientTexture2D:
	var shape := Gradient.new()
	shape.set_color(0, Color(1, 1, 1, 1))
	shape.set_color(1, Color(1, 1, 1, 0))
	shape.add_point(0.4, Color(1, 1, 1, 0.75))
	var texture := GradientTexture2D.new()
	texture.gradient = shape
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	return texture
