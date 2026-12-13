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
	# Drei Spuren durch jede Einmündung. Auch die Übergänge vom
	# Seitenarm zur Hauptstraße dürfen keinen querstehenden Bord haben.
	for g: Array in WEG.GASSEN:
		var a: Vector2 = g[0]
		var b: Vector2 = g[1]
		var n := a.direction_to(b).orthogonal()
		var schritte := ceili(a.distance_to(b)*5.0)
		var sprung := 0.0
		for spur: float in [-1.1,0.0,1.1]:
			var vorher := NAN
			for j in range(schritte+1):
				var p := a.lerp(b,float(j)/schritte)+n*spur
				var treffer := raum.intersect_ray(PhysicsRayQueryParameters3D.create(
						Vector3(p.x,12,p.y),Vector3(p.x,2,p.y)))
				if treffer.is_empty():
					printerr("Fehlende Kollision an Einmündung ",p)
					ok = false
					break
				var hoehe: float = treffer.position.y
				if is_finite(vorher):
					sprung = maxf(sprung,absf(hoehe-vorher))
				vorher = hoehe
		print("EINMUENDUNG ",quelle," ",a," Sprung ",sprung)
		ok = ok and sprung < 0.05
	# Parallel zur Bordkante im Gehbereich messen. Jede Gruppe besteht
	# aus dem Belag und den beiden Dreiecken der senkrechten Bordfläche.
	var feld := WEG._anschluesse()
	var fehler := 0.0
	var anzahl := 0
	var ort := Vector3.ZERO
	for j in range(0,feld.size(),9):
		var a := feld[j+2].lerp(feld[j],0.32)
		var b := feld[j+1].lerp(feld[j],0.32)
		for k in 6:
			var p := a.lerp(b,(k+0.5)/6.0)
			var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(
					p+Vector3.UP*0.45,p-Vector3.UP*0.56))
			if hit.is_empty():
				printerr("Gehweglücke ",p)
				ok = false
				break
			anzahl += 1
			var delta := absf(hit.position.y-p.y)
			if delta > fehler:
				fehler = delta
				ort = p
	print("GEHWEG ",quelle," Messungen ",anzahl," größte Abweichung ",fehler," bei ",ort)
	ok = ok and anzahl==720 and fehler<0.035
	# Das frühere Giebelmodell stand vor der echten Traufkante.
	# Von der Gartenseite muss die erste Wand die LoD2-Fassade sein.
	var mitte := Vector3(-368.76,13.27,472.47)
	var normal := Vector3(0.4282,0,-0.9037)
	var wand := raum.intersect_ray(PhysicsRayQueryParameters3D.create(mitte+normal*4,mitte-normal))
	if wand.is_empty() or mitte.distance_to(wand.position)>0.1:
		printerr("Museumstraße 6: fehlende oder doppelte Front ",quelle)
		ok = false
	boden.free()
	return ok
