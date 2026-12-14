extends SceneTree
## Gartennetze müssen auch bei überlappendem Sektorwechsel vollständig
## und reproduzierbar sein. Ohne Renderer über die erzeugten Arrays prüfen.
func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	# Erst nach den Autoloads laden, da die Stadt das Spielkonto verwendet.
	var bau: GDScript = load("res://scripts/strassenmoebel.gd")
	var auftrag := Callable(bau, "_gartenflaechen")
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var arrays := box.get_mesh_arrays()
	var wuerfel := PackedVector3Array()
	for i in arrays[Mesh.ARRAY_INDEX]:
		wuerfel.append(arrays[Mesh.ARRAY_VERTEX][i])
	var hecken := [[Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, -2.85, 2.85, 1.0, Color("#4d6b36"), 0.7]]
	var tonnen := [[Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Color.BLUE]]
	var a := {}
	var b := {}
	var j := WorkerThreadPool.add_task(auftrag.bind(hecken, tonnen, wuerfel, a))
	var k := WorkerThreadPool.add_task(auftrag.bind(hecken, tonnen, wuerfel, b))
	WorkerThreadPool.wait_for_task_completion(j)
	WorkerThreadPool.wait_for_task_completion(k)
	var ok := a.size() == 2 and a == b
	for art: String in ["Hecken", "Tonnen"]:
		if not a.has(art):
			ok = false
			continue
		var v: PackedVector3Array = a[art][Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[art][Mesh.ARRAY_NORMAL]
		var farben: PackedColorArray = a[art][Mesh.ARRAY_COLOR]
		ok = ok and v.size() == n.size() and n.size() == farben.size()
		ok = ok and (v.size() == 72 if art == "Tonnen" else v.size() > 600)
		for i in v.size():
			ok = ok and v[i].is_finite() and n[i].is_finite()
		print("GARTEN ", art, " Eckpunkte=", v.size())
	print("GARTEN parallel identisch und vollständig=", ok)
	quit(0 if ok else 1)
