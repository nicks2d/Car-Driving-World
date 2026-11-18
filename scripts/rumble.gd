class_name Rumble
extends Node
## Vibration am Controller (nur wenn zuletzt mit dem Controller gefahren wurde und sie eingeschaltet ist):
##  - Kollisionen: kräftiger Stoß nach Stärke (CollisionEffects.hit)
##  - Bordstein und Fahrbahnrand: kurzer Ruck, wenn ein Vorderrad von der Straße ins Gelände kommt; daneben leichtes
##    Rumpeln, solange das Auto im Gelände fährt
##  - ABS: Rattern, wenn beim starken Bremsen die Räder blockieren
##  - Begrenzer: feines Surren, solange der Motor am Drehzahlbegrenzer hängt
## Liegt im Auto (car.tscn).

## Stärke der Kollision für den vollen Stoß
@export var hit_weak: float = 1.0
@export var hit_strong: float = 1.0
## Bordstein: Ruck beim Verlassen der Straße, Rumpeln im Gelände (je 0–1, ab dieser Geschwindigkeit km/h)
@export var curb_strength: float = 0.55
@export var offroad_strength: float = 0.18
@export var min_speed_kmh: float = 15.0
## ABS: ab so viel Bremse (0–1) und so wenig Haftung (Reifen-Schlupf, 1 = haftet)
@export var abs_brake: float = 0.7
@export var abs_grip: float = 0.6

var _car: Car
var _wheel_on_road: Array[bool] = [true, true]
var _pulse_timer: float = 0.0
var _check_timer: float = 0.0


func _ready() -> void:
	_car = get_parent() as Car
	var collisions := _car.get_node_or_null("CollisionEffects") as CollisionEffects if _car else null
	if collisions:
		collisions.hit.connect(_on_hit)


func _on_hit(strength: float, _direction: Vector3) -> void:
	if Controller.using_pad:
		Controller.rumble(hit_weak * lerpf(0.4, 1.0, strength), hit_strong * lerpf(0.25, 1.0, strength),
			lerpf(0.12, 0.45, strength))


func _physics_process(delta: float) -> void:
	if _car == null or not Controller.using_pad or not Controller.vibration_enabled or get_tree().paused \
			or not _car.throttle_enabled or _car.profile == null:
		return
	var speed_kmh := _car.linear_velocity.length() * 3.6
	_pulse_timer -= delta
	_check_timer -= delta
	# Fahrbahnrand: welches Vorderrad steht auf der Straße? (alle 0,05 s)
	if _check_timer <= 0.0:
		_check_timer = 0.05
		var wheels := _car.corner_wheels()
		var offroad := 0
		for i in 2:
			var body := wheels[i].get_contact_body()
			var on_road := body == null or body.has_meta("road_segment") or body.has_meta("junction")
			if not on_road:
				offroad += 1
			if _wheel_on_road[i] and not on_road and speed_kmh > min_speed_kmh:
				Controller.rumble(curb_strength, curb_strength * 0.4, 0.12)
			_wheel_on_road[i] = on_road
		if offroad > 0 and speed_kmh > min_speed_kmh and _pulse_timer <= 0.0:
			var amount := offroad_strength * clampf(speed_kmh / 80.0, 0.3, 1.0)
			Controller.rumble(amount, amount * 0.5, 0.08)
	# ABS-Rattern: stark bremsen und die Räder rutschen (in kurzen Stößen)
	var braking := Input.get_action_strength("brake")
	if braking > abs_brake and speed_kmh > min_speed_kmh and _pulse_timer <= 0.0:
		var slipping := false
		for wheel in _car.corner_wheels():
			if wheel.is_in_contact() and wheel.get_skidinfo() < abs_grip:
				slipping = true
		if slipping:
			_pulse_timer = 0.09
			Controller.rumble(0.4, 0.0, 0.05)
	# Begrenzer: Vollgas an der Höchstdrehzahl
	if _car.engine_rpm >= _car.profile.redline_rpm * 0.99 and _car.throttle_input > 0.5 and _pulse_timer <= 0.0:
		_pulse_timer = 0.07
		Controller.rumble(0.22, 0.0, 0.05)
