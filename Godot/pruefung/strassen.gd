extends SceneTree
## Godot --path Godot -s res://pruefung/strassen.gd
## Hauptplatz und Alte Bergstraße: Ein Wagenkasten fährt die Fahrbahnen des Straßennetzes ab.
## Keine Ausstattung darf hineinragen. Dazu Vollständigkeit und Bodenkontakt.


func _initialize() -> void:
	_pruefe.call_deferred()


func _pruefe() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	var kamera := Camera3D.new()
	szene.add_child(kamera)
	kamera.position = Vector3(6, 14, -14)
	kamera.look_at(Vector3(40, 12, -18))
	kamera.make_current()
	welt.stadt.fokus = kamera
	var frist := Time.get_ticks_msec() + 60000
	while not welt.innenstadt.fertig and Time.get_ticks_msec() < frist:
		await process_frame
	if not welt.innenstadt.fertig:
		printerr("STRASSEN_TEST Innenstadt nicht aufgebaut")
		quit(1)
		return
	await physics_frame
	await physics_frame
	var gesetzt: Dictionary = welt.innenstadt.gesetzt
	var ok := true
	for soll: Array in [["Poller",11],["Steinkugeln",7],["Kuebel",7],["Parkstelen",2],["Radbuegel",9],["Fahnenmasten",2],
			["Seilleuchten",5],["Kletterrosen",6],["Hausfussgras",60],["Holzkaesten",5]]:
		if int(gesetzt.get(soll[0], 0)) < soll[1]:
			ok = false
			printerr("STRASSEN_TEST fehlt: ", soll, " gesetzt ", gesetzt.get(soll[0], 0))
	var raum := szene.get_world_3d().direct_space_state
	# Fahrlinien: Netzkanten der Fahrstraßen im Gebiet sowie die gebaute Mitte der Bergstraße.
	var linien: Array = []
	var netz: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/netz.json"))
	for i in range(0, netz.e.size(), 3):
		var a := Vector2(netz.p[int(netz.e[i])*3], netz.p[int(netz.e[i])*3+1]) / 100.0
		var b := Vector2(netz.p[int(netz.e[i+1])*3], netz.p[int(netz.e[i+1])*3+1]) / 100.0
		if int(netz.e[i+2]) <= 2 and netz.e[i] < netz.e[i+1] and Rect2(-46,-60,240,190).has_point(a) and Rect2(-46,-60,240,190).has_point(b):
			linien.append([a, b, 1.75])
	var stationen: Array = welt.innenstadt.ACHSE.data.stationen
	for i in stationen.size() - 1:
		if stationen[i][0] > 165.0:
			break
		linien.append([Vector2(stationen[i][1],stationen[i][2]), Vector2(stationen[i+1][1],stationen[i+1][2]), stationen[i][6]-0.05])
	# Die Verbindung über die Platzfläche ist im Verkehrsnetz nicht enthalten.
	# Auch über den sanften Bogen bis in die Torlaibung fahren.
	const Tor := preload("res://scripts/bayertor.gd")
	var vorher := Vector2.ZERO
	for s in range(-31,12):
		var ort := Tor.SCHMALZTURM+Tor.PLATZACHSE*s+Tor.PLATZQUER*8.06*(1.0-smoothstep(-32.8,-6.8,s))
		var punkt := Vector2(ort.x,ort.z)
		if s> -31:
			linien.append([vorher,punkt,1.52+0.85*smoothstep(4.0,20.0,absf(s))])
		vorher = punkt
	var kasten := BoxShape3D.new()
	var treffer := {}
	var stellen := 0
	for l: Array in linien:
		var laenge: float = l[0].distance_to(l[1])
		for j in int(ceilf(laenge / 1.5)):
			var p: Vector2 = l[0].move_toward(l[1], j * 1.5)
			var y: float = welt.innenstadt._boden(p, 60.0)
			if is_nan(y):
				continue
			stellen += 1
			kasten.size = Vector3(float(l[2]) * 2.0, 1.5, 1.6)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = kasten
			var vor: Vector2 = l[0].direction_to(l[1])
			q.transform = Transform3D(Basis(Vector3.UP, atan2(vor.x, vor.y)), Vector3(p.x, y + 1.0, p.y))
			q.collision_mask = welt.innenstadt._koerper.collision_layer
			for t: Dictionary in raum.intersect_shape(q, 8):
				if t.collider == welt.innenstadt._koerper:
					treffer["%.1f %.1f" % [p.x, p.y]] = t.shape
	if not treffer.is_empty():
		ok = false
		printerr("STRASSEN_TEST Hindernisse: ", treffer)
	# Bodenkontakt: Unterkante jedes Teils höchstens 6 cm über oder 25 cm unter dem Belag.
	var schwebend := 0
	for k: CollisionShape3D in welt.innenstadt._koerper.get_children():
		var o := k.global_position
		var h := 0.0
		if k.shape is BoxShape3D: h = k.shape.size.y * 0.5
		elif k.shape is CylinderShape3D: h = k.shape.height * 0.5
		elif k.shape is SphereShape3D: h = k.shape.radius
		var luft: float = o.y - h - welt.innenstadt._boden(Vector2(o.x, o.z), o.y + 2.0)
		if not (luft < 0.06 and luft > -0.25):
			schwebend += 1
			printerr("STRASSEN_TEST Bodenkontakt %.2f bei %s" % [luft, o])
	ok = ok and schwebend == 0 and stellen > 100
	print("STRASSEN_TEST ok=%s linien=%d stellen=%d hindernisse=%d schwebend=%d %s" % [ok, linien.size(), stellen, treffer.size(), schwebend, gesetzt])
	quit(0 if ok else 1)
