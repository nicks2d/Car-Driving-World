class_name Controller
extends Node
## Controller (Xbox, PlayStation, Switch Pro, was Godot erkennt): Standardbelegung, wer zuletzt bedient hat
## (Tastatur/Maus oder Controller), Namen und Symbole der Knöpfe für Tastenhilfe und Tipps, Vibration.
##
## Standardbelegung (Godot zählt die Knöpfe nach Lage: unten = A/Kreuz, rechts = B/Kreis, links = X/Quadrat,
## oben = Y/Dreieck):
##   Lenken linker Stick (analog), Gas R2/RT, Bremse L2/LT (analog), Kamera umsehen rechter Stick,
##   A Handbremse, B Zurückspulen (halten), X Kamera wechseln, Y Auto aufrichten,
##   LB/RB Blinker, L3 Hupe, R3 Lichthupe, Steuerkreuz ↑ Licht, ↓ Tempomat, ← → Wunschtempo,
##   View/Share Karte, Menu/Options Pausemenü.
## In den Menüs: Steuerkreuz/Stick bewegen, A wählen, B zurück, LB/RB wechseln Reiter.
## Belegung änderbar: Einstellungen > Steuerung (gespeichert in [controller], siehe GameSettings).

## Standardbelegung: Aktion -> "b:KNOPF" oder "a:ACHSE:+/-"
const DEFAULT_PAD := {
	"accelerate": "a:5:+", "brake": "a:4:+", "steer_left": "a:0:-", "steer_right": "a:0:+",
	"handbrake": "b:0", "rewind": "b:1", "cycle_camera": "b:2", "reset_car": "b:3",
	"blink_left": "b:9", "blink_right": "b:10", "horn": "b:7", "flash_lights": "b:8",
	"toggle_lights": "b:11", "cruise_toggle": "b:12", "cruise_slower": "b:13", "cruise_faster": "b:14",
	"toggle_map": "b:4",
}
## Eigene Aktionen nur für den Controller (nicht umbelegbar): Pausemenü (auch Esc) und Umsehen
const EXTRA_ACTIONS := {
	"pause_menu": ["b:6"], "look_left": ["a:2:-"], "look_right": ["a:2:+"], "look_up": ["a:3:-"],
	"look_down": ["a:3:+"],
}

## Hat zuletzt ein Controller bedient? (Tastenhilfe zeigt dann Controller-Symbole)
static var using_pad: bool = false
## Gerät, das zuletzt bedient hat (für Name und Vibration)
static var device: int = 0
## Vibration erlaubt? (Einstellungen > Steuerung)
static var vibration_enabled: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Esc öffnet weiter das Pausemenü, Menu/Options am Controller ebenso
	for action: String in EXTRA_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for spec: String in EXTRA_ACTIONS[action]:
			InputMap.action_add_event(action, event_from_spec(spec))
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	InputMap.action_add_event("pause_menu", esc)
	# Menüs: A bestätigt, B geht zurück (Godot 4 legt dafür von Haus aus keinen Controller-Knopf an)
	InputMap.action_add_event("ui_accept", event_from_spec("b:0"))
	InputMap.action_add_event("ui_cancel", event_from_spec("b:1"))


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_set_pad(true, event.device)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		_set_pad(true, event.device)
	elif (event is InputEventKey and event.pressed) or event is InputEventMouseButton:
		_set_pad(false, device)
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 8.0:
		_set_pad(false, device)


func _set_pad(on: bool, from_device: int) -> void:
	device = from_device
	if on != using_pad:
		using_pad = on
		UiStyle.show_focus(on)
		# Tastenhilfe, Menüs usw. zeichnen neu (Symbole wechseln)
		get_tree().call_group("input_mode", "on_input_mode_changed")


# ---------------------------------------------------------------------------
# Belegung
# ---------------------------------------------------------------------------

## "b:0" -> Knopf 0, "a:5:+" -> Achse 5 in positiver Richtung
static func event_from_spec(spec: String) -> InputEvent:
	var parts := spec.split(":")
	if parts[0] == "b":
		var button := InputEventJoypadButton.new()
		button.button_index = int(parts[1]) as JoyButton
		button.device = -1
		return button
	var motion := InputEventJoypadMotion.new()
	motion.axis = int(parts[1]) as JoyAxis
	motion.axis_value = -1.0 if parts.size() > 2 and parts[2] == "-" else 1.0
	motion.device = -1
	return motion


## Umgekehrt: Ereignis als "b:N" bzw. "a:N:+" ("" = kein Controller-Ereignis)
static func spec_from_event(event: InputEvent) -> String:
	if event is InputEventJoypadButton:
		return "b:%d" % (event as InputEventJoypadButton).button_index
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		return "a:%d:%s" % [motion.axis, "+" if motion.axis_value > 0.0 else "-"]
	return ""


## Controller-Belegung einer Aktion ("" = keine)
static func spec_of(action: String) -> String:
	if not InputMap.has_action(action):
		return ""
	for event in InputMap.action_get_events(action):
		var spec := spec_from_event(event)
		if spec != "":
			return spec
	return ""


## Aktion am Controller neu belegen (alte Controller-Ereignisse der Aktion weg, Tastatur bleibt)
static func bind(action: String, spec: String) -> void:
	if not InputMap.has_action(action):
		return
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			InputMap.action_erase_event(action, event)
	if spec != "":
		InputMap.action_add_event(action, event_from_spec(spec))


# ---------------------------------------------------------------------------
# Namen und Symbole
# ---------------------------------------------------------------------------

## Art des Controllers: "xbox", "ps" oder "nintendo" (nach dem Namen, den das System meldet)
static func pad_type() -> String:
	var joy_name := Input.get_joy_name(device).to_lower()
	if joy_name.contains("ps") or joy_name.contains("dualsense") or joy_name.contains("dualshock") \
			or joy_name.contains("playstation") or joy_name.contains("wireless controller"):
		return "ps"
	if joy_name.contains("nintendo") or joy_name.contains("pro controller") or joy_name.contains("switch") \
			or joy_name.contains("joy-con"):
		return "nintendo"
	return "xbox"


## Beschriftung eines Knopfs bzw. einer Achse ("A", "✕", "LB", "R2", "L-Stick ←" …)
static func label(spec: String) -> String:
	if spec == "":
		return "—"
	var parts := spec.split(":")
	var type := pad_type()
	if parts[0] == "a":
		var axis := int(parts[1])
		var positive := parts.size() > 2 and parts[2] == "+"
		match axis:
			JOY_AXIS_LEFT_X:
				return "L ▶" if positive else "L ◀"
			JOY_AXIS_LEFT_Y:
				return "L ▼" if positive else "L ▲"
			JOY_AXIS_RIGHT_X:
				return "R ▶" if positive else "R ◀"
			JOY_AXIS_RIGHT_Y:
				return "R ▼" if positive else "R ▲"
			JOY_AXIS_TRIGGER_LEFT:
				return {"ps": "L2", "nintendo": "ZL"}.get(type, "LT")
			JOY_AXIS_TRIGGER_RIGHT:
				return {"ps": "R2", "nintendo": "ZR"}.get(type, "RT")
		return Lang.t("Achse %d") % axis
	var button := int(parts[1])
	var faces := {"xbox": ["A", "B", "X", "Y"], "ps": ["✕", "○", "□", "△"], "nintendo": ["B", "A", "Y", "X"]}
	if button <= JOY_BUTTON_Y:
		return faces[type][button]
	match button:
		JOY_BUTTON_BACK:
			return {"ps": "Share", "nintendo": "−"}.get(type, "View")
		JOY_BUTTON_START:
			return {"ps": "Options", "nintendo": "+"}.get(type, "Menu")
		JOY_BUTTON_LEFT_STICK:
			return "L3"
		JOY_BUTTON_RIGHT_STICK:
			return "R3"
		JOY_BUTTON_LEFT_SHOULDER:
			return {"ps": "L1", "nintendo": "L"}.get(type, "LB")
		JOY_BUTTON_RIGHT_SHOULDER:
			return {"ps": "R1", "nintendo": "R"}.get(type, "RB")
		JOY_BUTTON_DPAD_UP:
			return "✚ ▲"
		JOY_BUTTON_DPAD_DOWN:
			return "✚ ▼"
		JOY_BUTTON_DPAD_LEFT:
			return "✚ ◀"
		JOY_BUTTON_DPAD_RIGHT:
			return "✚ ▶"
	return Lang.t("Knopf %d") % button


## Farbe der Gesichtstasten (Xbox: A grün, B rot, X blau, Y gelb; sonst neutral)
static func face_color(spec: String) -> Color:
	var parts := spec.split(":")
	if parts[0] != "b" or int(parts[1]) > JOY_BUTTON_Y or pad_type() != "xbox":
		return Color(1, 1, 1, 0.08)
	return [Color("#2F9E5B"), Color("#E5484D"), Color("#3D8BFF"), Color("#E8B931")][int(parts[1])]


## Beschriftung für eine Aktion, passend zum letzten Eingabegerät (Taste oder Controller-Knopf)
static func action_label(action: String) -> String:
	if using_pad:
		var spec := spec_of(action)
		if spec != "":
			return label(spec)
	return GameSettings.action_key(action)


# ---------------------------------------------------------------------------
# Vibration
# ---------------------------------------------------------------------------

## Vibrieren (weak = hoher, feiner Motor, strong = tiefer, kräftiger Motor, je 0–1)
static func rumble(weak: float, strong: float, seconds: float) -> void:
	if not vibration_enabled or Input.get_connected_joypads().is_empty():
		return
	Input.start_joy_vibration(device, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds)
