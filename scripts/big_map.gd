class_name BigMap
extends CanvasLayer
## Große Karte (Taste M). Das Spiel pausiert, solange sie offen ist.
## Mausrad = zoomen (um den Mauszeiger), linke Maustaste ziehen = verschieben,
## Linksklick = Ziel setzen, Rechtsklick = Ziel löschen, M oder Esc = schließen.
## Rechts: Routenvorschläge (RoutePlanner) ab der Position des Autos; Maus darüber bzw. Controller-Fokus zeigt die
## Strecke als Linie, Klick (A) startet die Tour im Navi. Controller: Y springt in die Liste.

@export var car: Car
@export var roads: RoadNetwork
@export var navigation: Navigation
@export var tiles: MapTiles
@export var viewpoints: Viewpoints
@export var exploration: Exploration
@export var planner: RoutePlanner
## Start-Maßstab und Grenzen (Meter pro Pixel)
@export var start_meters_per_pixel: float = 6.0
@export var min_meters_per_pixel: float = 1.0
@export var max_meters_per_pixel: float = 48.0

var is_open: bool = false
var _map: MapView
var _info: Label
var _dragging: bool = false
var _drag_distance: float = 0.0
var _routes_box: VBoxContainer
var _routes_status: Label
var _route_buttons: Array[Button] = []
var _planned_at := Vector3(INF, 0.0, INF)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15
	var catcher := Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.gui_input.connect(_on_map_input)
	add_child(catcher)
	_map = MapView.new()
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.car = car
	_map.roads = roads
	_map.tiles = tiles
	_map.viewpoints = viewpoints
	_map.exploration = exploration
	_map.show_unknown = true
	if navigation:
		_map.set_navigation(navigation)
	catcher.add_child(_map)
	# Hinweise unten in einer Glas-Leiste
	var bar := GlassPanel.new()
	bar.radius = 20.0
	bar.size = Vector2(1100.0, 76.0)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 40)
	add_child(bar)
	_build_routes_panel()
	_info = UiStyle.label("", 15, "medium", UiStyle.TEXT)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_info.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.add_child(_info)
	visible = false


func open() -> void:
	is_open = true
	UiFade.set_shown(self, true)
	get_tree().paused = true
	_map.center = Vector2(car.global_position.x, car.global_position.z)
	_map.meters_per_pixel = start_meters_per_pixel
	_map.preview = PackedVector3Array()
	# Vorschläge neu, wenn das Auto ein Stück weiter ist
	if planner and Vector2(car.global_position.x - _planned_at.x, car.global_position.z - _planned_at.z).length() > 600.0:
		_planned_at = car.global_position
		planner.request()
		_show_routes()


func close() -> void:
	is_open = false
	UiFade.set_shown(self, false)
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_map"):
		if is_open:
			close()
		elif not get_tree().paused:
			open()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif is_open and event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		# Controller: A setzt das Ziel unter dem Fadenkreuz in der Mitte, X löscht es
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A:
				var p := _map.center
				navigation.set_target(Vector3(p.x, 0.0, p.y))
				get_viewport().set_input_as_handled()
			JOY_BUTTON_X:
				navigation.clear_target()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_Y:
				if not _route_buttons.is_empty():
					_route_buttons[0].grab_focus()
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open:
		return
	_map.queue_redraw()
	# Controller: linker Stick verschiebt (schneller, je weiter herausgezoomt), Abzüge zoomen
	var pad := Input.get_connected_joypads()
	if not pad.is_empty():
		var stick := Vector2(Input.get_joy_axis(Controller.device, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(Controller.device, JOY_AXIS_LEFT_Y))
		if stick.length() > 0.15:
			_map.center += stick * 900.0 * delta * _map.meters_per_pixel
		var zoom := Input.get_joy_axis(Controller.device, JOY_AXIS_TRIGGER_LEFT) \
			- Input.get_joy_axis(Controller.device, JOY_AXIS_TRIGGER_RIGHT)
		if absf(zoom) > 0.1:
			_zoom_at(_map.size * 0.5, pow(2.0, zoom * delta * 1.5))
	_map.show_crosshair = Controller.using_pad
	var text := Lang.t("Linksklick Ziel setzen  ·  Rechtsklick Ziel löschen  ·  Mausrad zoomen  ·  Ziehen verschiebt  ·  M schließen")
	if Controller.using_pad:
		text = Lang.t("Stick verschiebt  ·  LT/RT zoomen  ·  A Ziel setzen  ·  X Ziel löschen  ·  Y Routen  ·  B schließen")
	if navigation.has_target and not navigation.route_points.is_empty():
		text = Lang.t("Ziel: %s · ca. %d min      ") % [Navigation.format_distance(navigation.remaining_distance()),
			maxi(roundi(navigation.remaining_minutes()), 1)] + text
	text += "\n" + Lang.t("Gestrichelt: noch nicht berechnete Verbindungen und Tunnel")
	if exploration and exploration.enabled:
		text += "  ·  " + Lang.t("Im Nebel: noch nicht entdeckt")
	_info.text = text


func _on_map_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse:
		if mouse.button_index == MOUSE_BUTTON_WHEEL_UP or mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mouse.pressed:
				_zoom_at(mouse.position, 0.85 if mouse.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.85)
		elif mouse.button_index == MOUSE_BUTTON_LEFT:
			if mouse.pressed:
				_dragging = true
				_drag_distance = 0.0
			else:
				_dragging = false
				# Kaum bewegt: das war ein Klick, kein Verschieben
				if _drag_distance < 5.0:
					var p := _map.screen_to_world(mouse.position)
					navigation.set_target(Vector3(p.x, 0.0, p.y))
		elif mouse.button_index == MOUSE_BUTTON_RIGHT and mouse.pressed:
			navigation.clear_target()
	var motion := event as InputEventMouseMotion
	if motion and _dragging:
		_drag_distance += motion.relative.length()
		_map.center -= motion.relative * _map.meters_per_pixel


# ---------------------------------------------------------------------------
# Routenvorschläge
# ---------------------------------------------------------------------------

func _build_routes_panel() -> void:
	var panel := GlassPanel.new()
	panel.radius = 20.0
	panel.size = Vector2(400.0, 560.0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 30)
	add_child(panel)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	column.add_child(UiStyle.label("ROUTENVORSCHLÄGE", 13, "semibold", UiStyle.TEXT_DIM))
	_routes_status = UiStyle.label("", 14, "regular", UiStyle.TEXT_DIM)
	_routes_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_routes_status)
	_routes_box = VBoxContainer.new()
	_routes_box.add_theme_constant_override("separation", 8)
	column.add_child(_routes_box)
	if planner:
		planner.finished.connect(_show_routes)


func _show_routes() -> void:
	for button in _route_buttons:
		button.queue_free()
	_route_buttons.clear()
	if planner == null:
		return
	if planner.busy:
		_routes_status.text = Lang.t("Werden berechnet …")
		return
	if planner.suggestions.is_empty():
		_routes_status.text = Lang.t("Hier gibt es gerade keine passenden Routen.")
		return
	_routes_status.text = Lang.t("Ab deiner Position · Maus darüber zeigt die Strecke")
	for tour: Dictionary in planner.suggestions:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_ALL
		button.theme = UiStyle.menu_theme()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(364.0, 0.0)
		button.add_theme_stylebox_override("normal", UiStyle.box(Color(1, 1, 1, 0.07), 14))
		button.add_theme_stylebox_override("hover", UiStyle.box(Color(1, 1, 1, 0.16), 14))
		button.add_theme_stylebox_override("pressed", UiStyle.box(Color(1, 1, 1, 0.22), 14))
		button.add_theme_stylebox_override("focus", UiStyle.box(Color(1, 1, 1, 0.16), 14, Color(1, 1, 1, 0.9), 2))
		button.add_theme_font_override("font", UiStyle.font("medium"))
		button.add_theme_font_size_override("font_size", 14)
		var kind := Lang.t("Rundkurs") if tour["loop"] else Lang.t("Strecke")
		button.text = "%s\n%s · %s · %s\n%s" % [Lang.t(tour["title"]), kind,
			Navigation.format_distance(tour["length"]), Lang.t("ca. %d min") % maxi(roundi(tour["minutes"]), 1),
			RoutePlanner.summary(tour)]
		button.mouse_entered.connect(func() -> void: _map.preview = tour["points"])
		button.focus_entered.connect(func() -> void:
			_map.preview = tour["points"]
			var middle := (tour["points"] as PackedVector3Array)[0]
			_map.center = Vector2(middle.x, middle.z))
		button.pressed.connect(func() -> void:
			navigation.start_tour(tour)
			_map.preview = PackedVector3Array()
			close())
		_routes_box.add_child(button)
		_route_buttons.append(button)


## Für Fotos (--tour=N --map): Vorschau eines Vorschlags zeigen und seinen Knopf hervorheben
func preview_tour(tour: Dictionary) -> void:
	_show_routes()
	_map.preview = tour["points"]
	var index := planner.suggestions.find(tour)
	if index >= 0 and index < _route_buttons.size():
		_route_buttons[index].grab_focus()
	var box := AABB(tour["points"][0], Vector3.ZERO)
	for p: Vector3 in tour["points"]:
		box = box.expand(p)
	_map.center = Vector2(box.get_center().x, box.get_center().z)
	_map.meters_per_pixel = clampf(maxf(box.size.x, box.size.z) / 560.0, min_meters_per_pixel, max_meters_per_pixel)


## Zoomen, ohne dass sich der Punkt unter der Maus bewegt
func _zoom_at(screen_position: Vector2, factor: float) -> void:
	var before := _map.screen_to_world(screen_position)
	_map.meters_per_pixel = clampf(_map.meters_per_pixel * factor, min_meters_per_pixel, max_meters_per_pixel)
	var after := _map.screen_to_world(screen_position)
	_map.center += before - after
