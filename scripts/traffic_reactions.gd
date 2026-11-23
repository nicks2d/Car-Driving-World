class_name TrafficReactions
extends Node3D
## Die KI reagiert auf den Spieler (Verkehr in der Nähe, zehnmal pro Sekunde geprüft):
##  - Schneidet der Spieler ein KI-Auto knapp (taucht plötzlich dicht vor ihm in seiner Spur auf), hupt es.
##  - Fährt der Spieler einem KI-Auto dicht auf (unter 0,6 s Abstand, ab 50 km/h, ein paar Sekunden), tippt es
##    kurz auf die Bremse (Bremslicht).
##  - Hängt ein schnelleres KI-Auto auf der Autobahn links hinter dem langsameren Spieler, gibt es Lichthupe.
##  - Kommt der Spieler auf der Autobahn links schnell von hinten, wechseln manche nach rechts, wenn dort frei ist.
##  - Steht der Spieler an einer Kreuzung zu lange, hupt der Wartende dahinter.
## Jede Reaktion kommt nur mit einer gewissen Wahrscheinlichkeit, je nach Fahrertyp (TrafficCar.temper: gelassen,
## normal, eilig), und danach hat das Auto eine Weile Ruhe. Die Hupe ist ein im Code erzeugter Zweiklang, der vom
## Auto her kommt (3D-Ton).

@export var traffic: Traffic
@export var car: Car
@export var roads: RoadNetwork
## Wahrscheinlichkeit je Fahrertyp [gelassen, normal, eilig]
@export var honk_chance := Vector3(0.25, 0.5, 0.85)
@export var brake_tap_chance := Vector3(0.3, 0.5, 0.75)
@export var flash_chance := Vector3(0.1, 0.35, 0.7)
## Platz machen ist eher etwas für Gelassene
@export var yield_chance := Vector3(0.75, 0.55, 0.25)
@export var junction_honk_chance := Vector3(0.2, 0.5, 0.9)
## Ruhezeit eines Autos nach einer Reaktion (Sekunden)
@export var cooldown_seconds: float = 20.0
## Knapp geschnitten: Zeitabstand unter so viel Sekunden; Drängeln: Zeitabstand und Dauer
@export var cut_gap_seconds: float = 0.8
@export var tail_gap_seconds: float = 0.6
@export var tail_seconds: float = 2.5
## Lichthupe: so lange hängt das KI-Auto hinter dem Spieler, bevor es blinkt (Sekunden)
@export var behind_seconds: float = 4.0
## Von hinten schnell: so viel schneller (km/h) und so nah (m)
@export var approach_kmh: float = 30.0
@export var approach_distance: float = 160.0
## An der Kreuzung steht der Spieler so lange (Sekunden), bevor der Hintermann hupt
@export var junction_wait: float = 5.0
@export var horn_volume_db: float = -2.0

const CHECK_INTERVAL: float = 0.1
const NEAR: float = 180.0

var _rng := RandomNumberGenerator.new()
var _timer: float = 0.0
var _player_still: float = 0.0
var _horns: Array[AudioStreamPlayer3D] = []
## Welches Auto gerade hupt (je Hupe; folgt dem Auto)
var _horn_cars: Array = []
var _sounds: Dictionary = {}
## Für Tests (--reactions): jede Reaktion ausgeben; --reactiontest: jede Reaktion sicher (Wahrscheinlichkeit 1)
var verbose: bool = false
var always: bool = false
## Zähler je Reaktion (für Tests)
var counts: Dictionary = {"hupe": 0, "bremse": 0, "lichthupe": 0, "rechts": 0, "kreuzung": 0}


func _ready() -> void:
	_rng.randomize()
	_sounds = {"kurz": _horn_sound([0.28]), "lang": _horn_sound([0.75]), "doppelt": _horn_sound([0.16, 0.12, 0.32])}
	for i in 3:
		var player := AudioStreamPlayer3D.new()
		player.bus = "Umgebung"
		player.volume_db = horn_volume_db
		player.unit_size = 12.0
		player.max_distance = 300.0
		player.attenuation_filter_cutoff_hz = 6000.0
		add_child(player)
		_horns.append(player)
		_horn_cars.append(null)


func _physics_process(delta: float) -> void:
	if traffic == null or car == null or car.freeze:
		return
	# Hupen folgen ihrem Auto
	for i in _horns.size():
		var honking: Variant = _horn_cars[i]
		if honking != null and _horns[i].playing and traffic.is_alive(honking):
			_horns[i].global_position = (honking as Traffic.TrafficCar).position + Vector3.UP
		elif not _horns[i].playing:
			_horn_cars[i] = null
	_player_still = _player_still + delta if car.linear_velocity.length() < 0.5 else 0.0
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_INTERVAL
	for c in traffic.nearest_cars(car.global_position, 12, NEAR):
		_check(c as Traffic.TrafficCar)


## Ein Auto prüfen: Lage des Spielers aus seiner Sicht (vorne/hinten in der eigenen Spur)
func _check(c: Traffic.TrafficCar) -> void:
	var flat_forward := Vector3(c.forward.x, 0.0, c.forward.z).normalized()
	var right := flat_forward.cross(Vector3.UP)
	var rel := car.global_position - c.position
	var ahead := rel.dot(flat_forward)
	var side := rel.dot(right)
	var player_speed := car.linear_velocity.dot(flat_forward)
	var same_direction := car.global_basis.z.dot(flat_forward) > 0.7
	var same_lane := absf(side) < 1.7 and absf(rel.y) < 3.0 and same_direction
	var half := (c.length + 4.5) * 0.5
	var busy := c.react_cooldown > 0.0 or c.racing or c.crash_timer > 0.0 or c.stuck
	# Knapp geschnitten: Der Spieler ist plötzlich dicht vor ihm in der Spur
	var close_ahead := same_lane and ahead > 0.0 and ahead < 45.0 \
		and (ahead - half) / maxf(c.speed, 1.0) < cut_gap_seconds and c.speed > 8.0
	if close_ahead and not c.player_was_ahead and not busy:
		_react(c, "hupe", honk_chance)
	c.player_was_ahead = same_lane and ahead > 0.0 and ahead < 60.0
	# Drängeln: Der Spieler klebt hinten dran
	var tailgating := same_lane and ahead < 0.0 and player_speed > 14.0 \
		and (-ahead - half) / maxf(player_speed, 1.0) < tail_gap_seconds
	c.tail_time = c.tail_time + CHECK_INTERVAL if tailgating else maxf(c.tail_time - CHECK_INTERVAL * 2.0, 0.0)
	if c.tail_time > tail_seconds and not busy:
		c.tail_time = 0.0
		_react(c, "bremse", brake_tap_chance)
	var highway := c.leg != null and c.leg.kind == Traffic.Kind.HIGHWAY and c.next == null
	var left_lane := highway and c.lane_target == Traffic.HW_LEFT and c.lateral == c.lane_target
	# Lichthupe: Das KI-Auto hängt links hinter dem langsameren Spieler
	var blocked := left_lane and same_lane and ahead > 0.0 and ahead - half < 40.0 \
		and c.highway_speed > player_speed + 4.0
	c.behind_time = c.behind_time + CHECK_INTERVAL if blocked else 0.0
	if c.behind_time > behind_seconds and not busy:
		c.behind_time = 0.0
		_react(c, "lichthupe", flash_chance)
	# Von hinten schnell: links Platz machen, wenn rechts frei ist
	if left_lane and same_lane and ahead < 0.0 and -ahead < approach_distance and not busy \
			and (player_speed - c.speed) * 3.6 > approach_kmh:
		if traffic._lane_free(c, Traffic.HW_RIGHT - Traffic.HW_LEFT, 40.0, 25.0):
			_react(c, "rechts", yield_chance)
		else:
			c.react_cooldown = 3.0
	# Kreuzung: Der Spieler steht vorne zu lange, der Hintermann wartet
	if _player_still > junction_wait and same_lane and ahead > 2.0 and ahead - half < 12.0 and c.speed < 0.5 \
			and not busy and roads and not roads.junctions_near(car.global_position, 30.0).is_empty():
		if _react(c, "kreuzung", junction_honk_chance):
			_player_still = junction_wait * 0.4


## Reaktion mit der Wahrscheinlichkeit für seinen Fahrertyp; danach Ruhe (auch wenn sie ausbleibt)
func _react(c: Traffic.TrafficCar, kind: String, chances: Vector3) -> bool:
	c.react_cooldown = cooldown_seconds * _rng.randf_range(0.75, 1.25)
	var chance: float = [chances.x, chances.y, chances.z][clampi(c.temper, 0, 2)]
	if not always and _rng.randf() >= chance:
		return false
	match kind:
		"hupe", "kreuzung":
			_honk(c, "doppelt" if c.temper == 2 else ("lang" if _rng.randf() < 0.4 else "kurz"))
		"bremse":
			c.brake_tap = _rng.randf_range(0.35, 0.7)
		"lichthupe":
			c.flash_timer = 1.2 if c.temper < 2 else 1.7
		"rechts":
			c.lane_target = Traffic.HW_RIGHT
			c.blink = -1
			c.blink_timer = 1.5
			c.right_free_time = 0.0
	counts[kind] = int(counts[kind]) + 1
	if verbose:
		print("REAKTION %s: %s (%s), %.0f m" % [kind, c.type, ["gelassen", "normal", "eilig"][c.temper],
			c.position.distance_to(car.global_position)])
	return true


## Hupen: freie Hupe nehmen (oder die älteste), Tonhöhe je Auto etwas anders, Lkw tiefer
func _honk(c: Traffic.TrafficCar, pattern: String) -> void:
	var index := 0
	for i in _horns.size():
		if not _horns[i].playing:
			index = i
			break
	var horn := _horns[index]
	horn.stream = _sounds[pattern]
	horn.pitch_scale = 0.62 if c.truck else 0.9 + 0.2 * fposmod(c.length * 7.31 + c.width * 3.7, 1.0)
	horn.global_position = c.position + Vector3.UP
	horn.play()
	_horn_cars[index] = c


## Hupe als Ton: zwei Töne (Terz), mit Obertönen (etwas rau), weich ein- und ausgeblendet. pieces = abwechselnd
## Ton und Pause (Sekunden)
func _horn_sound(pieces: Array) -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	var tone := true
	for length: float in pieces:
		var count := int(length * rate)
		for i in count:
			var value := 0.0
			if tone:
				var t := float(i) / rate
				var envelope := clampf(i / (0.012 * rate), 0.0, 1.0) * clampf((count - i) / (0.03 * rate), 0.0, 1.0)
				for f: float in [415.0, 520.0]:
					value += sin(TAU * f * t) + 0.45 * sin(TAU * f * 2.0 * t) + 0.25 * sin(TAU * f * 3.0 * t)
				value = clampf(value * 0.28, -1.0, 1.0) * envelope
			var sample := int(value * 30000.0)
			data.append(sample & 0xFF)
			data.append((sample >> 8) & 0xFF)
		tone = not tone
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	return stream
