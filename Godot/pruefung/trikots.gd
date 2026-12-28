extends SceneTree
## Die Prüfung lädt alle vier Figuren unabhängig von der Position in der Stadt.
func _initialize() -> void:
	_lauf.call_deferred()

func _lauf() -> void:
	var anzahl := 0
	for i in 4:
		var person = load("res://scripts/minispiele/spielerfigur.gd").new()
		root.add_child(person)
		person.baue(i)
		await process_frame
		var gefunden := false
		for teil: MeshInstance3D in person.figur.find_children("*","MeshInstance3D",true,false):
			if teil.mesh == null: continue
			for j in teil.mesh.get_surface_count():
				var stoff := teil.get_active_material(j)
				if stoff is ShaderMaterial and stoff.get_shader_parameter("nummer") == person.NUMMERN[i]:
					gefunden = true
		if gefunden: anzahl += 1
		person.queue_free()
	print("TRIKOT Anzahl ",anzahl)
	quit(0 if anzahl == 4 else 1)
