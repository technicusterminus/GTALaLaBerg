extends "res://pruefung/alltagstest.gd"
## --nur-ufer läuft auch im alten Spielstand. Die Eingabeprobe nutzt
## Tab und relative Mausbewegungen, das Messer kommt allein aus dem Fund.


func _foto(titel: String) -> void:
	if bild.is_empty(): return
	await RenderingServer.frame_post_draw
	var pfad := bild + titel + ".png"
	_pruefe(titel,root.get_texture().get_image().save_png(pfad) == OK,pfad)


func _sicht(titel: String, ort: Vector3, ziel: Vector3, fov := 58.0) -> void:
	var alt := root.get_camera_3d()
	var kamera := Camera3D.new()
	welt.add_child(kamera)
	kamera.global_position = ort
	kamera.look_at(ziel)
	kamera.fov = fov
	kamera.make_current()
	welt.hud.hide()
	welt.karte.hide()
	for i in 12: await process_frame
	_pruefe("Kamera_" + titel,root.get_camera_3d() == kamera,kamera.global_position)
	await _foto(titel)
	alt.make_current()
	kamera.queue_free()
	welt.karte.show()
	welt.hud.show()


func _tab(an: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_TAB
	e.physical_keycode = KEY_TAB
	e.pressed = an
	Input.parse_input_event(e)


func _wahl(titel: String, grad: float, art: int, erwartet: String) -> void:
	var rad = root.get_node("Waffenrad")
	_tab(true)
	var ende := Time.get_ticks_msec() + 4000
	while not rad.offen and Time.get_ticks_msec() < ende: await process_frame
	var maus := InputEventMouseMotion.new()
	maus.relative = Vector2.UP.rotated(deg_to_rad(grad))*145.0
	Input.parse_input_event(maus)
	for i in 5: await process_frame
	_pruefe(titel + "_Markierung",rad.offen and rad.gewaehlt == art,rad.gewaehlt)
	await _foto(titel)
	_tab(false)
	for i in 5: await process_frame
	var name_waffe: String = welt.spieler.waffe.art_name()
	_pruefe(titel + "_Auswahl",not rad.offen and Engine.time_scale == 1.0 and name_waffe == erwartet,name_waffe)


func _ausruestung() -> void:
	await welt._gehe_zu(Vector3(-1508,22,25))
	var fund = welt.stadt.find_child("Einkaufstasche",true,false)
	_pruefe("Tasche",fund != null,welt.spieler.global_position)
	if fund == null: return
	await welt._gehe_zu(fund.to_global(Vector3(0,0,3.3)))
	welt.kamera.folge_yaw = NAN
	welt.kamera.yaw = fund.global_rotation.y
	welt.kamera.pitch = -0.07
	await _warte(30)
	var konto = root.get_node("Konto")
	_pruefe("Messer_gesperrt",not konto.hat_waffe(9) and fund._messer.visible and fund._hinweis.visible,fund.global_position)
	await _wahl("Faust",207.0,8,"Faust")
	await _wahl("MesserGesperrt",153.0,9,"Faust")
	await _sicht("Tasche",fund.to_global(Vector3(-0.88,1.02,1.26)),fund.to_global(Vector3(0,0.35,0)),48.0)
	var geld: int = konto.geld()
	await welt._gehe_zu(fund.to_global(Vector3(0,0,0.98)))
	await _warte(20)
	_pruefe("Messer_aufgenommen",konto.hat_waffe(9) and konto.geld() == geld and not fund._messer.visible and not fund._hinweis.visible,welt.spieler.global_position)
	await _foto("Aufgenommen")
	await _wahl("MesserFrei",153.0,9,"Messer")
	await _kontakt(fund)


func _kontakt(fund: Node3D) -> void:
	# Die normale Feuertaste über die Pad-Belegung, ohne Mausfang und Vibration.
	var s = welt.spieler
	var nk = root.get_node("Nahkampf")
	var pad = root.get_node("Gamepad")
	var vibriert: bool = pad.vibration
	pad.vibration = false
	pad._setze_aktiv(true)
	await welt._gehe_zu(fund.to_global(Vector3(0,0,4.0)))
	var polizist = load("res://scripts/polizist.gd").new()
	polizist.polizei = welt.polizei
	welt.add_child(polizist)
	polizist.set_physics_process(false)
	polizist.global_position = s.global_position + nk._vorne(s)*1.12
	await _warte(3)
	var schuesse: int = s.waffe.schuesse
	for art in [9,8]:
		s.waehle_waffe(art)
		var name_waffe: String = s.waffe.art_name()
		var vorher: float = polizist.leben
		var zahl: int = nk.treffer
		await physics_frame
		Input.action_press("feuer")
		for i in 6:
			await physics_frame
			if nk.schlag >= 0: break
		Input.action_release("feuer")
		_pruefe(name_waffe+"_Beginn",nk.ziel == polizist and nk.schlag == 0 and polizist.leben == vorher and nk._messer == (art == 9),[nk.schlag,nk.ziel])
		var frist := Time.get_ticks_msec()+3000
		while nk.schlag >= 0 and Time.get_ticks_msec() < frist: await physics_frame
		var abzug: float = vorher-polizist.leben
		_pruefe(name_waffe+"_Kontakt",nk.schlag == -1 and nk.treffer == zahl+1 and abzug == (27.0 if art == 9 else 9.0) and s.waffe.schuesse == schuesse,abzug)
		await create_timer(.65).timeout
	polizist.queue_free()
	pad._setze_aktiv(false)
	pad.vibration = vibriert


func _festnahme() -> void:
	var wagen = welt.auto
	var pol = welt.polizei
	var zuvor: int = pol.festnahmen
	welt._steige_ein(wagen)
	await _warte(15)
	var kamera := Camera3D.new()
	welt.add_child(kamera)
	kamera.look_at_from_position(wagen.to_global(Vector3(-5.1,1.52,2.96)),wagen.to_global(Vector3(-.72,.72,.10)))
	kamera.fov = 46.0
	kamera.make_current()
	welt.hud.hide()
	welt.karte.hide()
	pol.setze_sterne(1)
	var beamter = load("res://scripts/polizist.gd").new()
	beamter.polizei = pol
	welt.add_child(beamter)
	beamter.global_position = pol.fahrerzugriff.halteort(wagen)+Vector3.UP*.08
	var frist := Time.get_ticks_msec()+11000
	var offen := false
	var heraus := false
	while pol.festnahmen == zuvor and Time.get_ticks_msec()<frist:
		await process_frame
		if not offen and pol.fahrerzugriff.zeit > 0.53:
			offen = true
			await _foto("Tuer")
		if not heraus and pol.fahrerzugriff.zeit > 1.28:
			heraus = true
			await _foto("Ausstieg")
	_pruefe("Festnahme",offen and heraus and pol.festnahmen == zuvor+1 and welt.aktuelles_auto == null,[offen,heraus,pol.festnahmen-zuvor])
	if welt.aktuelles_auto: welt._aussteigen()
	pol.setze_sterne(0)
	welt.kamera.aktivieren()
	kamera.queue_free()


func _kartenbild() -> void:
	await _warte(15)
	await _foto("Start")
	welt.karte.schalte_vollkarte(true)
	for i in 4: await process_frame
	await _foto("Karte")
	welt.karte.schalte_vollkarte(false)


func _bewegung() -> void:
	await _kartenbild()
	await _festnahme()
	await welt._gehe_zu(Vector3(-1598.45,27.54,-49.48))
	await _warte(30)
	_pruefe("Haus",is_instance_valid(welt.innen.zuhause),welt.spieler.global_position)
	if is_instance_valid(welt.innen.zuhause):
		var kraft: Dictionary = await load("res://pruefung/krafttraining.gd").pruefe(welt)
		for punkt in kraft: _pruefe(punkt,kraft[punkt],punkt)
	await welt._gehe_zu(welt.hubschrauber.position_jetzt()+Vector3(0,0,5))
	welt.hud.show()
	welt.karte.show()
	welt._einsteigen()
	var flug: Dictionary = await load("res://pruefung/heliflug.gd").pruefe(welt)
	for punkt in flug: _pruefe(punkt,flug[punkt],punkt)
	await _foto("Heli")
	_pruefe("MausFrei",Input.mouse_mode != Input.MOUSE_MODE_CAPTURED,Input.mouse_mode)
	print("BEWEGUNG Ende Fehler=",fehler)
	if "--glas" in OS.get_cmdline_user_args():
		welt._aussteigen()
		await _marktglas(false)
		return
	quit(0 if fehler == 0 else 1)


func _marktglas(vorher: bool) -> void:
	await welt._gehe_zu(Vector3(-1508,22,25))
	var front := welt.stadt.find_child("REWEMarktBreslauerStrasse",true,false) as Node3D
	_pruefe("Markt",front != null,welt.spieler.global_position)
	if front == null:
		quit(1)
		return
	var kamera := Camera3D.new()
	welt.add_child(kamera)
	kamera.look_at_from_position(front.to_global(Vector3(-3.85,1.65,5.1)),front.to_global(Vector3(-2.75,1.62,0.31)))
	kamera.fov = 42.0
	kamera.make_current()
	welt.hud.hide()
	welt.karte.hide()
	await create_timer(3.0).timeout
	for i in 30: await process_frame
	await _foto("Marktglas")
	if not vorher:
		await _spiegelprobe(front,kamera)
	kamera.look_at_from_position(front.to_global(Vector3(0.65,1.63,6.45)),front.to_global(Vector3(8.25,1.98,0.32)))
	kamera.fov = 46.0
	for i in 23: await process_frame
	await _foto("Markttuer")
	_pruefe("MausFrei",Input.mouse_mode != Input.MOUSE_MODE_CAPTURED,Input.mouse_mode)
	print("GLAS Ende Fehler=",fehler)
	quit(0 if fehler == 0 else 1)


func _spiegelprobe(front: Node3D, kamera: Camera3D) -> void:
	# Die Farbtafel steht vollständig hinter der Kamera. Nur der Lichtweg
	# von der Rückseite über das Glas kann die Bildmitte rot färben.
	var vorher := root.get_texture().get_image()
	var taferl := MeshInstance3D.new()
	var quader := BoxMesh.new()
	quader.size = Vector3(12.0,6.0,0.2)
	taferl.mesh = quader
	taferl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rot := StandardMaterial3D.new()
	rot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rot.albedo_color = Color(1.0,0.0,0.0)
	taferl.material_override = rot
	front.add_child(taferl)
	taferl.position = Vector3(-2.0,2.1,10.6)
	var dahinter := true
	for i in 8:
		dahinter = dahinter and kamera.is_position_behind(taferl.to_global(taferl.get_aabb().get_endpoint(i)))
	_pruefe("Tafel_hinter_Kamera",dahinter,taferl.global_position)
	var spiegel = welt.wetter.get("strassenspiegel")
	if spiegel != null:
		spiegel.erneuere()
		for i in 45: await process_frame
		await RenderingServer.frame_post_draw
		var nachher := root.get_texture().get_image()
		var anders := 0
		var zahl := 0
		for x in range(3*vorher.get_width()/8,5*vorher.get_width()/8,4):
			for y in range(3*vorher.get_height()/8,5*vorher.get_height()/8,4):
				var diff := nachher.get_pixel(x,y) - vorher.get_pixel(x,y)
				if diff.r - diff.g > 0.035: anders += 1
				zahl += 1
		_pruefe("Reflex_im_Glas",anders > zahl*0.1,[anders,zahl])
	else:
		_pruefe("Keine_Sonde",false,"Keine Aufnahme")
	taferl.queue_free()
	await process_frame
	if spiegel != null:
		spiegel.erneuere()
		for i in 45: await process_frame


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	create_timer(180,true,false,true).timeout.connect(func():
		print("AUSRUESTUNG Zeitgrenze überschritten")
		quit(1))
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	welt.wetter.stunde = 15.0
	welt.wetter.minuten_je_sekunde = 0
	welt.wetter.regen = 0
	welt.wetter._regen_ziel = 0
	welt.wetter.naesse = 0
	welt.wetter._stelle()
	if "--glas" in args and not "--bewegung" in args:
		if "--vorher-glas" not in args: await _kartenbild()
		await _marktglas("--vorher-glas" in args)
		return
	if "--bewegung" in args:
		await _bewegung()
		return
	await welt._gehe_zu(Vector3(-115,4,125))
	for i in 600:
		await physics_frame
		if i > 50 and welt.stadt._in_arbeit.is_empty(): break
	await _sicht("Ufer1",Vector3(-131,5.3,110),Vector3(-122,3.75,115))
	await _sicht("Ufer2",Vector3(-117,6.0,181),Vector3(-105,3.9,190))
	await _sicht("Ufer3",Vector3(-93,5.7,286),Vector3(-81,3.7,280))
	if not "--nur-ufer" in args:
		for datei in ["fahrerzugriff","sitzreaktion"]:
			var werte: Dictionary = await load("res://pruefung/"+datei+".gd").pruefe(welt)
			for punkt in werte:
				_pruefe(datei+"_"+punkt,werte[punkt],punkt)
		await _ausruestung()
	_pruefe("MausFrei",Input.mouse_mode != Input.MOUSE_MODE_CAPTURED,Input.mouse_mode)
	print("AUSRUESTUNG Ende Fehler=",fehler)
	quit(0 if fehler == 0 else 1)
