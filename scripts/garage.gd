class_name Garage
extends CanvasLayer
## Die Garage (Entwurf „Glas“): Das Spiel pausiert, eine Kamera kreist langsam um das Auto an
## seiner Stelle in der Welt, das HUD ist aus. Links ein Glas-Panel mit den Daten (Balken im
## Vergleich zum stärksten Auto), Lack, HUD-Farbe, Sportauspuff, Welt (Tageszeit, Wetter,
## Jahreszeit – die Vorschau ändert sich sofort) und „Losfahren“. Oben rechts Reiter für die
## Marken (`CarProfile.brand`), unten rechts die Autos der gewählten Marke als Karten (nach
## Baujahr). Auto, Lack und Einstellungen werden in user:// gespeichert.
##
## Bedienung: Maus, ↑ ↓ Marke, ← → Auto, C Lack, Enter losfahren, Esc zurück (ohne Autowechsel).

## Wird gesendet, wenn die Garage geschlossen wurde
signal closed

@export var car: Car
## Alle Autos (Profile), in dieser Reihenfolge als Karten
@export var cars: Array[CarProfile] = []
@export var hud: CanvasLayer
@export var day_night: DayNight
@export var weather: Weather
## Für die Sammlung (entdeckte Aussichtspunkte mit Fotos)
@export var viewpoints: Viewpoints
## Leistungsprüfstand (Knopf „Prüfstand“)
@export var dyno: Dyno
## Orte-Sammlung (Entdecker-Karte)
@export var exploration: Exploration

@export_group("Kamera")
## Abstand der Kamera vom Auto (mal Radstand) und Höhe über dem Auto
@export var orbit_distance_factor: float = 2.6
@export var orbit_height: float = 1.6
## So schnell kreist die Kamera (Bogenmaß pro Sekunde)
@export var orbit_speed: float = 0.12
## Bildmitte nach links schieben, damit das Auto rechts neben dem Panel steht
@export var camera_shift: float = -1.5
@export var camera_fov: float = 50.0

## Speicherdatei (über SaveFiles)
const SETTINGS_FILE := "einstellungen.cfg"
const TIMES: Array[float] = [7.5, 13.0, 19.5, 23.5]
const TIME_NAMES: Array[String] = ["Morgen", "Mittag", "Abend", "Nacht"]
const WEATHER_MODES: Array[int] = [-1, Weather.Kind.CLEAR, Weather.Kind.RAIN, Weather.Kind.FOG, Weather.Kind.SNOW]
const WEATHER_NAMES: Array[String] = ["Auto", "Klar", "Regen", "Nebel", "Schnee"]
const PANEL_RECT := Rect2(40.0, 36.0, 500.0, 832.0)
const DARK_TEXT := Color("#0B1530")

var is_open: bool = false
## Wurde schon einmal losgefahren? (Beim Start gibt es kein „Zurück“)
var _has_driven: bool = false
var _selected: int = 0
var _paint: int = 0
var _open_selected: int = 0
var _open_paint: int = 0
var _accent_index: int = 0
## Sportauspuff an (für Pops und Flammen, siehe Car.sport_exhaust)
var sport_exhaust: bool = true
var _camera: Camera3D
var _orbit_angle: float = 0.6
var _dragging: bool = false
var _hud_was_visible: bool = true
## Marken in der Reihenfolge ihres ersten Autos in `cars`, je Marke die Nummern ihrer Autos
## (nach Baujahr) und das zuletzt gewählte Auto (Marke → Nummer)
var _brands: Array[String] = []
var _brand_cars: Array = []
var _brand_choice: Dictionary = {}

# Oberfläche
var _root: Control
var _name_label: Label
var _subtitle_label: Label
var _bars: Array = []  # [Name-Label, Wert-Label, Bar]
var _paint_row: HBoxContainer
var _accent_row: HBoxContainer
var _exhaust_toggle: Toggle
## „Kein Kennzeichen“ (pro Auto): dann auch keins vom Modell selbst
var _no_plate_toggle: Toggle
var _plate_edit: LineEdit
var _plate_hint: Label
var _time_buttons: Array[Button] = []
var _weather_buttons: Array[Button] = []
var _season_buttons: Array[Button] = []
## Mondphase: Neumond, zunehmende Sichel, zunehmender Halbmond, Vollmond, abnehmender Halbmond,
## abnehmende Sichel (Index in DayNight-Phasen 0–7)
var _moon_buttons: Array[Button] = []
const MOON_BUTTON_PHASES: Array[int] = [0, 1, 2, 4, 6, 7]
var _drive_button: Button
var _cards: Array[CarCard] = []
var _brand_tabs: Array[Button] = []
var _credits: Control
var _credits_label: RichTextLabel
## Autos aus dem Spiel (ohne eigene), Reihen der Karten und Marken (beim Neuaufbau ersetzt)
var _base_cars: Array[CarProfile] = []
var _cards_row: Control
var _brand_row: Control
## Eigene Autos: Fenster „Fahrwerte“ und sein Knopf (nur bei eigenen Autos sichtbar)
var _stats_overlay: Control
var _stats_button: Button
## Tastenhinweise der Garage: [Label, Text für die Tastatur, Controller-Knopf („b:0“) oder „dpad“]
var _hint_keys: Array = []
var _collection: Control
## Liste in der Sammlung (füllt fill_collection)
var collection_list: VBoxContainer
## Reiter der Sammlung: 0 = Orte, 1 = Aussichtspunkte
var _collection_page: int = 0
var _collection_tabs: Array[Button] = []


# ---------------------------------------------------------------------------
# Kleine Bausteine der Oberfläche
# ---------------------------------------------------------------------------

## Balken (Anteil 0 bis 1) in Akzentfarbe auf heller Spur
class Bar extends Control:
	var ratio: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 4.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		UiStyle.draw_box(self, Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.12), 2)
		if ratio > 0.0:
			UiStyle.draw_box(self, Rect2(Vector2.ZERO, Vector2(size.x * clampf(ratio, 0.0, 1.0), size.y)), UiStyle.accent, 2)


## Runder Farbknopf, der gewählte mit Ring in Akzentfarbe
class Swatch extends Control:
	signal pressed
	var color: Color = Color.WHITE
	var selected: bool = false
	var diameter: float = 40.0

	func _init(swatch_color: Color, size_px: float) -> void:
		color = swatch_color
		diameter = size_px
		custom_minimum_size = Vector2(size_px + 8.0, size_px + 8.0)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		var center := size * 0.5
		if selected:
			draw_arc(center, diameter * 0.5 + 3.0, 0.0, TAU, 48, UiStyle.accent, 2.5, true)
		draw_circle(center, diameter * 0.5 - (2.0 if selected else 0.0), color)
		draw_arc(center, diameter * 0.5 - (2.0 if selected else 0.0), 0.0, TAU, 48, Color(1, 1, 1, 0.25), 1.0, true)
		# Mit dem Controller ausgewählt (Pausemenü): weißer Ring
		if has_focus() and Controller.using_pad:
			draw_arc(center, diameter * 0.5 + 4.0, 0.0, TAU, 48, Color.WHITE, 2.0, true)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var mouse := event as InputEventMouseButton
		if (mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
			pressed.emit()
			accept_event()


## Schalter (an/aus) wie bei einem Handy
class Toggle extends Control:
	signal toggled(on: bool)
	var on: bool = true

	func _init() -> void:
		custom_minimum_size = Vector2(46.0, 26.0)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		var rect := Rect2(Vector2(0.0, (size.y - 26.0) * 0.5), Vector2(46.0, 26.0))
		UiStyle.draw_box(self, rect, UiStyle.accent if on else Color(1, 1, 1, 0.16), 13)
		var knob_x := rect.position.x + (33.0 if on else 13.0)
		draw_circle(Vector2(knob_x, rect.get_center().y), 10.0, Color.WHITE)
		# Mit dem Controller ausgewählt (Pausemenü): weißer Rahmen
		if has_focus() and Controller.using_pad:
			UiStyle.draw_box(self, rect.grow(3.0), Color(0, 0, 0, 0), 16, Color.WHITE, 2)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var mouse := event as InputEventMouseButton
		if (mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
			on = not on
			queue_redraw()
			toggled.emit(on)
			accept_event()


## Karte eines Autos unten rechts
class CarCard extends Control:
	signal pressed
	var title: String = ""
	var subtitle: String = ""
	var selected: bool = false
	var available: bool = true

	func _init() -> void:
		custom_minimum_size = Vector2(132.0, 94.0)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var glass := GlassPanel.new()
		glass.radius = 18.0
		glass.set_anchors_preset(Control.PRESET_FULL_RECT)
		glass.show_behind_parent = true
		add_child(glass)

	func _draw() -> void:
		var alpha := 1.0 if available else 0.4
		if selected:
			UiStyle.draw_box(self, Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0), 18, UiStyle.accent, 2)
		UiStyle.draw_text(self, title, Vector2(18.0, 52.0), 18, "semibold", Color(1, 1, 1, alpha))
		UiStyle.draw_text(self, subtitle if available else "Modell fehlt", Vector2(18.0, 74.0), 14, "regular",
			Color(1, 1, 1, 0.62 * alpha))

	func _gui_input(event: InputEvent) -> void:
		var mouse := event as InputEventMouseButton
		if mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			pressed.emit()


# ---------------------------------------------------------------------------
# Öffnen, schließen, Einstellungen
# ---------------------------------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	add_to_group("input_mode")
	_camera = Camera3D.new()
	_camera.fov = camera_fov
	_camera.far = 30000.0
	_camera.near = 0.1
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	# Das Automodell muss auch bei angehaltenem Spiel laden können
	if car and car.has_node("Model"):
		car.get_node("Model").process_mode = Node.PROCESS_MODE_ALWAYS
	_keep_available_cars()
	_base_cars = cars.duplicate()
	_add_custom_cars()
	if CustomCars.instance:
		CustomCars.instance.changed.connect(_on_custom_cars_changed)
	_sort_brands()
	_build_ui()
	visible = false
	_load_settings()


## Gespeicherte Wahl gleich aufs Auto anwenden (auch wenn die Garage beim Start nicht aufgeht)
func _load_settings() -> void:
	var config := SaveFiles.load_config(SETTINGS_FILE)
	if config.has_section("garage") or config.has_section("hud") or config.has_section("auto"):
		var id: String = config.get_value("garage", "car", "")
		for i in cars.size():
			if cars[i].id == id and CarModel.is_available(cars[i]):
				_selected = i
		_paint = config.get_value("garage", "paint", 0)
		_accent_index = clampi(config.get_value("hud", "akzent", 0), 0, UiStyle.ACCENTS.size() - 1)
		sport_exhaust = config.get_value("auto", "sportauspuff", true)
	UiStyle.accent = UiStyle.ACCENTS[_accent_index]
	if car:
		car.sport_exhaust = sport_exhaust
		if cars.size() > 0 and car.profile != cars[_selected]:
			car.apply_profile(cars[_selected])
	_apply_paint_to_car()


func _save_settings() -> void:
	# Testläufe (Argumente wie --selftest) speichern nichts, sonst wäre danach das Testauto gewählt
	var debug_tools := get_node_or_null("../DebugTools")
	if debug_tools and debug_tools.is_active():
		return
	var config := SaveFiles.load_config(SETTINGS_FILE)
	config.set_value("garage", "car", cars[_selected].id)
	config.set_value("garage", "paint", _paint)
	config.set_value("hud", "akzent", _accent_index)
	config.set_value("auto", "sportauspuff", sport_exhaust)
	SaveFiles.save_config(config, SETTINGS_FILE)


func open() -> void:
	if is_open:
		return
	is_open = true
	UiFade.set_shown(self, true)
	get_tree().paused = true
	if hud:
		_hud_was_visible = hud.visible
		UiFade.set_shown(hud, false)
	_camera.current = true
	# Nach der Kennung vergleichen: eigene Autos bekommen beim Neuladen ein neues Profil-Objekt
	for i in cars.size():
		if car and car.profile and cars[i].id == car.profile.id:
			_selected = i
	_open_selected = _selected
	_open_paint = _paint
	_rest_wheels()
	_welcome()
	_credits.visible = false
	_collection.visible = false
	if _stats_overlay:
		_stats_overlay.visible = false
	_refresh_all()


## Tastatur oder Controller: Hinweise unten und bei den Marken passend beschriften (Gruppe „input_mode“)
func on_input_mode_changed() -> void:
	# Hinweise von neu aufgebauten Reihen (eigene Autos) sind schon weg
	_hint_keys = _hint_keys.filter(func(entry: Array) -> bool: return is_instance_valid(entry[0]))
	for entry: Array in _hint_keys:
		var label: Label = entry[0]
		if not Controller.using_pad:
			label.text = entry[1]
		elif entry[2] == "dpad":
			label.text = "✚ ▲ ▼"
		else:
			label.text = Controller.label(entry[2])


func _notification(what: int) -> void:
	# Sprache gewechselt: Beschriftungen übersetzt Godot selbst, zusammengesetzte Texte hier neu
	if what == NOTIFICATION_TRANSLATION_CHANGED and _credits_label:
		_credits_label.text = _credits_text()
		for i in _cards.size():
			if _cards[i]:
				_cards[i].subtitle = _card_subtitle(cars[i])
				_cards[i].queue_redraw()
		if is_open:
			_refresh_all()


## Spielstand: dieses Auto mit diesem Lack nehmen (nur, wenn sein Modell da ist)
func restore(car_id: String, paint: int) -> void:
	for i in cars.size():
		if cars[i].id == car_id and CarModel.is_available(cars[i]):
			_selected = i
			_paint = paint
			if car and car.profile != cars[i]:
				car.apply_profile(cars[i])
			_apply_paint_to_car()
			return


## Garage schließen. drive = true: gewähltes Auto behalten, sonst zurück zum vorherigen
func close(drive: bool) -> void:
	if not is_open:
		return
	if not drive and (_selected != _open_selected or _paint != _open_paint):
		_selected = _open_selected
		_paint = _open_paint
		car.apply_profile(cars[_selected])
		_apply_paint_to_car()
	is_open = false
	UiFade.set_shown(self, false)
	_has_driven = true
	var model := car.get_node_or_null("Model") as CarModel if car else null
	if model:
		model.end_welcome()
	_camera.current = false
	if hud:
		UiFade.set_shown(hud, _hud_was_visible)
	# Neues Auto: aufrecht und etwas angehoben an derselben Stelle absetzen
	if _selected != _open_selected:
		var spot := Transform3D(Basis(Vector3.UP, atan2(car.global_basis.z.x, car.global_basis.z.z)),
			car.global_position + Vector3.UP * 0.6)
		car.teleport(spot)
	_save_settings()
	get_tree().paused = false
	closed.emit()


## Räder in Ruhelage setzen. Solange das Auto beim Laden eingefroren war, hat die Physik
## ihre Lage verstellt; im angehaltenen Spiel korrigiert sie das nicht von selbst.
func _rest_wheels() -> void:
	if car == null or car.profile == null:
		return
	var wheels := car.corner_wheels()
	for i in wheels.size():
		wheels[i].transform = Transform3D(Basis(), Car.resting_wheel_center(car.profile, i))


## Begrüßungslicht: Tagfahrlicht, Scheinwerfer, Rücklicht, Motorstart (CarModel.play_welcome)
func _welcome() -> void:
	var model := car.get_node_or_null("Model") as CarModel if car else null
	if model:
		model.play_welcome()


func _apply_paint_to_car() -> void:
	var model := car.get_node_or_null("Model") as CarModel if car else null
	if model:
		model.set_paint(_paint)


func _unhandled_input(event: InputEvent) -> void:
	# Etwas anderes (z. B. die große Karte) hat das Spiel angehalten: dann nicht stören
	if not is_open and get_tree().paused:
		return
	# Auf dem Prüfstand bedient der sich selbst
	if dyno and dyno.is_open:
		return
	if event.is_action_pressed("open_garage"):
		if is_open:
			close(true)
		else:
			open()
		get_viewport().set_input_as_handled()
		return
	if not is_open:
		return
	# Controller: X Lack, Y Tageszeit, LB/RB Wetter, View/Share Jahreszeit (Steuerkreuz: Auto und Marke, A fahren)
	var pad := event as InputEventJoypadButton
	if pad and pad.pressed and not _credits.visible and not _collection.visible and not _stats_overlay.visible:
		var handled := true
		match pad.button_index:
			JOY_BUTTON_X:
				_set_paint(_paint + 1)
			JOY_BUTTON_Y:
				_set_time(posmod(_time_index() + 1, TIMES.size()))
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				var step := -1 if pad.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
				var current := WEATHER_MODES.find(weather.mode) if weather else 0
				_set_weather(posmod(current + step, WEATHER_MODES.size()))
			JOY_BUTTON_BACK:
				if weather:
					_set_season(posmod(weather.season + 1, 4))
			_:
				handled = false
		if handled:
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_accept"):
		close(true)
	elif event.is_action_pressed("ui_cancel"):
		if _credits.visible or _collection.visible or (_stats_overlay and _stats_overlay.visible):
			_credits.visible = false
			_collection.visible = false
			_stats_overlay.visible = false
		else:
			close(not _has_driven)
	elif event.is_action_pressed("ui_left"):
		_step_car(-1)
	elif event.is_action_pressed("ui_right"):
		_step_car(1)
	elif event.is_action_pressed("ui_up"):
		_step_brand(-1)
	elif event.is_action_pressed("ui_down"):
		_step_brand(1)
	elif event.is_action_pressed("cycle_paint"):
		_set_paint(_paint + 1)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open or car == null:
		return
	if not _dragging:
		_orbit_angle += orbit_speed * delta
	# Kamera kreist um das Auto, bleibt aber über dem Gelände
	var target := car.global_position + Vector3.UP * 0.55
	var distance := car.profile.wheelbase * orbit_distance_factor if car.profile else 7.0
	var eye := target + Vector3(sin(_orbit_angle), 0.0, cos(_orbit_angle)) * distance + Vector3.UP * orbit_height
	var space := car.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(eye + Vector3.UP * 80.0, eye - Vector3.UP * 80.0)
	query.exclude = [car.get_rid()]
	var hit := space.intersect_ray(query)
	if not hit.is_empty() and eye.y < hit["position"].y + 1.0:
		eye.y = hit["position"].y + 1.0
	_camera.global_transform = Transform3D(Basis.looking_at(target - eye), eye)
	_camera.h_offset = camera_shift


# ---------------------------------------------------------------------------
# Auswahl
# ---------------------------------------------------------------------------

## Nur Autos, deren Modell da ist (Download-Version ohne NC/ND-Modelle: die fehlen dann ganz, auch ihre
## Marke). Fehlen alle (Projekt frisch von GitHub, ohne Modelle), bleiben alle ausgegraut sichtbar.
func _keep_available_cars() -> void:
	var available: Array[CarProfile] = []
	for profile in cars:
		if CarModel.is_available(profile):
			available.append(profile)
	if not available.is_empty():
		cars = available


## Ist ein eigenes Auto dasselbe Modell wie ein eingebautes (gleicher Sketchfab-Link)? Dann nicht doppelt zeigen
func _is_built_in(profile: CarProfile) -> bool:
	var url := str(profile.get_meta("source_url", ""))
	if url == "":
		return false
	for base in _base_cars:
		if base.credit.contains(url):
			return true
	return false


## Eigene Autos (CustomCars) hinten anhängen, unter der Marke „Eigene Autos“
func _add_custom_cars() -> void:
	var list: Array[CarProfile] = []
	list.append_array(_base_cars)
	if CustomCars.instance:
		for profile in CustomCars.instance.profiles:
			if not _is_built_in(profile):
				list.append(profile)
	cars = list


## Ein eigenes Auto kam dazu (fertig geladen) oder ging weg: Karten und Marken neu
func _on_custom_cars_changed() -> void:
	if _cards_row == null:
		return
	# Das Auto, das gerade fährt, bleibt gewählt (es kann schon ein eigenes Auto sein, z. B. mit --car=eigen_…)
	var selected_id := cars[_selected].id if _selected < cars.size() else ""
	if car and car.profile:
		selected_id = car.profile.id
	_add_custom_cars()
	_brands.clear()
	_brand_cars.clear()
	_sort_brands()
	for row in [_cards_row, _brand_row]:
		if is_instance_valid(row):
			(row as Control).queue_free()
	# Der Tastenhinweis bei den Marken gehört zur alten Reihe
	_hint_keys = _hint_keys.filter(func(entry: Array) -> bool: return entry[2] != "dpad")
	_cards.clear()
	_brand_tabs.clear()
	_build_cards()
	_build_brand_tabs()
	_selected = 0
	for i in cars.size():
		if cars[i].id == selected_id:
			_selected = i
	if is_open:
		_refresh_all()
	on_input_mode_changed()


func _sort_brands() -> void:
	for i in cars.size():
		if cars[i].brand not in _brands:
			_brands.append(cars[i].brand)
			_brand_cars.append([])
		_brand_cars[_brands.find(cars[i].brand)].append(i)
	for list: Array in _brand_cars:
		list.sort_custom(func(a: int, b: int) -> bool: return cars[a].year < cars[b].year)


func _brand_of(index: int) -> int:
	return _brands.find(cars[index].brand)


## Nächstes Auto derselben Marke (nach Baujahr, am Ende wieder von vorn)
func _step_car(step: int) -> void:
	var list: Array = _brand_cars[_brand_of(_selected)]
	var at := list.find(_selected)
	for k in range(1, list.size()):
		var index: int = list[posmod(at + step * k, list.size())]
		if CarModel.is_available(cars[index]):
			_pick_car(index)
			return


## Nächste Marke, von der mindestens ein Modell da ist
func _step_brand(step: int) -> void:
	var current := _brand_of(_selected)
	for k in range(1, _brands.size()):
		if _pick_brand(posmod(current + step * k, _brands.size())):
			return


## Zur Marke wechseln: das dort zuletzt gewählte Auto, sonst das älteste vorhandene.
## false = von dieser Marke ist kein Modell da
func _pick_brand(brand: int) -> bool:
	if brand == _brand_of(_selected):
		return true
	var list: Array = _brand_cars[brand].duplicate()
	if _brand_choice.has(_brands[brand]):
		list.push_front(_brand_choice[_brands[brand]])
	for index: int in list:
		if CarModel.is_available(cars[index]):
			_pick_car(index)
			return true
	return false


func _pick_car(index: int) -> void:
	if index == _selected or not CarModel.is_available(cars[index]):
		return
	_selected = index
	_brand_choice[cars[index].brand] = index
	_paint = 0
	car.apply_profile(cars[index])
	_rest_wheels()
	_apply_paint_to_car()
	_welcome()
	_refresh_all()


## Kennzeichen prüfen (z. B. „M-CD 2026“) und für dieses Auto speichern
func _set_plate(text: String) -> void:
	var plate := LicensePlate.normalize(text)
	if plate == "":
		_plate_hint.text = "Format: M-CD 2026"
		_plate_hint.add_theme_color_override("font_color", UiStyle.RED)
		return
	_plate_edit.text = plate
	_plate_hint.text = ""
	var config := SaveFiles.load_config(SETTINGS_FILE)
	config.set_value("kennzeichen", cars[_selected].id, plate)
	SaveFiles.save_config(config, SETTINGS_FILE)
	var model := car.get_node_or_null("Model") as CarModel if car else null
	if model:
		model.refresh_plates()


## „Kein Kennzeichen“ für das gewählte Auto (gespeichert in [kennzeichen_aus])
func _set_no_plate(on: bool) -> void:
	_plate_edit.editable = not on
	var debug_tools := get_node_or_null("../DebugTools")
	if not (debug_tools and debug_tools.is_active()):
		var config := SaveFiles.load_config(SETTINGS_FILE)
		config.set_value("kennzeichen_aus", cars[_selected].id, on)
		SaveFiles.save_config(config, SETTINGS_FILE)
	var model := car.get_node_or_null("Model") as CarModel if car else null
	if model:
		model.refresh_plates()


func _set_paint(index: int) -> void:
	var count := cars[_selected].paint_colors.size()
	if count == 0:
		return
	_paint = wrapi(index, 0, count)
	_apply_paint_to_car()
	_fill_paint()


func _set_accent(index: int) -> void:
	_accent_index = index
	UiStyle.accent = UiStyle.ACCENTS[index]
	_refresh_all()


## Für das Einstellungsmenü: HUD-Farbe und Sportauspuff setzen und speichern
func set_accent(index: int) -> void:
	_set_accent(clampi(index, 0, UiStyle.ACCENTS.size() - 1))
	_save_settings()


func accent_index() -> int:
	return _accent_index


func set_sport_exhaust(on: bool) -> void:
	sport_exhaust = on
	if car:
		car.sport_exhaust = on
	_save_settings()


## Welche Tageszeit-Taste passt zur Uhrzeit (Morgen, Mittag, Abend, Nacht)?
func _time_index() -> int:
	var hour := day_night.time_of_day if day_night else 12.0
	if hour >= 5.0 and hour < 10.5:
		return 0
	if hour >= 10.5 and hour < 16.5:
		return 1
	if hour >= 16.5 and hour < 21.5:
		return 2
	return 3


func _set_time(index: int) -> void:
	if day_night:
		day_night.set_time(TIMES[index])
	_select_segment(_time_buttons, index)


func _set_weather(index: int) -> void:
	if weather:
		weather.set_mode(WEATHER_MODES[index], true)
	if day_night:
		day_night.refresh()
	_select_segment(_weather_buttons, index)


func _set_moon(index: int) -> void:
	if day_night:
		day_night.set_moon_phase(MOON_BUTTON_PHASES[index])
	_select_segment(_moon_buttons, index)


func _set_season(index: int) -> void:
	if weather:
		weather.set_season(index, true)
	if day_night:
		day_night.refresh()
	_select_segment(_season_buttons, index)


func _refresh_all() -> void:
	var p := cars[_selected]
	if _stats_button:
		_stats_button.visible = p.custom_file != ""
	_name_label.text = p.display_name
	# Lange Namen (z. B. „C 63 AMG Coupé Black Series“) kleiner, damit sie ins Panel passen
	var name_size := 38
	while name_size > 26 and UiStyle.text_width(p.display_name, name_size, "extrabold") > PANEL_RECT.size.x - 66.0:
		name_size -= 2
	_name_label.add_theme_font_size_override("font_size", name_size)
	_subtitle_label.text = p.subtitle
	if _plate_edit and not _plate_edit.has_focus():
		_plate_edit.text = CarModel.plate_text(p.id)
		_plate_hint.text = ""
	if _no_plate_toggle:
		_no_plate_toggle.on = not CarModel.plates_enabled(p.id)
		_no_plate_toggle.queue_redraw()
		_plate_edit.editable = _no_plate_toggle.on == false
	_fill_bars(p)
	_fill_paint()
	_fill_accents()
	_exhaust_toggle.on = sport_exhaust
	_exhaust_toggle.queue_redraw()
	# Welt: was gerade eingestellt ist
	if day_night:
		_select_segment(_time_buttons, _time_index())
	if weather:
		var weather_index := WEATHER_MODES.find(weather.mode)
		_select_segment(_weather_buttons, weather_index)
		_select_segment(_season_buttons, weather.season)
	if day_night and not _moon_buttons.is_empty():
		var phase := day_night.moon_phase_index()
		var nearest := 0
		for k in MOON_BUTTON_PHASES.size():
			if absi(MOON_BUTTON_PHASES[k] - phase) < absi(MOON_BUTTON_PHASES[nearest] - phase):
				nearest = k
		_select_segment(_moon_buttons, nearest)
	_drive_button.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.accent, 16))
	_drive_button.add_theme_stylebox_override("hover", UiStyle.box(UiStyle.accent.lightened(0.12), 16))
	_drive_button.add_theme_stylebox_override("pressed", UiStyle.box(UiStyle.accent.darkened(0.1), 16))
	var brand := _brand_of(_selected)
	_select_segment(_brand_tabs, brand)
	for i in _cards.size():
		_cards[i].selected = i == _selected
		_cards[i].visible = _brand_of(i) == brand
		_cards[i].queue_redraw()
	for bar: Array in _bars:
		(bar[2] as Bar).queue_redraw()


## Fünf Balken, jeweils im Vergleich zum stärksten Auto (beim Gewicht zum schwersten,
## bei 0–100 zum schnellsten)
func _fill_bars(p: CarProfile) -> void:
	var max_power := 1.0
	var max_torque := 1.0
	var max_mass := 1.0
	var max_top := 1.0
	var best_sprint := 99.0
	for other in cars:
		max_power = maxf(max_power, other.power_ps)
		max_torque = maxf(max_torque, other.max_torque_nm)
		max_mass = maxf(max_mass, other.mass)
		max_top = maxf(max_top, _top_speed(other))
		if other.measured_0_100 > 0.0:
			best_sprint = minf(best_sprint, other.measured_0_100)
	var sprint := p.measured_0_100
	var rows := [
		["Leistung", Lang.t("%d PS") % p.power_ps, p.power_ps / max_power],
		["Drehmoment", Lang.t("%d Nm") % roundi(p.max_torque_nm), p.max_torque_nm / max_torque],
		["Gewicht", Lang.t("%s kg · %s") % [_thousands(roundi(p.mass)), _short_drive(p)], p.mass / max_mass],
		["0–100 km/h", (Lang.number(sprint, 1) + " s") if sprint > 0.0 else "–",
			best_sprint / sprint if sprint > 0.0 else 0.0],
		["Spitze", Lang.t("%d km/h") % roundi(_top_speed(p)), _top_speed(p) / max_top],
	]
	for i in rows.size():
		(_bars[i][0] as Label).text = rows[i][0]
		(_bars[i][1] as Label).text = rows[i][1]
		(_bars[i][2] as Bar).ratio = rows[i][2]
		(_bars[i][2] as Bar).queue_redraw()


## „Allrad (M xDrive, heckbetont)“ → „Allrad“
func _short_drive(p: CarProfile) -> String:
	return Lang.t(p.drive_text.get_slice(" (", 0))


func _top_speed(p: CarProfile) -> float:
	return p.measured_top_kmh if p.measured_top_kmh > 0.0 else p.top_speed_kmh


func _thousands(value: int) -> String:
	return Lang.number(value)


func _fill_paint() -> void:
	for child in _paint_row.get_children():
		child.queue_free()
	var p := cars[_selected]
	for i in p.paint_colors.size():
		var swatch := Swatch.new(p.paint_colors[i], 40.0)
		swatch.selected = i == _paint
		swatch.pressed.connect(_set_paint.bind(i))
		_paint_row.add_child(swatch)


func _fill_accents() -> void:
	for child in _accent_row.get_children():
		child.queue_free()
	for i in UiStyle.ACCENTS.size():
		var swatch := Swatch.new(UiStyle.ACCENTS[i], 24.0)
		swatch.selected = i == _accent_index
		swatch.pressed.connect(_set_accent.bind(i))
		_accent_row.add_child(swatch)


func _select_segment(buttons: Array[Button], index: int) -> void:
	for i in buttons.size():
		var chosen := i == index
		var style := UiStyle.box(Color.WHITE if chosen else Color(0, 0, 0, 0), 11)
		for state in ["normal", "hover", "pressed", "focus"]:
			buttons[i].add_theme_stylebox_override(state, style if chosen or state == "normal" or state == "focus"
				else UiStyle.box(Color(1, 1, 1, 0.08), 11))
		buttons[i].add_theme_color_override("font_color", DARK_TEXT if chosen else Color(1, 1, 1, 0.8))
		buttons[i].add_theme_color_override("font_hover_color", DARK_TEXT if chosen else Color.WHITE)
		buttons[i].add_theme_color_override("font_pressed_color", DARK_TEXT)
		buttons[i].add_theme_font_override("font", UiStyle.font("semibold" if chosen else "medium"))


# ---------------------------------------------------------------------------
# Oberfläche bauen
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Ziehen mit der Maus im freien Bereich dreht die Kamera
	_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_root.gui_input.connect(_on_background_input)
	add_child(_root)
	_build_panel()
	_build_cards()
	_build_brand_tabs()
	_credits = _build_overlay("Credits")
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_font_override("normal_font", UiStyle.font("regular"))
	text.add_theme_font_override("bold_font", UiStyle.font("semibold"))
	text.add_theme_font_size_override("normal_font_size", 15)
	text.add_theme_font_size_override("bold_font_size", 15)
	text.text = _credits_text()
	_credits_label = text
	_credits.get_meta("content").add_child(text)
	_stats_overlay = _build_overlay("Fahrwerte")
	# Wenig Inhalt: kleiner als Credits und Sammlung
	_stats_overlay.size = Vector2(760.0, 380.0)
	_stats_overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_collection = _build_overlay("Sammlung")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_collection.get_meta("content").add_child(tabs)
	for i in 2:
		var tab := _outline_button(["Orte", "Aussichtspunkte"][i], _show_collection.bind(i))
		tabs.add_child(tab)
		_collection_tabs.append(tab)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_collection.get_meta("content").add_child(scroll)
	collection_list = VBoxContainer.new()
	collection_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	collection_list.add_theme_constant_override("separation", 12)
	scroll.add_child(collection_list)
	collection_list.add_child(UiStyle.label("Noch keine Aussichtspunkte entdeckt. Halte an einem an (Schild „Aussichtspunkt“).",
		15, "regular", UiStyle.TEXT_DIM))


## Credits: nur Modelle, die wirklich im Spiel sind (Garage, Verkehr, Tankstelle), dazu Schrift, Texturen, Engine
func _credits_text() -> String:
	var credits := "[b]Car Driving World %s[/b] · © 2026 Nick Aldinger\n\n" % WhatsNew.version()
	credits += Lang.t("Automodelle (von Sketchfab, für das Spiel verändert: skaliert, Räder getrennt, Teile ausgeblendet, eigene Materialien):") + "\n\n"
	for profile in cars:
		if CarModel.is_available(profile):
			credits += "[b]%s[/b] (%s)\n%s\n\n" % [profile.display_name, profile.subtitle, profile.credit]
	var others := ""
	for type: String in Traffic.TYPES:
		var info: Dictionary = Traffic.TYPES[type]
		if info.has("model") and ResourceLoader.exists(Traffic.MODEL_PATH % info["model"]):
			others += "[b]%s[/b]\n%s\n\n" % [info["name"], info["credit"]]
	if ResourceLoader.exists(RoadNetwork.STATION_MODEL):
		others += "[b]%s[/b]\n%s\n\n" % [Lang.t("Tankstelle"), RoadNetwork.STATION_CREDIT]
	if others != "":
		credits += Lang.t("Verkehr und Raststätte:") + "\n\n" + others
	credits += Lang.t("Schrift: Inter von Rasmus Andersson und The Inter Project Authors (SIL Open Font License 1.1).") + "\n"
	credits += Lang.t("Texturen: Poly Haven (CC0). Engine: Godot Engine (MIT-Lizenz), Physik Jolt (MIT).") + "\n"
	credits += Lang.t("Alles andere (Welt, Straßen, Himmel, Klang): im Spiel selbst erzeugt.")
	return credits


func _build_panel() -> void:
	var panel := Control.new()
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(panel)
	var glass := GlassPanel.new()
	glass.radius = 28.0
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(glass)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 33)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	margin.add_child(box)

	var heading := UiStyle.label("GARAGE", 13, "semibold", UiStyle.accent, 2)
	box.add_child(heading)
	_name_label = UiStyle.label("", 38, "extrabold")
	box.add_child(_name_label)
	_subtitle_label = UiStyle.label("", 17, "regular", UiStyle.TEXT_DIM)
	box.add_child(_subtitle_label)
	_spacer(box, 14)
	for i in 5:
		var row := HBoxContainer.new()
		var name_label := UiStyle.label("", 16, "regular", Color(1, 1, 1, 0.85))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var value_label := UiStyle.label("", 16, "semibold")
		row.add_child(value_label)
		box.add_child(row)
		_spacer(box, 6)
		var bar := Bar.new()
		box.add_child(bar)
		_spacer(box, 12)
		_bars.append([name_label, value_label, bar])
	_spacer(box, 4)
	box.add_child(UiStyle.label("LACK", 13, "semibold", UiStyle.TEXT_DIM, 2))
	_spacer(box, 6)
	_paint_row = HBoxContainer.new()
	_paint_row.add_theme_constant_override("separation", 8)
	box.add_child(_paint_row)
	_spacer(box, 10)
	# Wunschkennzeichen (pro Auto), wird beim Bestätigen geprüft
	var plate_row := HBoxContainer.new()
	plate_row.add_theme_constant_override("separation", 10)
	box.add_child(plate_row)
	var plate_label := UiStyle.label("KENNZEICHEN", 13, "semibold", UiStyle.TEXT_DIM, 2)
	plate_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plate_row.add_child(plate_label)
	_plate_edit = LineEdit.new()
	_plate_edit.custom_minimum_size = Vector2(150.0, 36.0)
	_plate_edit.placeholder_text = "M-EW 2026"
	_plate_edit.max_length = 12
	_plate_edit.add_theme_font_override("font", UiStyle.font("semibold"))
	_plate_edit.add_theme_font_size_override("font_size", 16)
	_plate_edit.text_submitted.connect(_set_plate)
	_plate_edit.focus_exited.connect(func() -> void: _set_plate(_plate_edit.text))
	plate_row.add_child(_plate_edit)
	var no_plate_label := UiStyle.label("KEINS", 12, "semibold", UiStyle.TEXT_DIM, 2)
	no_plate_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	no_plate_label.tooltip_text = "Kein Kennzeichen"
	plate_row.add_child(no_plate_label)
	_no_plate_toggle = Toggle.new()
	_no_plate_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_no_plate_toggle.tooltip_text = "Kein Kennzeichen"
	_no_plate_toggle.toggled.connect(_set_no_plate)
	plate_row.add_child(_no_plate_toggle)
	_plate_hint = UiStyle.label("", 13, "regular", UiStyle.TEXT_DIM)
	_plate_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plate_row.add_child(_plate_hint)
	_spacer(box, 12)
	# HUD-Farbe und Sportauspuff in einer Zeile
	var extras := HBoxContainer.new()
	box.add_child(extras)
	var accent_box := VBoxContainer.new()
	accent_box.add_theme_constant_override("separation", 4)
	accent_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accent_box.add_child(UiStyle.label("HUD-FARBE", 13, "semibold", UiStyle.TEXT_DIM, 2))
	_accent_row = HBoxContainer.new()
	_accent_row.add_theme_constant_override("separation", 6)
	accent_box.add_child(_accent_row)
	extras.add_child(accent_box)
	var exhaust_box := VBoxContainer.new()
	exhaust_box.add_theme_constant_override("separation", 8)
	exhaust_box.add_child(UiStyle.label("SPORTAUSPUFF", 13, "semibold", UiStyle.TEXT_DIM, 2))
	_exhaust_toggle = Toggle.new()
	_exhaust_toggle.toggled.connect(func(on: bool) -> void:
		sport_exhaust = on
		if car:
			car.sport_exhaust = on)
	var toggle_row := HBoxContainer.new()
	toggle_row.alignment = BoxContainer.ALIGNMENT_END
	toggle_row.add_child(_exhaust_toggle)
	exhaust_box.add_child(toggle_row)
	extras.add_child(exhaust_box)
	_spacer(box, 14)
	box.add_child(UiStyle.label("WELT", 13, "semibold", UiStyle.TEXT_DIM, 2))
	_spacer(box, 8)
	_time_buttons = _segmented(box, TIME_NAMES, _set_time)
	_spacer(box, 8)
	_weather_buttons = _segmented(box, WEATHER_NAMES, _set_weather)
	_spacer(box, 8)
	_season_buttons = _segmented(box, Weather.SEASON_NAMES, _set_season)
	_spacer(box, 8)
	_moon_buttons = _segmented(box, ["●", "◐ Sichel", "◑ Halb", "Voll ○", "◑ Halb", "◐ Sichel"], _set_moon)
	_spacer(box, 18)
	_drive_button = Button.new()
	_drive_button.text = "Losfahren  →"
	_drive_button.custom_minimum_size = Vector2(0.0, 56.0)
	_drive_button.focus_mode = Control.FOCUS_NONE
	_drive_button.add_theme_font_override("font", UiStyle.font("semibold"))
	_drive_button.add_theme_font_size_override("font_size", 20)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		_drive_button.add_theme_color_override(state, DARK_TEXT)
	_drive_button.pressed.connect(close.bind(true))
	box.add_child(_drive_button)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(filler)
	# Unten: Credits, Sammlung, Tastenhinweise
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	box.add_child(bottom)
	bottom.add_child(_outline_button("Credits", func() -> void: _credits.visible = true))
	bottom.add_child(_outline_button("Sammlung", _show_collection))
	bottom.add_child(_outline_button("Rennen", _show_races))
	bottom.add_child(_outline_button("Prüfstand", open_dyno))
	_stats_button = _outline_button("Fahrwerte", _show_stats)
	_stats_button.visible = false
	bottom.add_child(_stats_button)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(gap)
	for hint: Array in [["Enter", "fahren", "b:0"], ["Esc", "zurück", "b:1"]]:
		var key := UiStyle.label(hint[0], 13, "semibold")
		key.add_theme_stylebox_override("normal", _key_style())
		# Mit dem Controller stehen dort A/B bzw. ✕/○ (on_input_mode_changed)
		_hint_keys.append([key, hint[0], hint[2]])
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bottom.add_child(key)
		var word := UiStyle.label(hint[1], 14, "regular", UiStyle.TEXT_DIM)
		word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bottom.add_child(word)


## Karten aller Autos (nach Marke und Baujahr), sichtbar sind nur die der gewählten Marke
func _build_cards() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	# Unten rechts (40 Punkte Rand), so breit wie der Platz rechts neben dem Panel
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = PANEL_RECT.end.x + 40.0
	row.offset_right = -40.0
	row.offset_top = -40.0 - 94.0
	row.offset_bottom = -40.0
	_root.add_child(row)
	_cards_row = row
	_cards.resize(cars.size())
	for list: Array in _brand_cars:
		for i: int in list:
			var p := cars[i]
			var card := CarCard.new()
			card.title = p.display_name.trim_prefix("BMW ")
			card.subtitle = _card_subtitle(p)
			card.available = CarModel.is_available(p)
			# So schmal wie möglich, damit alle Autos einer Marke nebeneinander passen
			card.custom_minimum_size.x = maxf(132.0, maxf(UiStyle.text_width(card.title, 18, "semibold"),
				UiStyle.text_width(card.subtitle, 14, "regular")) + 36.0)
			card.pressed.connect(_pick_car.bind(i))
			row.add_child(card)
			_cards[i] = card


## Eigene Autos: Fahrwerte ändern (Leistung, Gewicht, Antrieb, vorne/hinten tauschen), gilt nur für dieses Auto
func _show_stats() -> void:
	var p := cars[_selected]
	if p.custom_file == "" or CustomCars.instance == null:
		return
	var content: VBoxContainer = _stats_overlay.get_meta("content")
	for i in range(content.get_child_count() - 1, 0, -1):
		content.get_child(i).queue_free()
	var values: Array = CustomCars.instance.stats(p)
	content.add_child(UiStyle.label(Lang.t("Erkannt aus %s. Die Werte gelten nur für dieses Auto.") % p.custom_file.get_file(),
		15, "regular", UiStyle.TEXT_DIM))
	var apply := func() -> void:
		CustomCars.instance.set_stats(p, values[0], values[1], values[2], values[3])
		car.apply_profile(p)
		var model := car.get_node_or_null("Model") as CarModel
		if model:
			model.show_profile(p)
		_rest_wheels()
		_refresh_all()
	_stats_slider(content, "Leistung", 60.0, 900.0, 10.0, values[0], "%d PS", func(v: float) -> void:
		values[0] = roundi(v)
		apply.call())
	_stats_slider(content, "Gewicht", 700.0, 3200.0, 10.0, values[2], "%d kg", func(v: float) -> void:
		values[2] = v
		apply.call())
	content.add_child(UiStyle.label("ANTRIEB", 13, "semibold", UiStyle.TEXT_DIM, 2))
	var drives := ["heck", "front", "allrad"]
	var drive_buttons: Array[Button] = []
	drive_buttons.append_array(_segmented(content, ["Heckantrieb", "Frontantrieb", "Allrad"], func(i: int) -> void:
		values[1] = drives[i]
		_select_segment(drive_buttons, i)
		apply.call()))
	_select_segment(drive_buttons, drives.find(values[1]))
	var flip_row := HBoxContainer.new()
	var flip_label := UiStyle.label("Vorne und hinten tauschen (falls das Auto rückwärts steht)", 16, "medium")
	flip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flip_row.add_child(flip_label)
	var flip := Toggle.new()
	flip.on = values[3]
	flip.toggled.connect(func(on: bool) -> void:
		values[3] = on
		apply.call())
	flip_row.add_child(flip)
	content.add_child(flip_row)
	_stats_overlay.visible = true


func _stats_slider(parent: Control, title: String, low: float, high: float, step: float, value: float, format: String,
		on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var label := UiStyle.label(title, 16, "medium")
	label.custom_minimum_size.x = 160.0
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var shown := UiStyle.label(Lang.t(format) % roundi(value), 16, "semibold")
	shown.custom_minimum_size.x = 100.0
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(shown)
	# Erst beim Loslassen übernehmen (das Auto wird dabei neu aufgebaut)
	slider.value_changed.connect(func(v: float) -> void: shown.text = Lang.t(format) % roundi(v))
	slider.drag_ended.connect(func(_changed: bool) -> void: on_change.call(slider.value))
	parent.add_child(row)


## Zweite Zeile einer Karte: Baujahr und Leistung (eigene Autos: nur die Leistung)
func _card_subtitle(p: CarProfile) -> String:
	if p.custom_file != "":
		return Lang.t("%d PS") % p.power_ps
	return Lang.t("%d · %d PS") % [p.year, p.power_ps]


## Reiter für die Marken oben rechts (Glas), daneben der Tastenhinweis ↑ ↓
func _build_brand_tabs() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.anchor_right = 1.0
	row.offset_left = PANEL_RECT.end.x + 40.0
	row.offset_right = -40.0
	row.offset_top = PANEL_RECT.position.y
	row.visible = _brands.size() > 1
	_root.add_child(row)
	_brand_row = row
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(bar)
	var glass := GlassPanel.new()
	glass.radius = 18.0
	bar.add_child(glass)
	var margin := MarginContainer.new()
	for side: String in ["left", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 5)
	margin.add_theme_constant_override("margin_right", 12)
	bar.add_child(margin)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	margin.add_child(tabs)
	for i in _brands.size():
		var button := Button.new()
		button.text = _brands[i]
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 17)
		button.custom_minimum_size = Vector2(UiStyle.text_width(_brands[i], 17, "semibold") + 44.0, 42.0)
		button.pressed.connect(_pick_brand.bind(i))
		# Von dieser Marke ist kein Modell da: Reiter blass
		var any_model := false
		for index: int in _brand_cars[i]:
			any_model = any_model or CarModel.is_available(cars[index])
		if not any_model:
			button.modulate.a = 0.4
		tabs.add_child(button)
		_brand_tabs.append(button)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(6.0, 0.0)
	tabs.add_child(gap)
	var key := UiStyle.label("↑ ↓", 13, "semibold")
	key.add_theme_stylebox_override("normal", _key_style())
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tabs.add_child(key)
	_hint_keys.append([key, "↑ ↓", "dpad"])
	_select_segment(_brand_tabs, -1)


## Umschalter mit mehreren Feldern nebeneinander; gibt die Knöpfe zurück
func _segmented(parent: Control, names: Array, on_pick: Callable) -> Array[Button]:
	var holder := PanelContainer.new()
	var style := UiStyle.box(Color(1, 1, 1, 0.06), 13)
	style.set_content_margin_all(4)
	holder.add_theme_stylebox_override("panel", style)
	parent.add_child(holder)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	holder.add_child(row)
	var buttons: Array[Button] = []
	for i in names.size():
		var button := Button.new()
		button.text = names[i]
		button.custom_minimum_size = Vector2(0.0, 38.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Alle gleich breit; zu lange Texte (z. B. auf Englisch) enden mit „…“, statt die Zeile zu verbreitern
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 15)
		button.pressed.connect(on_pick.bind(i))
		row.add_child(button)
		buttons.append(button)
	_select_segment(buttons, -1)
	return buttons


func _outline_button(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0.0, 42.0)
	button.add_theme_font_override("font", UiStyle.font("medium"))
	button.add_theme_font_size_override("font_size", 15)
	var normal := UiStyle.box(Color(0, 0, 0, 0), 12, Color(1, 1, 1, 0.22), 1)
	normal.set_content_margin_all(14)
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.08)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_color_override("font_color", UiStyle.TEXT)
	button.pressed.connect(on_press)
	return button


func _key_style() -> StyleBoxFlat:
	var style := UiStyle.box(Color(1, 1, 1, 0.06), 6, Color(1, 1, 1, 0.3), 1)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 2
	style.content_margin_bottom = 3
	return style


func _spacer(parent: Control, height: float) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, height)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)


## Prüfstand öffnen: die Garage blendet sich aus und kommt nach „Zurück“ wieder
func open_dyno() -> void:
	if dyno == null or dyno.is_open:
		return
	visible = false
	dyno.open()
	await dyno.closed
	visible = true
	_refresh_all()


## Statistik der Lichthupe-Rennen (Race)
func _show_races() -> void:
	var stats := Race.statistics()
	Toasts.post(get_tree(), "check", Lang.t("Rennen: %d gewonnen, %d verloren") % [stats[0], stats[1]],
		(Lang.t("%d abgebrochen · zuletzt %s") % [stats[2], stats[3]]) if stats[3] != "" else "Noch kein Rennen gefahren")


func _show_collection(page: int = -1) -> void:
	if page >= 0:
		_collection_page = page
	for i in _collection_tabs.size():
		_collection_tabs[i].modulate = Color.WHITE if i == _collection_page else Color(1, 1, 1, 0.5)
	if _collection_page == 0 and exploration:
		exploration.fill_places(collection_list)
	elif viewpoints:
		viewpoints.fill_collection(collection_list)
	_collection.visible = true


## Glas-Fenster in der Mitte (Credits, Sammlung) mit Titel und „Schließen“.
## Der Inhalt kommt in die VBox aus get_meta("content").
func _build_overlay(title: String) -> Control:
	var overlay := Control.new()
	overlay.size = Vector2(920.0, 600.0)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var glass := GlassPanel.new()
	glass.radius = 28.0
	glass.tint = Color(UiStyle.GLASS, 0.82)
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(glass)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	overlay.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	margin.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var title_label := UiStyle.label(title, 26, "extrabold")
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	header.add_child(_outline_button("Schließen", func() -> void: overlay.visible = false))
	overlay.set_meta("content", box)
	overlay.visible = false
	add_child(overlay)
	return overlay


func _on_background_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse and mouse.button_index == MOUSE_BUTTON_LEFT:
		_dragging = mouse.pressed
	var motion := event as InputEventMouseMotion
	if motion and _dragging:
		_orbit_angle -= motion.relative.x * 0.008
