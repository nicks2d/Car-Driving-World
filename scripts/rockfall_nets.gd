class_name RockfallNets
extends RefCounted
## Steinschlagschutznetze: Wo eine Landstraße im Gebirge tief in den Hang schneidet, liegt auf der Böschung
## (Fels, 0,65 m Anstieg je Meter) ein Drahtnetz, 6–9 m hoch über der Fahrbahn, mit Stahlseilen (längs und quer)
## und Ankerplatten an den Kreuzungen, oben ein Tragseil. Gebaut im Hintergrund mit dem Straßenstück
## (RoadSegment.build_mesh): das Netz als eigene Fläche (rockfall_net.gdshader, durchsichtig), Anker und Seil kommen
## zu den Leitplanken (gleiches Metall). Wo genau, hängt nur von der Straße und dem natürlichen Gelände ab
## (gleicher Seed = gleiche Netze).

## Das Netz beginnt so weit hinter dem flachen Teil (m) und reicht so hoch über die Fahrbahn (m, je Straßenseite)
const START_OVER: float = 1.2
const MIN_HEIGHT: float = 6.0
const MAX_HEIGHT: float = 9.0
## So viel höher muss das natürliche Gelände hinter der Netzkante noch sein (m): dort ist sicher Böschung
const MARGIN: float = 2.0
## Mindestlänge eines Netzes (Punkte, je 4 m), Abstand von Orten (Punkte), Abstand von Tunnel und Brücke (Punkte)
const MIN_POINTS: int = 4
## Längstes Netz am Stück (Punkte); danach eine Lücke von so vielen Punkten
const MAX_POINTS: int = 30
const GAP_POINTS: int = 6
## Nur am Berg: so steil steigt das natürliche Gelände hinter der Böschung mindestens an (m je m)
const MIN_HILLSIDE: float = 0.45
const END_GAP: int = 8
const STOP_GAP: int = 3
## Seil-Reihen am Hang; so weit liegt das Netz über dem Gelände (m, gegen Flimmern)
const ROWS: int = 3
const LIFT: float = 0.15
## Anteil der passenden Stellen, die wirklich ein Netz bekommen
const SHARE: float = 0.6


## Netze eines Straßenstücks: Mesh-Daten der Netzfläche (leer = keins); Anker und Tragseil gehen über
## segment._quad in die Leitplanken-Daten
static func build(segment: RoadSegment, first: int, last: int, lefts: PackedVector3Array) -> Array:
	if segment.kind != RoadSegment.Kind.ROAD or segment.world_gen == null:
		return []
	var core := segment.road_width * 0.5 + segment.shoulder_width + 0.5
	var mesh := {"verts": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(),
		"uv2s": PackedVector2Array(), "indices": PackedInt32Array()}
	for side: float in [1.0, -1.0]:
		var rng := RandomNumberGenerator.new()
		rng.seed = segment.world_gen.mix_seed(hash(Vector3i(roundi(segment.start.x), roundi(segment.start.z), int(side))))
		var height := rng.randf_range(MIN_HEIGHT, MAX_HEIGHT)
		var top_over := (height + 0.3) / RoadSegment.BANK_SLOPE
		var run_start := -1
		var pause_until := -1
		for i in range(first, last + 2):
			var fits := i <= last and i >= pause_until and _fits(segment, i, side, core, top_over, height, lefts)
			if fits and run_start < 0:
				run_start = i
			# Zu Ende, wenn es nicht mehr passt oder das Netz lang genug ist (danach eine Lücke)
			var full := fits and i - run_start + 1 >= MAX_POINTS
			if run_start >= 0 and (not fits or full):
				var run_end := i if full else i - 1
				if run_end - run_start + 1 >= MIN_POINTS and rng.randf() < SHARE:
					_net(segment, run_start, run_end, side, core, top_over, lefts, mesh)
				run_start = -1
				if full:
					pause_until = i + GAP_POINTS
	if (mesh["indices"] as PackedInt32Array).is_empty():
		return []
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = mesh["verts"]
	arrays[Mesh.ARRAY_NORMAL] = mesh["normals"]
	arrays[Mesh.ARRAY_TEX_UV] = mesh["uvs"]
	arrays[Mesh.ARRAY_TEX_UV2] = mesh["uv2s"]
	arrays[Mesh.ARRAY_INDEX] = mesh["indices"]
	return arrays


## Passt hier ein Netz? Nicht an Orten, Tunneln, Brücken, Staumauern, Aussichtspunkten; das natürliche Gelände
## muss neben der Straße so hoch sein, dass die Böschung bis über die Netzkante reicht
static func _fits(segment: RoadSegment, i: int, side: float, core: float, top_over: float, height: float,
		lefts: PackedVector3Array) -> bool:
	var n := segment.points.size()
	if i < END_GAP or i > n - 1 - END_GAP:
		return false
	for k in range(maxi(i - STOP_GAP, 0), mini(i + STOP_GAP, n - 1) + 1):
		if segment.tunnel[k] == 1 or segment.bridge[k] == 1:
			return false
		if not segment.on_dam.is_empty() and segment.on_dam[k] == 1:
			return false
	if not segment.viewpoint.is_empty() and absi(i - int(segment.viewpoint["index"])) < 14:
		return false
	var p := segment.points[i]
	var road_y := p.y - segment.bank[i] * side * core
	var out := lefts[i] * side
	var far := p + out * (core + top_over + 3.0)
	var far_height := segment.world_gen.natural_height(far.x, far.z)
	if far_height < road_y + height + MARGIN:
		return false
	# Am Berg (der Hang steigt weiter an), nicht an einer Kuppe, durch die die Straße schneidet
	var beyond := far + out * 6.0
	if (segment.world_gen.natural_height(beyond.x, beyond.z) - far_height) / 6.0 < MIN_HILLSIDE:
		return false
	var mid := p + lefts[i] * side * (core + top_over * 0.5)
	return segment.world_gen.natural_height(mid.x, mid.z) > road_y + height * 0.5 + 0.5


## Ein Netz von Punkt a bis b: Fläche auf der Böschung (ROWS Reihen), Ankerplatten an jeder Seilkreuzung, oben
## das Tragseil
static func _net(segment: RoadSegment, a: int, b: int, side: float, core: float, top_over: float,
		lefts: PackedVector3Array, mesh: Dictionary) -> void:
	var verts: PackedVector3Array = mesh["verts"]
	var normals: PackedVector3Array = mesh["normals"]
	var uvs: PackedVector2Array = mesh["uvs"]
	var uv2s: PackedVector2Array = mesh["uv2s"]
	var indices: PackedInt32Array = mesh["indices"]
	var slope_length := sqrt(1.0 + RoadSegment.BANK_SLOPE * RoadSegment.BANK_SLOPE)
	var first_vertex := verts.size()
	var along := 0.0
	var previous_top := Vector3.ZERO
	for i in range(a, b + 1):
		var p := segment.points[i]
		var out := lefts[i] * side
		# Hangneigung: steigt nach außen an, die Fläche zeigt zur Straße hin nach oben
		var normal := (Vector3.UP - out * RoadSegment.BANK_SLOPE).normalized()
		if i > a:
			along += p.distance_to(segment.points[i - 1])
		for k in ROWS + 1:
			var over := lerpf(START_OVER, top_over, float(k) / ROWS)
			# Höhe wie das Gelände an der Böschung (RoadQuery.carve): Fahrbahnrand, dann 0,65 m je Meter
			var spot := p + out * (core + over)
			spot.y = p.y - segment.bank[i] * side * core - 0.3 + over * RoadSegment.BANK_SLOPE + LIFT
			verts.append(spot - segment.origin)
			normals.append(normal)
			uvs.append(Vector2(along, (over - START_OVER) * slope_length))
			uv2s.append(Vector2(i - a, k))
			# Ankerplatte an jeder Seilkreuzung (unterste Reihe nicht, dort liegt der Rand im Graben)
			if k > 0:
				_box(segment, spot + normal * 0.03 - segment.origin, out, normal, Vector3(0.22, 0.06, 0.22))
			if k == ROWS:
				if i > a:
					_cable(segment, previous_top - segment.origin, spot - segment.origin, normal)
				previous_top = spot
	for i in b - a:
		for k in ROWS:
			var v0 := first_vertex + i * (ROWS + 1) + k
			var v1 := v0 + ROWS + 1
			# Beidseitig sichtbar (Shader ohne Rückseiten-Kappung), Reihenfolge egal
			indices.append_array([v0, v1, v0 + 1, v0 + 1, v1, v1 + 1])
	# Packed-Arrays sind Kopien: zurückschreiben
	mesh["verts"] = verts
	mesh["normals"] = normals
	mesh["uvs"] = uvs
	mesh["uv2s"] = uv2s
	mesh["indices"] = indices


## Flache Platte (Größe: quer, dick, längs am Hang) mit der Oberseite in Richtung normal
static func _box(segment: RoadSegment, center: Vector3, out: Vector3, normal: Vector3, size: Vector3) -> void:
	var x := out.cross(Vector3.UP).normalized()
	var z := x.cross(normal).normalized()
	var h := size * 0.5
	var axes: Array[Vector3] = [x * h.x, normal * h.y, z * h.z]
	for axis in 3:
		var n_dir: Vector3 = axes[axis]
		var u: Vector3 = axes[(axis + 1) % 3]
		var v: Vector3 = axes[(axis + 2) % 3]
		for s: float in [1.0, -1.0]:
			var c := center + n_dir * s
			segment._quad(c - u - v, c + u - v, c + u + v, c - u + v, n_dir.normalized() * s)


## Dünnes Stahlseil zwischen zwei Punkten (vierkantig, 4 cm)
static func _cable(segment: RoadSegment, from: Vector3, to: Vector3, normal: Vector3) -> void:
	var dir := (to - from).normalized()
	var side := dir.cross(normal).normalized() * 0.02
	var up := normal * 0.02
	for pair: Array in [[side, up], [up, -side], [-side, -up], [-up, side]]:
		var o: Vector3 = pair[0]
		var w: Vector3 = pair[1]
		segment._quad(from + o - w, to + o - w, to + o + w, from + o + w, o.normalized())
