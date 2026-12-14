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
	var alltag := _alltag(welt.verkehr)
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
	var antwortfrist := Time.get_ticks_msec() + 3400
	while b._gespraech_geste != "Reden" and Time.get_ticks_msec() < antwortfrist:
		await physics_frame
	var geantwortet := b.im_gespraech() and b._gespraech_geste == "Reden" and a.global_position.distance_to(halt) < 0.03
	await create_timer(3.13).timeout
	var weiter := not a.im_gespraech() and not b.im_gespraech() and a.global_position.distance_to(halt) > 0.28
	var fenster := await _besuch(leben, kamera, false)
	var bank := await _besuch(leben, kamera, true)
	leben._dialogvorrat.clear()
	var variation := {}
	for i in leben.THEMEN["Platz"].size():
		variation[leben._dialog(a, b)[0]] = true
	var mehrfach: bool = variation.size() == leben.THEMEN["Platz"].size()
	print("AUSLAGEN ", welt.platz.schaufenster.size(), " Sitzbaenke=", welt.platz.sitzbaenke.size(), " Dialogvielfalt=", mehrfach)
	var ok: bool = (
		alltag and fronten and moebel and beckenrand and besucher == 12 and sichtschutz and gegruesst and antwort
		and begonnen and zugewandt and geantwortet and weiter and fenster and bank and mehrfach
	)
	print("HAUPTPLATZ_TEST Fronten=%s Terrassen=%s Beckenrand=%s Besucher=%d Wand=%s TasteE=%s Antwort=%s Paar=%s Blick=%s Erwiderung=%s Weitergehen=%s" %
		[fronten, moebel, beckenrand, besucher, sichtschutz, gegruesst, antwort, begonnen, zugewandt, geantwortet, weiter])
	welt.stadt.fokus = null
	while not welt.stadt._in_arbeit.is_empty():
		await process_frame
	# Bereits gestartete Arbeiten der Sektorsignale dürfen nach dem
	# letzten Sektor noch ihre nächsten Physik- und Zeichenframes abwarten.
	welt.gras.set_process(false)
	for i in 90:
		await process_frame
	szene.queue_free()
	await process_frame
	quit(0 if ok else 1)


func _besuch(leben: Node3D, kamera: Camera3D, sitzen: bool) -> bool:
	var station: Dictionary = {}
	for eintrag: Dictionary in leben._stationen:
		if (eintrag["art"] == "Bankplatz") == sitzen:
			station = eintrag
			break
	if station.is_empty():
		return false
	var zugang: Vector3 = station["zugang"]
	var weg: Vector3 = zugang - (station["blick"] as Vector3)
	weg.y = 0.0
	weg = weg.normalized()
	kamera.position = zugang + weg * 3.1 + Vector3.UP * 1.52
	kamera.look_at(zugang + Vector3.UP)
	var p := _passant(leben, zugang + weg * 0.40, weg, 121)
	await physics_frame
	await physics_frame
	p._pruefe_figur(1.0)
	var nahe: Array[Passant] = [p]
	leben._platzbesuche(nahe)
	var gestartet := p.platzstation >= 0 and p._platz_bank == sitzen
	print("ZIEL ", p.platzstation, " Modell=", p._figur.mensch_name if p.hat_figur() else "", " Sitzclip=", p.kann_bank_nutzen(), " freie Sicht=", leben._station_erreichbar(p.global_position, zugang, p))
	if gestartet:
		station = leben._stationen[p.platzstation]
		zugang = station["zugang"]
		weg = zugang - (station["blick"] as Vector3)
		weg.y = 0.0
		weg = weg.normalized()
	p._platz_dauer = 2.65
	var frist := Time.get_ticks_msec() + 3500
	while p.platzphase != Passant.Platzphase.HALT and Time.get_ticks_msec() < frist:
		await physics_frame
	await create_timer(1.67 if sitzen else 0.60).timeout
	var halt := p.platzphase == Passant.Platzphase.HALT and p.tempo_jetzt() == 0.0
	var platzierung := false
	if halt and p.hat_figur():
		var ziel: Vector3 = station["blick"] if sitzen else zugang
		var ausrichtung := weg if sitzen else -weg
		platzierung = p.global_position.distance_to(ziel) < 0.19 and (
				-p.global_basis.z).dot(ausrichtung) > 0.90 and p._figur.clip() == ("Sitzen" if sitzen else "Idle")
		print("HALT Abstand=", p.global_position.distance_to(ziel), " Blick=", (-p.global_basis.z).dot(ausrichtung), " Clip=", p._figur.clip())
		if sitzen and platzierung:
			var sk := p._figur._innen.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var becken := sk.to_global(sk.get_bone_global_pose(sk.find_bone("pelvis")).origin)
			platzierung = absf(becken.y - (ziel.y + 0.548)) < 0.14
	if halt and platzierung and DisplayServer.get_name() != "headless":
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--platzbilder="):
				await RenderingServer.frame_post_draw
				var pfad := arg.trim_prefix("--platzbilder=").path_join("Hauptplatz-Bank.png" if sitzen else "Hauptplatz-Schaufensterbummel.png")
				print("PLATZBILD ", root.get_texture().get_image().save_png(pfad))
	var ende := Time.get_ticks_msec() + 5800
	while p.platzstation >= 0 and Time.get_ticks_msec() < ende:
		await physics_frame
	var weiter := p.platzstation == -1 and p.platzphase == Passant.Platzphase.WEG
	print("PLATZBESUCH sitzend=", sitzen, " Start=", gestartet, " Halt=", halt,
			" AusrichtungUndPose=", platzierung, " Rueckweg=", weiter)
	p.queue_free()
	await physics_frame
	return gestartet and halt and platzierung and weiter



func _passant(eltern: Node3D, ort: Vector3, richtung: Vector3, farbe: int) -> Passant:
	var p := Passant.new()
	p.farbe = farbe
	p.weg.setze(PackedVector3Array([ort, ort + richtung * 11.0]), false)
	eltern.add_child(p)
	return p


func _alltag(verkehr: Verkehr) -> bool:
	var busse := 0
	var raeder := 0
	var paare := 0
	for wagen in verkehr.autos:
		if wagen.modell=="bus":
			busse += 1
			if wagen.breiten.is_empty():
				return false
			for breite in wagen.breiten:
				if breite<5.59:
					return false
		elif wagen.modell=="fahrrad":
			raeder += 1
	for p in verkehr.passanten:
		var b := p.begleitung
		if b==null or p.farbe>b.farbe:
			continue
		paare += 1
		var abstand := p.weg.ort.distance_to(b.weg.ort)
		if b.begleitung!=p or p.modellwunsch==b.modellwunsch or absf(abstand-1.52)>0.03:
			return false
	print("ALLTAG Busse=",busse," Fahrräder=",raeder," Paare=",paare)
	return busse>0 and raeder>0 and paare>0
