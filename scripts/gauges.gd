class_name Gauges
extends RefCounted
## Kombiinstrument im Stil des Autos (Cockpit- und Ego-Sicht, breites Display; das HUD zeigt immer den Glas-Tacho,
## Speedometer). Stile (CarProfile.gauge_style, leer = nach Baujahr):
##   retro           runde Analoguhren, schwarz, orange beleuchtete Ziffern, orange Zeiger (BMW E30)
##   analog          schwarze Rundinstrumente, weiße Ziffern, rot-orange Zeiger, orange Anzeige in der Mitte,
##                   Vorwarn-Felder vor dem roten Bereich (BMW M der 2000er/2010er: M3 GTS, M2)
##   analog_display  wie analog, in der Mitte ein kleines Farbdisplay (BMW M5 F90)
##   digital         volldigital mit eckigen Balken, Farbverlauf Blau–Violett–Rot (BMW ab 2020: M5 G90, M4 CSL)
##   amg_2009        Chromringe, anthrazit, weiße Ziffern, rote Zeiger (Mercedes-AMG um 2009, SL 65)
##   amg_2013        wie amg_2009 mit rotem Zierring und Farbdisplay (Mercedes-AMG um 2013, C 63)
##   porsche         großer Drehzahlmesser in der Mitte, links und rechts ein Display (Tempo, Gang) (911, Boxster)
##   e46             zwei schwarze Rundinstrumente mit rot-orangem Licht, Vorwarnfelder (BMW M3 E46)
## Daten als Dictionary: speed (in der Anzeige-Einheit), unit, max_speed, rpm, max_rpm, red_rpm, gear (Text),
## night (Nacht: Beleuchtung an).

const START: float = PI * 0.75
const SWEEP: float = PI * 1.5
const STYLES: Array[String] = ["retro", "analog", "analog_display", "digital", "amg_2009", "amg_2013", "porsche", "e46"]

const ORANGE := Color("#FFA23C")
const LCD_ORANGE := Color("#FF7A2E")
const M_BLUE := Color("#3C9BFF")
const M_VIOLET := Color("#6E4BFF")
const M_RED := Color("#FF3B30")
const AMG_RED := Color("#D7192A")
const CHROME := Color("#C9CED6")

## Tempo in Meilen (Einstellungen > Spiel > Tempo-Anzeige; setzt der HUD-Tacho, das Kombiinstrument liest es)
static var use_mph: bool = false


## Stil eines Autos: aus dem Profil, sonst nach Baujahr (eigene Autos ohne Baujahr: analog mit Display)
static func style_for(profile: CarProfile) -> String:
	if profile == null:
		return "analog"
	if profile.gauge_style in STYLES:
		return profile.gauge_style
	var year := profile.year
	if year <= 0 or year >= 9000:
		return "analog_display"
	if year < 1995:
		return "retro"
	if year < 2016:
		return "analog"
	if year < 2020:
		return "analog_display"
	return "digital"


# ---------------------------------------------------------------------------
# Kombiinstrument (breites Display, area = Größe in Pixeln)
# ---------------------------------------------------------------------------

static func draw_cluster(c: CanvasItem, area: Vector2, style: String, d: Dictionary) -> void:
	var background := Color(0.012, 0.015, 0.02)
	if style == "retro":
		background = Color(0.02, 0.02, 0.02)
	elif style.begins_with("amg"):
		background = Color(0.035, 0.036, 0.04)
	elif style == "porsche" or style == "e46":
		background = Color(0.008, 0.008, 0.01)
	c.draw_rect(Rect2(Vector2.ZERO, area), background)
	var radius := area.y * 0.4
	var left := Vector2(area.x * 0.2, area.y * 0.54)
	var right := Vector2(area.x * 0.8, area.y * 0.54)
	var middle := area.x * 0.5
	match style:
		"retro":
			var p := _palette("retro")
			p["label_size"] = 11
			p["label_offset"] = 22.0
			_dial(c, left, radius, d["speed"], d["max_speed"], _minor(d), _major(d), 1.0, 0.0, p)
			_rpm_dial(c, right, radius, d, p)
			_text(c, d["gear"], Vector2(middle, area.y * 0.5), 40, "semibold", ORANGE)
			# Kilometerzähler wie damals: weiße Ziffern auf schwarzem Kästchen
			var odo := Rect2(middle - 44.0, area.y * 0.66, 88.0, 22.0)
			c.draw_rect(odo, Color(0.07, 0.07, 0.07))
			c.draw_rect(odo, Color(ORANGE, 0.4), false, 1.0)
			_text(c, "184 312", Vector2(middle, area.y * 0.66 + 16.0), 14, "medium", Color(0.95, 0.92, 0.85))
		"analog", "analog_display":
			var p := _palette(style)
			p["label_size"] = 11
			p["label_offset"] = 22.0
			_dial(c, left, radius, d["speed"], d["max_speed"], _minor(d), _major(d) * 2.0, 1.0, 0.0, p)
			_rpm_dial(c, right, radius, d, p)
			_warning_fields(c, right, radius + 8.0, d)
			var box := Rect2(middle - 58.0, area.y * 0.24, 116.0, area.y * 0.56)
			if style == "analog":
				_lcd(c, box, d, LCD_ORANGE)
			else:
				_tft(c, box, d)
		"digital":
			_angular_bar(c, left, radius + 8.0, d["speed"] / d["max_speed"], 0.0, 9.0, false, d)
			_angular_bar(c, right, radius + 8.0, d["rpm"] / d["max_rpm"], d["red_rpm"] / d["max_rpm"], 9.0, true, d)
			_text(c, str(roundi(d["speed"])), left + Vector2(0.0, 14.0), 40, "extrabold", Color.WHITE)
			_text(c, d["unit"], left + Vector2(0.0, 32.0), 12, "medium", Color(1, 1, 1, 0.6))
			_text(c, "%.1f" % (d["rpm"] / 1000.0), right + Vector2(0.0, 14.0), 30, "semibold", Color.WHITE)
			_hex_box(c, Vector2(middle, area.y * 0.5), d["gear"], M_BLUE, 1.4)
			_m_stripes(c, Vector2(middle, area.y * 0.82), 1.2)
		"amg_2009", "amg_2013":
			var p := _palette(style)
			p["label_size"] = 11
			p["label_offset"] = 22.0
			_dial(c, left, radius, d["speed"], d["max_speed"], _minor(d), _major(d) * 2.0, 1.0, 0.0, p)
			_rpm_dial(c, right, radius, d, p)
			var box := Rect2(middle - 52.0, area.y * 0.26, 104.0, area.y * 0.52)
			if style == "amg_2013":
				_tft(c, box, d)
			else:
				c.draw_rect(box, Color(0.01, 0.01, 0.012))
				c.draw_rect(box, Color(1, 1, 1, 0.12), false, 1.0)
				_text(c, d["gear"], Vector2(middle, box.position.y + box.size.y * 0.55), 34, "semibold", Color.WHITE)
				_text(c, "%d %s" % [roundi(d["speed"]), d["unit"]], Vector2(middle, box.end.y - 8.0), 13, "medium",
					Color(1, 1, 1, 0.7))
			_text(c, "AMG", Vector2(middle, area.y * 0.18), 14, "extrabold", AMG_RED if style == "amg_2013" else Color(1, 1, 1, 0.5))
		"porsche":
			# Großer Drehzahlmesser in der Mitte (Zahlen in Tausend), darin Tempo digital; links Tempo-Display,
			# rechts Gang
			var p := _palette("porsche")
			var big := area.y * 0.44
			_rpm_dial(c, Vector2(middle, area.y * 0.52), big, d, p)
			_text(c, str(roundi(d["speed"])), Vector2(middle, area.y * 0.52 + big * 0.55), 22, "semibold", Color.WHITE)
			for side: float in [-1.0, 1.0]:
				var box := Rect2(middle + side * (big + 26.0) - (0.0 if side > 0.0 else area.x * 0.27), area.y * 0.2,
					area.x * 0.27, area.y * 0.62)
				UiStyle.draw_box(c, box, Color("#0B0C0E"), 6, Color(1, 1, 1, 0.08), 1)
				if side < 0.0:
					_text(c, str(roundi(d["speed"])), box.get_center() + Vector2(0.0, 10.0), 34, "extrabold", Color.WHITE)
					_text(c, d["unit"], box.get_center() + Vector2(0.0, 30.0), 11, "medium", Color(1, 1, 1, 0.55))
				else:
					_text(c, d["gear"], box.get_center() + Vector2(0.0, 14.0), 40, "extrabold", Color.WHITE)
					_text(c, d.get("gearbox", ""), box.get_center() + Vector2(0.0, 32.0), 10, "medium",
						Color(1, 1, 1, 0.45))
		"e46":
			var p := _palette("e46")
			p["label_size"] = 11
			p["label_offset"] = 22.0
			_dial(c, left, radius, d["speed"], d["max_speed"], _minor(d), _major(d) * 2.0, 1.0, 0.0, p)
			_rpm_dial(c, right, radius, d, p)
			_warning_fields(c, right, radius + 8.0, d)
			_lcd(c, Rect2(middle - 44.0, area.y * 0.34, 88.0, area.y * 0.36), d, Color("#FF6A2A"))


# ---------------------------------------------------------------------------
# Bausteine
# ---------------------------------------------------------------------------

## Farben und Maße je Stil (face = Zifferblatt, ring = Rand, accent_ring = Zierring)
static func _palette(style: String) -> Dictionary:
	match style:
		"retro":
			return {"face": Color("#0B0B0C"), "ring": Color("#2B2722"), "ring_width": 3.0, "tick": Color("#F3E6CF"),
				"tick_minor": Color(0.95, 0.9, 0.8, 0.45), "number": ORANGE, "needle": Color("#FF5A14"),
				"needle_width": 3.5, "hub": Color("#151515"), "red": Color("#D8331F"), "label_size": 12,
				"label_offset": 25.0, "weight": "medium"}
		"retro_small":
			return {"face": Color("#101010"), "ring": Color("#2B2722"), "ring_width": 2.0, "tick": Color("#F3E6CF"),
				"tick_minor": Color(0.95, 0.9, 0.8, 0.3), "number": ORANGE, "needle": Color("#FF5A14"),
				"needle_width": 2.5, "hub": Color("#151515"), "red": Color("#D8331F"), "label_size": 9,
				"label_offset": 13.0, "weight": "medium", "tick_major": 6.0, "tick_short": 3.0}
		"analog":
			return {"face": Color("#08090A"), "ring": Color("#3A3D42"), "ring_width": 2.5, "tick": Color(1, 1, 1, 0.95),
				"tick_minor": Color(1, 1, 1, 0.4), "number": Color("#F2F2F2"), "needle": Color("#FF3B1F"),
				"needle_width": 3.5, "hub": Color("#0E0E0E"), "red": Color("#E0301E"), "label_size": 14,
				"label_offset": 27.0, "weight": "semibold"}
		"analog_display":
			return {"face": Color("#090B10"), "ring": Color("#2C3138"), "ring_width": 2.5, "tick": Color(1, 1, 1, 0.95),
				"tick_minor": Color(1, 1, 1, 0.38), "number": Color("#F4F6FA"), "needle": Color("#FF4422"),
				"needle_width": 3.5, "hub": Color("#0E0E12"), "red": Color("#E0301E"), "label_size": 14,
				"label_offset": 27.0, "weight": "semibold"}
		"amg_2009", "amg_2013":
			var p := {"face": Color("#141416"), "ring": CHROME, "ring_width": 4.0, "tick": Color(1, 1, 1, 0.95),
				"tick_minor": Color(1, 1, 1, 0.45), "number": Color.WHITE, "needle": Color("#E21B1B"),
				"needle_width": 3.0, "hub": Color("#BFC4CC"), "red": Color("#C81E1E"), "label_size": 12,
				"label_offset": 25.0, "weight": "semibold"}
			if style == "amg_2013":
				p["accent_ring"] = AMG_RED
			return p
		"porsche":
			return {"face": Color("#0A0A0B"), "ring": Color("#2A2A2C"), "ring_width": 2.5, "tick": Color(1, 1, 1, 0.95),
				"tick_minor": Color(1, 1, 1, 0.4), "number": Color.WHITE, "needle": Color("#E5281C"),
				"needle_width": 3.5, "hub": Color("#111111"), "red": Color("#D9261C"), "label_size": 14,
				"label_offset": 26.0, "weight": "semibold"}
		"e46":
			return {"face": Color("#060606"), "ring": Color("#232323"), "ring_width": 2.5, "tick": Color("#FF6B2E"),
				"tick_minor": Color(1.0, 0.42, 0.18, 0.45), "number": Color("#FF6B2E"), "needle": Color("#FF4A1C"),
				"needle_width": 3.0, "hub": Color("#101010"), "red": Color("#E0301E"), "label_size": 12,
				"label_offset": 24.0, "weight": "medium"}
		"amg_small":
			return {"face": Color("#18181B"), "ring": CHROME, "ring_width": 2.0, "tick": Color(1, 1, 1, 0.9),
				"tick_minor": Color(1, 1, 1, 0.3), "number": Color.WHITE, "needle": Color("#E21B1B"),
				"needle_width": 2.5, "hub": Color("#BFC4CC"), "red": Color("#C81E1E"), "label_size": 9,
				"label_offset": 13.0, "weight": "medium", "tick_major": 6.0, "tick_short": 3.0}
	return {}


## Rundinstrument von 0 bis top: Striche alle minor, Zahlen bei jedem major (geteilt durch label_div), roter Bereich
## ab red_from (0 = keiner), Zeiger auf value
static func _dial(c: CanvasItem, center: Vector2, r: float, value: float, top: float, minor: float, major: float,
		label_div: float, red_from: float, p: Dictionary) -> void:
	var pad: float = 7.0
	c.draw_circle(center, r + pad, p["face"])
	c.draw_arc(center, r + pad, 0.0, TAU, 72, p["ring"], p["ring_width"], true)
	if p.has("accent_ring"):
		c.draw_arc(center, r + pad - 4.0, START, START + SWEEP, 56, p["accent_ring"], 2.0, true)
	if red_from > 0.0 and red_from < top:
		c.draw_arc(center, r - 3.0, START + SWEEP * red_from / top, START + SWEEP, 24, p["red"], 6.0, true)
	var steps := roundi(top / minor)
	var every := maxi(1, roundi(major / minor))
	var long: float = p.get("tick_major", 11.0)
	var short: float = p.get("tick_short", 6.0)
	for k in steps + 1:
		var amount := k * minor
		var direction := Vector2.from_angle(START + SWEEP * amount / top)
		var is_major := k % every == 0
		var red := red_from > 0.0 and amount >= red_from - 0.001
		var color: Color = p["red"] if red else (p["tick"] if is_major else p["tick_minor"])
		c.draw_line(center + direction * (r - (long if is_major else short)), center + direction * r, color,
			2.0 if is_major else 1.0, true)
		if is_major:
			var label := str(roundi(amount / label_div))
			_text(c, label, center + direction * (r - p["label_offset"]) + Vector2(0.0, p["label_size"] * 0.38),
				p["label_size"], p["weight"], p["red"] if red else p["number"])
	var angle := START + SWEEP * clampf(value / top, 0.0, 1.02)
	var dir := Vector2.from_angle(angle)
	c.draw_line(center - dir * r * 0.14, center + dir * (r - 4.0), p["needle"], p["needle_width"], true)
	c.draw_circle(center, maxf(r * 0.07, 4.0), p["hub"])
	c.draw_circle(center, maxf(r * 0.03, 2.0), p["needle"])


## Drehzahlmesser (×1000/min) mit rotem Bereich ab red_rpm
static func _rpm_dial(c: CanvasItem, center: Vector2, r: float, d: Dictionary, p: Dictionary) -> void:
	var top: float = d["max_rpm"] / 1000.0
	_dial(c, center, r, d["rpm"] / 1000.0, top, 0.5 if r > 50.0 else 1.0, 1.0, 1.0, d["red_rpm"] / 1000.0, p)


## Vorwarn-Felder vor dem roten Bereich (gelb, orange), wie bei BMW M
static func _warning_fields(c: CanvasItem, center: Vector2, r: float, d: Dictionary) -> void:
	var top: float = d["max_rpm"]
	var red: float = d["red_rpm"]
	var colors: Array[Color] = [Color("#E8C547"), Color("#F29A2E"), Color("#F07020")]
	for k in 3:
		var from := red - 1500.0 + k * 500.0
		var a := START + SWEEP * (from + 60.0) / top
		var b := START + SWEEP * (from + 440.0) / top
		var lit: bool = d["rpm"] >= from
		c.draw_arc(center, r, a, b, 6, colors[k] if lit else Color(colors[k], 0.35), 4.0, true)


## Orange Flüssigkristall-Anzeige (BMW): Gang groß, Tempo darunter
static func _lcd(c: CanvasItem, box: Rect2, d: Dictionary, color: Color) -> void:
	c.draw_rect(box, Color(0.03, 0.02, 0.015))
	c.draw_rect(box, Color(color, 0.35), false, 1.0)
	var middle := box.get_center().x
	var big := clampi(roundi(box.size.y * 0.46), 16, 52)
	_text(c, d["gear"], Vector2(middle, box.position.y + box.size.y * 0.5), big, "extrabold", color)
	_text(c, "%d %s" % [roundi(d["speed"]), d["unit"]], Vector2(middle, box.end.y - box.size.y * 0.12),
		clampi(roundi(box.size.y * 0.24), 10, 20), "semibold", Color(color, 0.9))


## Kleines Farbdisplay (Mitte): Gang groß, Tempo, oben drei Farbstreifen
static func _tft(c: CanvasItem, box: Rect2, d: Dictionary) -> void:
	var radius := 5
	UiStyle.draw_box(c, box, Color("#0D1520"), radius, Color("#2A3A52"), 1)
	var middle := box.get_center().x
	_m_stripes(c, Vector2(middle, box.position.y + 7.0), box.size.x / 120.0)
	var big := clampi(roundi(box.size.y * 0.42), 16, 50)
	_text(c, d["gear"], Vector2(middle, box.position.y + box.size.y * 0.58), big, "extrabold", Color.WHITE)
	_text(c, "%d %s" % [roundi(d["speed"]), d["unit"]], Vector2(middle, box.end.y - box.size.y * 0.1),
		clampi(roundi(box.size.y * 0.22), 9, 20), "semibold", Color("#9FC3FF"))


## Drei schmale Farbstreifen (Blau, Violett, Rot)
static func _m_stripes(c: CanvasItem, center: Vector2, scale: float) -> void:
	var w := 9.0 * scale
	var h := 3.0 * scale
	var colors: Array[Color] = [M_BLUE, M_VIOLET, M_RED]
	for k in 3:
		c.draw_rect(Rect2(center + Vector2((k - 1.5) * (w + 2.0 * scale), -h * 0.5), Vector2(w, h)), colors[k])


## Eckiger Balken (achteckige Bahn statt Kreis) mit Füllung bis fraction; mit Farbverlauf Blau–Violett, ab red rot;
## Zahlen 1–8 (×1000) bei Drehzahl
static func _angular_bar(c: CanvasItem, center: Vector2, r: float, fraction: float, red: float, width: float,
		numbers: bool, d: Dictionary) -> void:
	var path := _octagon_path(center, r, 64)
	c.draw_polyline(path, Color(1, 1, 1, 0.1), width, true)
	var count := path.size() - 1
	var filled := roundi(clampf(fraction, 0.0, 1.0) * count)
	for i in filled:
		var t := float(i) / count
		var color := M_BLUE.lerp(M_VIOLET, clampf((t - 0.35) / 0.4, 0.0, 1.0))
		if red > 0.0 and t >= red:
			color = M_RED
		c.draw_line(path[i], path[i + 1], color, width, true)
	if red > 0.0:
		var from := roundi(red * count)
		for i in range(from, count):
			c.draw_line(path[i], path[i + 1], Color(M_RED, 0.35), 3.0, true)
	if numbers:
		var top: float = d["max_rpm"] / 1000.0
		var inner := _octagon_path(center, r - width - 12.0, roundi(top))
		for k in range(1, roundi(top) + 1):
			var p := inner[k]
			_text(c, str(k), p + Vector2(0.0, 5.0), 13, "semibold", Color(1, 1, 1, 0.75) if k < top * red else M_RED)


## Punkte entlang einer achteckigen Bahn über den Bogen START…START+SWEEP (count Abschnitte)
static func _octagon_path(center: Vector2, r: float, count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in count + 1:
		var angle := START + SWEEP * float(i) / count
		# Abstand zur Mitte auf einem regelmäßigen Achteck (ecke alle 45°)
		var local := fposmod(angle + PI / 8.0, PI / 4.0) - PI / 8.0
		var distance := r * cos(PI / 8.0) / cos(local)
		points.append(center + Vector2.from_angle(angle) * distance)
	return points


## Sechseckiger Rahmen mit Text (Gang)
static func _hex_box(c: CanvasItem, center: Vector2, text: String, color: Color, scale: float = 1.0) -> void:
	var w := 26.0 * scale
	var h := 18.0 * scale
	var points := PackedVector2Array([center + Vector2(-w, 0), center + Vector2(-w * 0.6, -h), center + Vector2(w * 0.6, -h),
		center + Vector2(w, 0), center + Vector2(w * 0.6, h), center + Vector2(-w * 0.6, h), center + Vector2(-w, 0)])
	c.draw_colored_polygon(points, Color(0.04, 0.06, 0.1, 0.85))
	c.draw_polyline(points, color, 2.0, true)
	_text(c, text, center + Vector2(0.0, 8.0 * scale), roundi(22.0 * scale), "extrabold", Color.WHITE)


## Feine Striche alle 10 (km/h) bzw. 5 (mph), Zahlen alle 20
static func _minor(d: Dictionary) -> float:
	return 5.0 if d["unit"] == "mph" else 10.0


static func _major(d: Dictionary) -> float:
	return 20.0


static func _text(c: CanvasItem, text: String, pos: Vector2, size: int, weight: String, color: Color) -> void:
	UiStyle.draw_text(c, text, pos, size, weight, color, 0.5)


## Daten für einen Tacho aus dem Auto (speed in km/h; mph: Tempo und Skala in Meilen)
static func data_for(car: Car, rpm: float, use_mph: bool) -> Dictionary:
	var profile := car.profile
	var kmh := car.linear_velocity.length() * 3.6
	var factor := 0.621371 if use_mph else 1.0
	var top := ceilf((profile.top_speed_kmh * factor + 20.0) / 20.0) * 20.0
	# Schaltgetriebe: nur die Gangzahl, Automatik/PDK: D und Gang
	var manual := profile.gearbox_text.contains("Schalt")
	var gear := "R" if car.gear < 0 else ("N" if car.gear == 0 else ("%d" if manual else "D%d") % car.gear)
	return {"speed": kmh * factor, "unit": "mph" if use_mph else "km/h", "max_speed": top, "rpm": rpm,
		"max_rpm": ceilf((profile.redline_rpm + 300.0) / 1000.0) * 1000.0,
		"red_rpm": floorf((profile.redline_rpm - 400.0) / 500.0) * 500.0, "gear": gear,
		"gearbox": "PDK" if profile.gearbox_text.contains("PDK") else ""}
