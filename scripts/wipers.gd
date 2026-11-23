class_name Wipers
extends Node3D
## Scheibenwischer mit Regensensor. Liegt im Auto (car.tscn).
##  - Stufe nach Regen- bzw. Schneestärke: aus, Intervall (Pause kürzer, je stärker und schneller), Stufe 1, Stufe 2.
##    Im Tunnel ist es trocken: der laufende Wischgang endet, dann ruhen die Wischer.
##  - Von innen (Cockpit- und Ego-Sicht) laufen zwei schlanke Wischerarme über die Frontscheibe, solange sie wischen;
##    das Glas (car_glass.gdshaderinc) lässt die Tropfen und den Schnee dort weg, wo ein Blatt vorbeikam, und sie
##    kommen je nach Regen wieder.
##  - Hat das Modell eigene Wischer-Teile (Name mit „wiper“ oder „wischer“, CarModel.wiper_meshes), drehen sich die,
##    auch von außen sichtbar; die eigenen Arme bleiben dann weg.
## Lage der Frontscheibe misst CarModel (windshield). Zwei Wischer im Tandem: Drehpunkte unten, in Ruhe liegen die
## Blätter waagerecht zur Beifahrerseite, beim Wischen drehen sie über die Senkrechte zur Fahrerseite.

## Ab dieser Regen- bzw. Schneestärke (0–1): Intervall, Stufe 1, Stufe 2
@export var interval_from: float = 0.03
@export var stage1_from: float = 0.3
@export var stage2_from: float = 0.65
## Dauer eines Wischgangs (hin und zurück, Sekunden) in Stufe 1 und 2 (Intervall wie Stufe 1)
@export var stage1_period: float = 1.3
@export var stage2_period: float = 0.8
## Pause im Intervall bei schwachem und bei etwas stärkerem Regen (Sekunden), beim Fahren kürzer
@export var interval_pause := Vector2(8.0, 3.0)
## Ruhewinkel und Ausschlag der Blätter (Grad, ab „liegt waagerecht zur Beifahrerseite“)
@export var rest_deg: float = 3.5
@export var sweep_deg: float = 106.0
## Drehpunkte quer (Anteil der halben Scheibenbreite, + = Fahrerseite) und Länge (Anteil der Scheibenhöhe)
@export var driver_pivot: float = 0.35
@export var passenger_pivot: float = -0.15
@export var driver_length: float = 0.9
@export var passenger_length: float = 0.72
## So schnell kommen die Tropfen nach dem Wischen wieder (Anteil pro Sekunde, bei Regen 1 und im Stand)
@export var regrow_rate: float = 1.1
@export var arm_color: Color = Color(0.03, 0.03, 0.035)

## Aktuelle Stufe: 0 aus, 1 Intervall, 2 Stufe 1, 3 Stufe 2 (für Tests und Anzeige)
var stage: int = 0
## Für Test-Fotos (DebugTools --wiper=S): fester Zeitpunkt im Wischgang (Anteil 0–1), negativ = normal
var forced_phase: float = -1.0

var _car: Car
var _model: CarModel
var _clock: float = 0.0
var _start: float = -1.0
var _prev_start: float = -1.0
var _period: float = 1.3
var _next_start: float = 0.0
## Frontscheibe für den Wischer: Unterkante, Richtung nach oben entlang der Scheibe, Normale nach außen, Breite
var _bottom := Vector3.ZERO
var _along := Vector3.UP
var _normal := Vector3.BACK
var _slope: float = 0.0
var _half_width: float = 0.0
## Drehpunkt (quer, entlang) und Länge je Wischer
var _pivots: Array[Vector3] = []
var _arms: Array[MeshInstance3D] = []
## Eigene Wischer-Teile des Modells: Teil, Drehpunkt im Auto, ursprüngliche Lage im Auto
var _parts: Array = []
var _setup_for: CarModel = null
var _geometry_version: int = -1


func _ready() -> void:
	_car = get_parent() as Car
	_model = _car.get_node_or_null("Model") as CarModel
	if _model:
		_model.model_ready.connect(_on_model_ready)


func _on_model_ready() -> void:
	_setup_for = null


## Scheibe und Wischer für das aktuelle Modell einrichten
func _setup() -> void:
	_setup_for = _model
	for arm in _arms:
		arm.queue_free()
	_arms.clear()
	_pivots.clear()
	_parts.clear()
	var glass := _model.glass_material()
	var ws: Dictionary = _model.windshield
	if ws.is_empty() or glass == null:
		if glass:
			glass.set_shader_parameter("ws_half_width", 0.0)
		return
	var bottom: Vector3 = ws["bottom"]
	var top: Vector3 = ws["top"]
	_bottom = bottom
	_slope = bottom.distance_to(top)
	_along = (top - bottom) / _slope
	_normal = Vector3(0.0, -_along.z, _along.y).normalized()
	_half_width = ws["half_width"]
	var w := _half_width
	var h := _slope
	_pivots.append(Vector3(driver_pivot * w, 0.03 * h, minf(driver_length * h, (1.0 + driver_pivot) * w * 0.95)))
	_pivots.append(Vector3(passenger_pivot * w, 0.03 * h, minf(passenger_length * h, (1.0 + passenger_pivot) * w * 0.95)))
	glass.set_shader_parameter("ws_bottom", bottom)
	glass.set_shader_parameter("ws_top", top)
	glass.set_shader_parameter("ws_half_width", w)
	glass.set_shader_parameter("wiper_a", _pivots[0])
	glass.set_shader_parameter("wiper_b", _pivots[1])
	glass.set_shader_parameter("wipe_rest", deg_to_rad(rest_deg))
	glass.set_shader_parameter("wipe_sweep", deg_to_rad(sweep_deg))
	# Eigene Teile des Modells: Drehpunkt = Ende zur Fahrerseite unten (in Ruhe zeigt das Blatt zur Beifahrerseite).
	# Im Raum des Modells (es nickt und wankt mit der Karosserie)
	var to_model := _model.global_transform.affine_inverse()
	for part in _model.wiper_meshes:
		if not is_instance_valid(part):
			continue
		var start := to_model * part.global_transform
		var box := start * part.get_aabb()
		_parts.append([part, Vector3(box.end.x, box.position.y, box.get_center().z), start])
	if not _parts.is_empty():
		return
	# Eigene Arme: dünner Arm mit Gummiblatt, liegt knapp über der Scheibe
	var material := StandardMaterial3D.new()
	material.albedo_color = arm_color
	material.roughness = 0.55
	material.metallic = 0.3
	for pivot in _pivots:
		var box_mesh := BoxMesh.new()
		box_mesh.size = Vector3(pivot.z, 0.024, 0.012)
		var arm := MeshInstance3D.new()
		arm.name = "Wischer"
		arm.mesh = box_mesh
		arm.material_override = material
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.layers = CarModel.OWN_CAR_LAYER
		arm.visible = false
		_car.add_child(arm)
		_arms.append(arm)


func _process(delta: float) -> void:
	if _model == null or _car.profile == null:
		return
	if _setup_for != _model or (not _model.windshield.is_empty() and _pivots.is_empty()):
		if _model.is_loading():
			return
		_setup()
	_clock += delta
	# Regensensor
	var rain := 0.0 if _car.in_tunnel else Weather.rain_now
	var snow := 0.0 if _car.in_tunnel else Weather.snow_now
	var amount := maxf(rain, snow * 0.8)
	stage = 0
	if amount >= stage2_from:
		stage = 3
	elif amount >= stage1_from:
		stage = 2
	elif amount >= interval_from:
		stage = 1
	var running := _start >= 0.0 and _clock < _start + _period
	if not running and stage > 0 and _clock >= _next_start:
		_prev_start = _start
		_start = _clock
		_period = stage2_period if stage == 3 else stage1_period
		var pause := 0.0
		if stage == 1:
			var kmh := _car.linear_velocity.length() * 3.6
			pause = lerpf(interval_pause.x, interval_pause.y, amount / stage1_from) / (1.0 + kmh / 60.0)
		_next_start = _start + _period + pause
		running = true
	var phase := clampf((_clock - _start) / _period, 0.0, 1.0) if running else 0.0
	if forced_phase >= 0.0:
		phase = forced_phase
		running = true
	var glass := _model.glass_material()
	if glass and not _pivots.is_empty():
		var kmh := _car.linear_velocity.length() * 3.6
		glass.set_shader_parameter("wipe_clock", _clock)
		glass.set_shader_parameter("wipe_start", _start if forced_phase < 0.0 else _clock - phase * _period)
		glass.set_shader_parameter("wipe_prev_start", _prev_start)
		glass.set_shader_parameter("wipe_period", _period)
		glass.set_shader_parameter("wipe_regrow", regrow_rate * maxf(amount, 0.08) * (1.0 + kmh / 80.0))
	_place_wipers(phase, running)


## Arme bzw. Teile auf den Winkel zum Anteil phase des Wischgangs stellen (hin bis 0,5, dann zurück)
func _place_wipers(phase: float, running: bool) -> void:
	var k := phase * 2.0 if phase <= 0.5 else (1.0 - phase) * 2.0
	var angle := deg_to_rad(rest_deg + sweep_deg * k)
	var side := Vector3.RIGHT
	for i in _parts.size():
		var part: MeshInstance3D = _parts[i][0]
		if not is_instance_valid(part):
			continue
		var pivot: Vector3 = _parts[i][1]
		var start: Transform3D = _parts[i][2]
		var turn := Transform3D(Basis(_normal, -(angle - deg_to_rad(rest_deg))), Vector3.ZERO)
		var around := Transform3D(Basis.IDENTITY, pivot) * turn * Transform3D(Basis.IDENTITY, -pivot)
		part.global_transform = _model.global_transform * around * start
	var inside := _model.cockpit_view_active()
	for i in _arms.size():
		var arm := _arms[i]
		var pivot := _pivots[i]
		arm.visible = inside and running
		if not arm.visible:
			continue
		# Richtung des Blatts in der Scheibe: -x (Beifahrerseite) dreht über „nach oben“ zur Fahrerseite
		var direction := (-side * cos(angle) + _along * sin(angle)).normalized()
		var origin := _bottom + side * pivot.x + _along * pivot.y + _normal * 0.012
		var basis := Basis(direction, _normal.cross(direction).normalized(), _normal)
		arm.transform = Transform3D(basis, origin + direction * pivot.z * 0.5)
