class_name SeedPicker
extends Control
## Zahl für den Welt-Seed (Pausemenü > Neue Welt): zehn Ziffern in Kästchen. Tastatur: Ziffern tippen (die Stelle
## rückt weiter), Rücktaste löscht, ←/→ wählt die Stelle, ↑/↓ ändert sie. Controller: Steuerkreuz genauso (links an
## der ersten bzw. rechts an der letzten Stelle geht der Fokus weiter). Maus: auf eine Stelle klicken, Mausrad ändert.
## Höchstens 2 147 483 647 (größere Zahlen werden darauf begrenzt).

signal changed(value: int)

const DIGITS: int = 10
const MAX_VALUE: int = 2147483647
const BOX := Vector2(34.0, 52.0)
const GAP: float = 6.0

var value: int = 1337:
	set(new_value):
		value = clampi(new_value, 0, MAX_VALUE)
		queue_redraw()
var _cursor: int = DIGITS - 1


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(DIGITS * BOX.x + (DIGITS - 1) * GAP, BOX.y)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _digits() -> PackedInt32Array:
	var result := PackedInt32Array()
	result.resize(DIGITS)
	var rest := value
	for i in range(DIGITS - 1, -1, -1):
		result[i] = rest % 10
		rest /= 10
	return result


func _set_digits(digits: PackedInt32Array) -> void:
	var total := 0
	for d in digits:
		total = total * 10 + d
	value = mini(total, MAX_VALUE)
	changed.emit(value)


func _change(step: int) -> void:
	var digits := _digits()
	digits[_cursor] = posmod(digits[_cursor] + step, 10)
	_set_digits(digits)


func _gui_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed:
		if key.unicode >= 48 and key.unicode <= 57:
			var digits := _digits()
			digits[_cursor] = key.unicode - 48
			_set_digits(digits)
			_cursor = mini(_cursor + 1, DIGITS - 1)
			queue_redraw()
			accept_event()
			return
		if key.keycode == KEY_BACKSPACE or key.keycode == KEY_DELETE:
			var digits := _digits()
			digits[_cursor] = 0
			_set_digits(digits)
			_cursor = maxi(_cursor - 1, 0)
			queue_redraw()
			accept_event()
			return
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_change(1 if event.is_action_pressed("ui_up") else -1)
		accept_event()
	elif event.is_action_pressed("ui_left") and _cursor > 0:
		_cursor -= 1
		queue_redraw()
		accept_event()
	elif event.is_action_pressed("ui_right") and _cursor < DIGITS - 1:
		_cursor += 1
		queue_redraw()
		accept_event()
	var mouse := event as InputEventMouseButton
	if mouse and mouse.pressed:
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			_cursor = clampi(floori(mouse.position.x / (BOX.x + GAP)), 0, DIGITS - 1)
			grab_focus()
			queue_redraw()
			accept_event()
		elif mouse.button_index == MOUSE_BUTTON_WHEEL_UP or mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cursor = clampi(floori(mouse.position.x / (BOX.x + GAP)), 0, DIGITS - 1)
			_change(1 if mouse.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			accept_event()


func _draw() -> void:
	var digits := _digits()
	# Führende Nullen blass
	var leading := true
	for i in DIGITS:
		var rect := Rect2(Vector2(i * (BOX.x + GAP), 0.0), BOX)
		var active := has_focus() and i == _cursor
		UiStyle.draw_box(self, rect, Color(1, 1, 1, 0.16 if active else 0.07), 10,
			UiStyle.accent if active else Color(1, 1, 1, 0.1), 2 if active else 1)
		if digits[i] != 0 or i == DIGITS - 1:
			leading = false
		var color := UiStyle.TEXT_FAINT if leading else UiStyle.TEXT
		UiStyle.draw_text(self, str(digits[i]), rect.position + Vector2(BOX.x * 0.5, BOX.y * 0.68), 26, "semibold", color, 0.5)
