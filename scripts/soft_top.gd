class_name SoftTop
extends Node
## Stoffverdeck der Cabrios (CarProfile.soft_top_parts, z. B. 718 Boxster): Die Taste „Verdeck“ (C, Einstellungen >
## Steuerung) klappt es in open_seconds nach hinten weg bzw. wieder zu; CarModel bewegt dabei die Teile. Wie im
## echten Auto nur im Stand oder langsam (bis max_kmh). Offen (Car.roof_open 0–1) hört man innen mehr Motor und
## Wind (EngineSound, OpenWindows), und Regen und Schnee fallen ins Auto (Precipitation blendet Tropfen und Flocken
## dicht an der Kamera nicht mehr aus). Autos ohne Verdeck: die Taste meldet das kurz.

@export var car: Car
## So lange braucht das Verdeck (Sekunden), bis zu diesem Tempo lässt es sich bewegen (km/h)
@export var open_seconds: float = 2.5
@export var max_kmh: float = 50.0

var open: bool = false
var _weather: Weather


func _process(delta: float) -> void:
	if car == null or car.profile == null:
		return
	var has_top := not car.profile.soft_top_parts.is_empty()
	if car.throttle_enabled and not get_tree().paused and Input.is_action_just_pressed("toggle_roof"):
		if not has_top:
			Toasts.post(get_tree(), "warning", "Kein Stoffverdeck", "Nur Cabrios wie der Boxster haben eins")
		elif car.linear_velocity.length() * 3.6 > max_kmh:
			Toasts.post(get_tree(), "warning", "Verdeck nur langsam",
				Lang.t("Unter %d km/h öffnen oder schließen") % roundi(max_kmh))
		else:
			open = not open
	if not has_top:
		open = false
	car.roof_open = move_toward(car.roof_open, 1.0 if open else 0.0, delta / open_seconds)
	var model := car.get_node_or_null("Model") as CarModel
	if model:
		model.set_roof(car.roof_open)
	# Regen und Schnee fallen ins offene Auto (nur zu sehen, wenn man drin sitzt)
	if _weather == null:
		_weather = get_tree().get_first_node_in_group("weather") as Weather
	if _weather and _weather.precipitation:
		_weather.precipitation.open_roof = car.roof_open if model and model.cockpit_view_active() else 0.0
