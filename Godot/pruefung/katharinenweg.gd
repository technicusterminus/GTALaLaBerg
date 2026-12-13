extends SceneTree
## Godot --headless --path Godot -s res://pruefung/katharinenweg.gd
## In 25-cm-Schritten längs zur Straße prüfen. Ein Bord gehört quer zur
## Messrichtung zwischen die Spuren, niemals mitten auf den Radweg.
const WEG := preload("res://scripts/katharinenweg.gd")
const SPUREN := [Vector2(2.66,0.014),Vector2(4.31,0.014),Vector2(5.845,0.007),Vector2(6.58,0)]

func _initialize() -> void:
	_pruefe.call_deferred()


func _pruefe() -> void:
	var stadt := Stadt.new()
	root.add_child(stadt)
	var eintrag: Dictionary = stadt._eintraege[Vector2i(-1,0)]
	stadt._lese(eintrag,false)
	var daten: Dictionary = stadt._fertig.pop_back()
	var roh := ConcavePolygonShape3D.new()
	roh.set_faces(daten.flaechen)
	var ok := await _messe([roh],"Rohdaten")
	if stadt._bodenbestand.has(eintrag.id):
		var paket := load(Stadt.BODENORDNER.path_join(eintrag.id+".res"))
		ok = await _messe(paket.get_meta("formen"),"Bodenpaket") and ok
	stadt.free()
	quit(0 if ok else 1)


func _messe(formen: Array, quelle: String) -> bool:
	var boden := StaticBody3D.new()
	for form: Shape3D in formen:
		var kollision := CollisionShape3D.new()
		kollision.shape = form
		boden.add_child(kollision)
	root.add_child(boden)
	await physics_frame
	await physics_frame
	var raum := boden.get_world_3d().direct_space_state
	var ok := true
	for spur: Vector2 in SPUREN:
		var vorher := NAN
		var sprung := 0.0
		for j in range(-72,73):
			var x := 0.25*j
			var p := WEG.MITTE + Vector2(x,spur.x+x*(spur.y-0.02775)).rotated(WEG.ACHSE.angle())
			var anfrage := PhysicsRayQueryParameters3D.create(Vector3(p.x,11,p.y),Vector3(p.x,9,p.y))
			var treffer := raum.intersect_ray(anfrage)
			if treffer.is_empty():
				printerr("Fehlende Kollision bei ",p)
				ok = false
				break
			var hoehe: float = treffer.position.y
			if is_finite(vorher):
				sprung = maxf(sprung,absf(hoehe-vorher))
			vorher = hoehe
		print("KATHARINENWEG ",quelle," Spur ",spur.x," größter Sprung ",sprung)
		ok = ok and sprung < 0.035
	boden.free()
	return ok
