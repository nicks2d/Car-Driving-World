class_name LampPools
extends Node
## Lichtflecken der Straßenlaternen: Unter jeder Laterne (Dörfer, Raststätten, Staumauern, Brücken) liegt nachts ein
## warmer Lichtfleck auf Fahrbahn und Gehweg. Kein echtes Licht, sondern ein Decal (wird auf die Flächen darunter
## projiziert und leuchtet selbst): kostet kaum etwas, und weiter weg blendet es aus. Bei Nässe ist der Fleck heller
## und etwas größer (nasser Asphalt glänzt).
## Wer Laternen baut, ruft LampPools.add(…); dieser Knoten stellt alle Flecken einmal pro halbe Sekunde auf Nacht und
## Nässe ein.

## Halbmesser des Flecks am Boden (m), Höhe des Kastens unter der Lampe (m)
const RADIUS: float = 6.5
const DEPTH: float = 16.0
const GROUP: String = "lamp_pools"

## Leuchtkraft nachts (trocken) und so viel mehr bei Nässe (Anteil), Farbe
@export var night_energy: float = 1.15
@export var wet_boost: float = 0.9
@export var color: Color = Color(1.0, 0.8, 0.55)
## Ab hier blendet ein Fleck aus (m)
@export var fade_begin: float = 170.0
@export var fade_length: float = 60.0

static var _texture: GradientTexture2D

var _day_night: DayNight
var _weather: Weather
var _timer: float = 0.0
var _shown_energy: float = -1.0
var _shown_wet: float = -1.0


## Lichtfleck unter einer Laterne: head = Lampenkopf (in parent; world = true: Weltkoordinaten)
static func add(parent: Node3D, head: Vector3, world: bool = false) -> Decal:
	var decal := Decal.new()
	decal.size = Vector3(RADIUS * 2.0, DEPTH, RADIUS * 2.0)
	decal.texture_emission = _pool_texture()
	decal.upper_fade = 0.0
	decal.lower_fade = 0.0
	decal.normal_fade = 0.3
	decal.distance_fade_enabled = true
	decal.cull_mask = 1
	decal.visible = false
	decal.top_level = world
	decal.position = head
	decal.add_to_group(GROUP)
	parent.add_child(decal)
	return decal


## Weicher runder Fleck: Mitte warm und hell, nach außen dunkel (Schwarz leuchtet nicht)
static func _pool_texture() -> GradientTexture2D:
	if _texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1), Color(0.72, 0.72, 0.72), Color(0.22, 0.22, 0.22),
			Color(0, 0, 0)])
		_texture = GradientTexture2D.new()
		_texture.gradient = gradient
		_texture.fill = GradientTexture2D.FILL_RADIAL
		_texture.fill_from = Vector2(0.5, 0.5)
		_texture.fill_to = Vector2(0.5, 0.0)
		_texture.width = 128
		_texture.height = 128
	return _texture


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.5
	if _day_night == null:
		_day_night = get_tree().get_first_node_in_group("day_night") as DayNight
		_weather = get_tree().get_first_node_in_group("weather") as Weather
	var night := 1.0 - (_day_night.daylight if _day_night else 1.0)
	var wet := clampf(_weather.wetness, 0.0, 1.0) if _weather else 0.0
	var energy := night_energy * smoothstep(0.35, 0.8, night) * (1.0 + wet_boost * wet)
	# Neue Flecken (gerade gebaute Laternen) bekommen die Werte auch: sie sind unsichtbar, bis sie hier dran waren
	var changed := absf(energy - _shown_energy) > 0.02 or absf(wet - _shown_wet) > 0.05
	_shown_energy = energy
	_shown_wet = wet
	var scale := 1.0 + 0.15 * wet
	for node in get_tree().get_nodes_in_group(GROUP):
		var decal := node as Decal
		if not changed and decal.visible == (energy > 0.01):
			continue
		decal.visible = energy > 0.01
		decal.emission_energy = energy
		decal.modulate = color
		decal.size = Vector3(RADIUS * 2.0 * scale, DEPTH, RADIUS * 2.0 * scale)
		decal.distance_fade_begin = fade_begin
		decal.distance_fade_length = fade_length
