class_name SaveGame
extends Node
## Spielstand: Beim Beenden (Fenster schließen, Cmd+Q, „Spiel beenden“) und alle autosave_minutes Minuten merkt sich
## das Spiel Position, Blickrichtung, Auto, Lack, Uhrzeit, Tag im Spiel (Mondalter), Wetter und Jahreszeit
## (spielstand.cfg über SaveFiles). Beim nächsten Start fragt game.gd start_state(): Der Ladebildschirm lädt gleich
## dort, und das Auto kommt genau an die gespeicherte Stelle (lag sie neben der Straße, an die nächste sichere
## Stelle auf der Straße). Pausemenü „Am Startpunkt neu beginnen“: reset_position().
## Testläufe (Argumente) laden und speichern nichts, außer mit --savedir (eigener Ordner, siehe SaveFiles).

const FILE := "spielstand.cfg"
const SECTION := "spielstand"

@export var game: Game
@export var car: Car
@export var garage: Garage
@export var day_night: DayNight
@export var weather: Weather
## Automatisch speichern alle so viele Minuten (damit nach einem Absturz nichts verloren geht)
@export var autosave_minutes: float = 3.0

var _timer: float = 0.0


func _ready() -> void:
	# Auch während Garage oder Pausemenü das Spiel anhalten (Zeit zählt weiter, gespeichert wird trotzdem)
	process_mode = Node.PROCESS_MODE_ALWAYS


## Gespeicherter Stand oder {} (kein Spielstand, Testlauf): {"position": Vector3, "heading": Grad}
func start_state() -> Dictionary:
	if not SaveFiles.can_save():
		return {}
	var config := SaveFiles.load_config(FILE)
	if not config.has_section_key(SECTION, "position"):
		return {}
	var position: Variant = config.get_value(SECTION, "position")
	if not position is Vector3:
		return {}
	return {"position": position, "heading": float(config.get_value(SECTION, "heading", 0.0))}


## Uhrzeit, Tag, Wetter, Jahreszeit, Auto und Lack aus dem Spielstand übernehmen (game.gd beim Start)
func apply_world() -> void:
	if not SaveFiles.can_save():
		return
	var config := SaveFiles.load_config(FILE)
	if not config.has_section(SECTION):
		return
	if day_night:
		day_night.moon_age = float(config.get_value(SECTION, "mondalter", day_night.moon_age))
		day_night.set_time(float(config.get_value(SECTION, "uhrzeit", day_night.time_of_day)))
		day_night.refresh()
	if weather:
		weather.restore(int(config.get_value(SECTION, "wetter", weather.mode)),
			int(config.get_value(SECTION, "wetter_art", weather.kind)),
			int(config.get_value(SECTION, "jahreszeit", weather.season)))
	if garage:
		garage.restore(str(config.get_value(SECTION, "auto", "")), int(config.get_value(SECTION, "lack", 0)))


## Jetzt speichern (nicht während des Ladens: dann stünde dort ein halber Sprung)
func save_now() -> void:
	if not SaveFiles.can_save() or game == null or not game.world_is_ready or car == null:
		return
	var config := ConfigFile.new()
	config.set_value(SECTION, "position", car.global_position)
	config.set_value(SECTION, "heading", rad_to_deg(atan2(car.global_basis.z.x, car.global_basis.z.z)))
	if car.profile:
		config.set_value(SECTION, "auto", car.profile.id)
	var model := car.get_node_or_null("Model") as CarModel
	config.set_value(SECTION, "lack", model.paint_index if model else 0)
	if day_night:
		config.set_value(SECTION, "uhrzeit", day_night.time_of_day)
		config.set_value(SECTION, "mondalter", day_night.moon_age)
	if weather:
		config.set_value(SECTION, "wetter", weather.mode)
		config.set_value(SECTION, "wetter_art", weather.kind)
		config.set_value(SECTION, "jahreszeit", weather.season)
	config.set_value(SECTION, "gespeichert", Time.get_datetime_string_from_system())
	SaveFiles.save_config(config, FILE)


## „Am Startpunkt neu beginnen“: Position vergessen (der Rest bleibt), beim nächsten Start geht es bei (0, 0) los
func reset_position() -> void:
	if not SaveFiles.can_save():
		return
	var config := SaveFiles.load_config(FILE)
	if config.has_section_key(SECTION, "position"):
		config.erase_section_key(SECTION, "position")
		config.erase_section_key(SECTION, "heading")
	SaveFiles.save_config(config, FILE)


func _process(delta: float) -> void:
	if game == null or not game.world_is_ready:
		return
	_timer += delta
	if _timer >= autosave_minutes * 60.0:
		_timer = 0.0
		save_now()


func _notification(what: int) -> void:
	# Fenster schließen oder Cmd+Q: vorher speichern
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_now()
