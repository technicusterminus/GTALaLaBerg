extends SceneTree
## Zwei benachbarte Pflanzkandidaten an der Klinikzufahrt, einer auf Asphalt,
## der andere auf der Grüninsel. Kollision allein erkennt diesen Unterschied nicht.
const SPUR := Vector3(-1669.509, 28.73, 138.785)
const GRUENINSEL := Vector3(-1669.166, 28.59, 128.926)

func _initialize() -> void:
	_pruefe.call_deferred()


func _pruefe() -> void:
	var kamera := Camera3D.new()
	root.add_child(kamera)
	kamera.position = SPUR + Vector3.UP * 2.0
	var stadt := Stadt.new()
	stadt.fokus = kamera
	root.add_child(stadt)
	var gras := Gras.new()
	gras.stadt = stadt
	root.add_child(gras)
	var id: String = stadt.eintrag_fuer(SPUR).id
	var ende := Time.get_ticks_msec() + 30000
	while not stadt.ist_geladen(id) and Time.get_ticks_msec() < ende:
		await process_frame
	var sektor := stadt.wurzel_von(id)
	var ok := sektor != null and Gras.auf_fahrbahn(sektor, SPUR) \
			and not Gras.auf_fahrbahn(sektor, GRUENINSEL) \
			and not Gras.auf_fahrbahn(sektor, SPUR + Vector3.UP * 5.0)
	print("KLINIKZUFAHRT Asphalt, Grüninsel und Höhe ok=", ok)
	if ok:
		ok = await _pruefe_borde(sektor)
	# Keine neuen Aufträge starten, solange die letzte Grasfläche und die
	# benachbarten Sektoren noch auf ihren nächsten Frame warten.
	gras.set_process(false)
	stadt.fokus = null
	var frist := Time.get_ticks_msec() + 15000
	while gras._zelle_im_aufbau or not stadt._in_arbeit.is_empty():
		if Time.get_ticks_msec() >= frist:
			printerr("KLINIKZUFAHRT Ladeaufträge noch aktiv")
			ok = false
			break
		await process_frame
	gras.queue_free()
	stadt.queue_free()
	kamera.queue_free()
	await process_frame
	quit(0 if ok else 1)


func _pruefe_borde(sektor: Node3D) -> bool:
	const Vorfahrt := preload("res://scripts/klinikvorfahrt.gd")
	var portal := sektor.get_node_or_null("KlinikumHaupteingang") as Node3D
	if not portal:
		# Ohne Renderer wird die Fassade ausgelassen. Hier reicht das echte Straßenmesh.
		portal = Node3D.new()
		portal.transform = Transform3D(Basis(Vector3.UP, Klinikum.ACHSE), Klinikum.EINGANG)
		sektor.add_child(portal)
		Vorfahrt.baue(portal, portal.to_local(Klinikum.VORPLATZ))
		await physics_frame
		await physics_frame
	var mitte := portal.to_local(Klinikum.VORPLATZ)
	var raum := portal.get_world_3d().direct_space_state
	for s: float in [-0.9, 5.57, 1.75]:
		var winkel := maxf(0, s) / Vorfahrt.RADIUS
		var richtung := Vector3(cos(winkel), 0, sin(winkel))
		var werte := PackedFloat32Array()
		for radius: float in [9.17, 9.54]:
			var p := portal.to_global(mitte + richtung * radius + Vector3.BACK * minf(0,s))
			var strahl := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.42,p-Vector3.UP*0.18,1)
			var treffer := raum.intersect_ray(strahl)
			if treffer.is_empty() or treffer.collider.get_parent() != portal.get_node("Klinikvorfahrt"):
				return false
			werte.append(treffer.position.y)
		var hoehe := absf(werte[0]-werte[1])
		print("KLINIKBORD Weg=",s," Hoehe=",hoehe)
		if s == 1.75:
			if absf(hoehe-Vorfahrt.BORD)>0.008:
				return false
		elif hoehe > 0.008:
			return false
	return true
