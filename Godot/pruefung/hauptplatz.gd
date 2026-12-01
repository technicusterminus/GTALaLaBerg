extends SceneTree
## Godot nach Konvertierung und Import starten: -s res://pruefung/hauptplatz.gd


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
	kamera.position = Vector3(-17.5, 10.1, -23.5)
	kamera.look_at(kamera.position + Vector3.RIGHT)
	kamera.make_current()
	welt.stadt.fokus = kamera
	var frist := Time.get_ticks_msec() + 25000
	while welt.platz._wurzel == null and Time.get_ticks_msec() < frist:
		await process_frame
	if welt.platz._wurzel == null:
		printerr("HAUPTPLATZ_TEST Platzsektoren fehlen")
		quit(1)
		return
	var leben: Node3D = welt.hauptplatz_leben
	while not leben._gestellt and Time.get_ticks_msec() < frist:
		await process_frame
	var fronten: bool = (
		welt.platz._wurzel.has_node("Historisches Rathaus 152")
		and welt.platz._wurzel.has_node("Hauptplatz 151")
		and welt.platz._wurzel.has_node("Hauptplatz 181")
	)
	var moebel: bool = int(welt.platz.gesetzt.get("Bistrotisch", 0)) >= 12
	var beckenstrahl := PhysicsRayQueryParameters3D.create(Vector3(2.98, 15.0, -5.2),
			Vector3(2.98, 7.0, -5.2), 1)
	var becken_treffer := szene.get_world_3d().direct_space_state.intersect_ray(beckenstrahl)
	var beckenrand: bool = not becken_treffer.is_empty() and becken_treffer["collider"].name == "Beckenkollision"
	var besucher := leben.get_child_count() - 1
	leben.set_physics_process(false)
	welt.spieler.aktiv(true)
	welt.spieler.set_physics_process(false)
	var ort := Vector3(-17.50, welt.platz.boden(Vector2(-17.50, -23.5)) + 0.03, -23.50)
	welt.spieler.global_position = ort
	var p := _passant(szene, ort + Vector3(2.15, 0, 0), Vector3(0, 0, -1), 121)
	var wand := StaticBody3D.new()
	wand.position = ort + Vector3(1.0, 0.86, 0.0)
	var form := CollisionShape3D.new()
	var formtyp := BoxShape3D.new()
	formtyp.size = Vector3(0.26, 1.70, 2.20)
	form.shape = formtyp
	wand.add_child(form)
	szene.add_child(wand)
	await physics_frame
	await physics_frame
	var sichtschutz: bool = not leben.spreche_an()
	wand.queue_free()
	await physics_frame
	await physics_frame
	var taste := InputEventAction.new()
	taste.action = "ansprechen"
	taste.pressed = true
	welt._unhandled_input(taste)
	var gegruesst := p.im_gespraech() and p._gespraech_geste == "Wave"
	await create_timer(1.18).timeout
	var antwort := (p.im_gespraech() and p._gespraech_geste == "Reden"
			and p._gespraech_text.visible and p.hat_figur() and p._figur.clip() == "Reden")
	p.queue_free()
	await physics_frame
	var a := _passant(szene, ort + Vector3(3.6, 0, -2.4), Vector3(0, 0, -1), 125)
	var b := _passant(szene, ort + Vector3(5.4, 0, -2.4), Vector3(0, 0, 1), 123)
	await physics_frame
	await physics_frame
	var paar: Array[Passant] = [a, b]
	var begonnen: bool = leben._paar(paar)
	await create_timer(0.52).timeout
	var halt := a.global_position
	var zugewandt := (-a.global_basis.z).dot((b.global_position - a.global_position).normalized()) > 0.94
	await create_timer(1.85).timeout
	var geantwortet := b.im_gespraech() and b._gespraech_geste == "Reden" and a.global_position.distance_to(halt) < 0.03
	await create_timer(2.67).timeout
	var weiter := not a.im_gespraech() and not b.im_gespraech() and a.global_position.distance_to(halt) > 0.28
	var ok := (
		fronten and moebel and beckenrand and besucher == 12 and sichtschutz and gegruesst and antwort
		and begonnen and zugewandt and geantwortet and weiter
	)
	print("HAUPTPLATZ_TEST Fronten=%s Terrassen=%s Beckenrand=%s Besucher=%d Wand=%s TasteE=%s Antwort=%s Paar=%s Blick=%s Erwiderung=%s Weitergehen=%s" %
		[fronten, moebel, beckenrand, besucher, sichtschutz, gegruesst, antwort, begonnen, zugewandt, geantwortet, weiter])
	welt.stadt.fokus = null
	while not welt.stadt._in_arbeit.is_empty():
		await process_frame
	szene.queue_free()
	await process_frame
	quit(0 if ok else 1)


func _passant(eltern: Node3D, ort: Vector3, richtung: Vector3, farbe: int) -> Passant:
	var p := Passant.new()
	p.farbe = farbe
	p.weg.setze(PackedVector3Array([ort, ort + richtung * 11.0]), false)
	eltern.add_child(p)
	return p
