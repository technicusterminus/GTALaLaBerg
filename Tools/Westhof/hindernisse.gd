extends SceneTree
## Exportiert ausschließlich eigene Kollisionsmaße für die separate Gegenprobe.
func _initialize() -> void:
	_export.call_deferred()

func _export() -> void:
	var platz = load("res://scripts/westhof.gd").new()
	root.add_child(platz)
	platz.baue()
	var typ = load("res://scripts/kampfheli_modell.gd")
	var bau = typ.new()
	var teile: Array[Node3D] = []
	var dreh := Node3D.new()
	platz.add_child(dreh)
	bau.baue(dreh,dreh,dreh,teile)
	var radius := 0.0
	for punkt: Vector3 in teile[1].mesh.get_faces():
		radius = maxf(radius,Vector2(punkt.x,punkt.z).length())
	var ziel := OS.get_cmdline_user_args()[0].path_join("geometrie.txt")
	var datei := FileAccess.open(ziel,FileAccess.WRITE)
	datei.store_line("%f %f %f" % [radius,typ.NABE.y,typ.NABE.x])
	for hindernis: CollisionShape3D in platz._fest.get_children():
		if not hindernis.shape is BoxShape3D:
			continue
		var m: Vector3 = hindernis.shape.size*0.5
		var a := hindernis.position - m
		var b := hindernis.position + m
		datei.store_line("%f %f %f %f %f %f"%[a.x,a.y,a.z,b.x,b.y,b.z])
	datei.close()
	print("WESTHOF Rotor ",radius," Bodenkörper ",platz._fest.get_child_count())
	quit()
