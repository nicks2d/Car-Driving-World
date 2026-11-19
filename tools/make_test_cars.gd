extends SceneTree
## Testdateien für „Eigene Autos“ (Teil 6) aus den eigenen CC-BY-Modellen, nur zum Prüfen (nie ins Repo):
##   gedreht_cm.glb   M3 GTS (E92), um 90° gedreht und in Zentimetern (×100): Richtung und Maßstab erkennen
##   ein_stueck.glb   M3 (E30) als ein einziges Mesh ohne Namen: Auto ohne einzelne Räder
##   kaputt.glb       keine GLB-Datei: freundliche Meldung statt Absturz
## Aufruf: Godot --headless --path . -s res://tools/make_test_cars.gd -- --out=ORDNER

func _init() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if out == "":
		print("--out=ORDNER fehlt")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	# Gedreht und in Zentimetern
	var e92 := (load("res://assets/models/2011_bmw_e92_m3_gts/scene.gltf") as PackedScene).instantiate() as Node3D
	var holder := Node3D.new()
	holder.name = "Modell"
	holder.add_child(e92)
	e92.rotation.y = deg_to_rad(90.0)
	e92.scale = Vector3.ONE * 100.0
	_write(holder, out.path_join("gedreht_cm.glb"))
	# Ein Stück ohne Namen
	var e30 := (load("res://assets/models/free_bmw_m3_e30/scene.gltf") as PackedScene).instantiate() as Node3D
	var merged := ArrayMesh.new()
	_merge_into(e30, Transform3D.IDENTITY, merged)
	var single := MeshInstance3D.new()
	single.name = "Object_1"
	single.mesh = merged
	var root := Node3D.new()
	root.name = "Scene"
	root.add_child(single)
	_write(root, out.path_join("ein_stueck.glb"))
	# Kaputt
	var file := FileAccess.open(out.path_join("kaputt.glb"), FileAccess.WRITE)
	file.store_string("Das ist kein Automodell, nur Text mit der Endung .glb")
	file.close()
	print("Testdateien in ", out)
	quit()


func _write(root: Node3D, path: String) -> void:
	for child in root.find_children("*", "", true, false):
		child.owner = root
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_scene(root, state) != OK or document.write_to_filesystem(state, path) != OK:
		print("Fehler beim Schreiben: ", path)


func _merge_into(node: Node, parent: Transform3D, target: ArrayMesh) -> void:
	var here := parent
	if node is Node3D:
		here = parent * (node as Node3D).transform
	var mi := node as MeshInstance3D
	if mi and mi.mesh:
		for s in mi.mesh.get_surface_count():
			var tool := SurfaceTool.new()
			tool.append_from(mi.mesh, s, here)
			var material := mi.get_active_material(s)
			if material:
				tool.set_material(material)
			tool.commit(target)
	for child in node.get_children():
		_merge_into(child, here, target)
