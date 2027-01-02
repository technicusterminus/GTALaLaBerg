extends "res://pruefung/alltagstest.gd"
## Druckwelle: Schaden nach Abstand, Ankunft nacheinander, Deckung hinter einer Mauer, Stoß auf den Wagen,
## Taumeln weiter draußen. Mit --bild=PFAD_ und Bildausgabe entstehen Aufnahmen der Front.
const ORT := Vector3(-2140,28.06,200)
const ABSTAENDE := [3.0,5.0,7.0,9.0,13.0]


func _boden(ort: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*6.0,ort+Vector3.DOWN*6.0,1)
	var t: Dictionary = welt.get_world_3d().direct_space_state.intersect_ray(q)
	return t.position if not t.is_empty() else ort


func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	var welle = load("res://scripts/druckwelle.gd")
	welt.polizei.set_physics_process(false)
	welt.hud.hide()
	welt.karte.hide()
	var kamera := Camera3D.new()
	welt.add_child(kamera)
	kamera.fov = 60.0
	kamera.make_current()
	kamera.look_at_from_position(ORT+Vector3(4,5.5,19),ORT+Vector3(1,1.0,0))
	welt.stadt.fokus = kamera
	welt.wetter.stunde = 13.5
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.regen = 0.0
	welt.wetter._regen_ziel = 0.0
	welt.wetter._stelle()
	var frist := Time.get_ticks_msec()+50000
	while not welt.stadt.ist_geladen("S_N5_P0") and Time.get_ticks_msec() < frist: await process_frame
	welt.spieler.setze_auf_boden(ORT+Vector3(0,0,60))
	await _warte(40)
	# 1. Die Kurve selbst: fällt überall, ohne Stufe, und endet am Rand bei null.
	var vor := 1.01
	var steil := 0.0
	for i in 121:
		var a: float = welle.anteil(i*0.1,8.0)
		if a > vor+0.0001: steil = 9.0
		steil = maxf(steil,vor-a)
		vor = a
	_pruefe("Kurve",steil < 0.05 and welle.anteil(0.0,8.0) > 0.99 and welle.anteil(12.0,8.0) == 0.0,[steil,welle.anteil(4.0,8.0),welle.anteil(8.0,8.0)])
	# 2. Wagen im Kreis in wachsendem Abstand, einer hinter einer Mauer, der eigene freistehend.
	var wagen: Array = []
	for i in ABSTAENDE.size()+1:
		var d: float = ABSTAENDE[i] if i < ABSTAENDE.size() else 5.0
		var w = load("res://scripts/verkehrsauto.gd").new()
		w.modell = "klein"
		welt.add_child(w)
		w.set_physics_process(false)
		var winkel := i*TAU/6.0
		w._setze_transform(_boden(ORT+Vector3(cos(winkel),0,sin(winkel))*(d+1.5))+Vector3.UP*0.02,PI/2-winkel)
		wagen.append(w)
	var mauer := StaticBody3D.new()
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	form.shape.size = Vector3(0.3,3.0,6.0)
	mauer.add_child(form)
	welt.add_child(mauer)
	var w5 := 5*TAU/6.0
	mauer.look_at_from_position(_boden(ORT)+Vector3(cos(w5)*2.6,1.5,sin(w5)*2.6),_boden(ORT)+Vector3(-sin(w5)*50,1.5,cos(w5)*50))
	var a = welt.auto
	a.global_position = _boden(ORT+Vector3(-4.6,0,2.7))+Vector3.UP*0.7
	a.linear_velocity = Vector3.ZERO
	await _warte(90)
	var start: Vector3 = a.global_position
	var vorher: float = a.leben
	var mitte := _boden(ORT)+Vector3.UP*0.6
	# So ruft es auch der brennende Wagen auf: Feuerball und Welle zusammen.
	load("res://scripts/effekte.gd").explosion(self,mitte-Vector3.UP*0.3)
	welle.zuende(self,mitte,115.0,7.0,[])
	var ankunft := {}
	var hoch := 0.0
	var schnell := 0.0
	var takt := 0
	for i in 110:
		await physics_frame
		takt += 1
		for k in wagen.size():
			if not ankunft.has(k) and wagen[k].leben < 100.0: ankunft[k] = takt
		hoch = maxf(hoch,a.global_position.y-start.y)
		schnell = maxf(schnell,a.linear_velocity.length())
		if i in [1,4,8,13,24,60]: await _foto("%d_welle" % i)
	var schaden: Array = wagen.map(func(w): return snappedf(100.0-w.leben,0.1))
	_pruefe("Abnahme",schaden[0] > schaden[1] and schaden[1] > schaden[2] and schaden[2] > schaden[3] and schaden[3] > 0.0 and schaden[4] == 0.0,schaden)
	_pruefe("Deckung",schaden[5] < schaden[1]*0.4,[schaden[5],schaden[1]])
	_pruefe("Ankunft",ankunft.get(0,99) < ankunft.get(2,0) and (ankunft.get(2,99) < ankunft.get(3,0) or bild != ""),ankunft)
	_pruefe("Stoss",schnell > 1.5 and hoch > 0.05 and a.global_position.distance_to(mitte) > start.distance_to(mitte),[schnell,hoch,vorher-a.leben])
	await _warte(200)
	_pruefe("Wagen_steht",a.global_position.distance_to(start) < 14.0 and a.linear_velocity.length() < 1.0,[a.global_position-start,a.global_basis.y.y])
	# 3. Menschen: nah fliegen sie, weiter draußen taumeln sie nur.
	var leute: Array = []
	for abstand in [3.0,14.5]:
		var p = load("res://scripts/passant.gd").new()
		welt.add_child(p)
		p.set_physics_process(false)
		p.global_position = _boden(ORT+Vector3(-30-abstand,0,0))
		leute.append(p)
	await _warte(20)
	welle.zuende(self,_boden(ORT+Vector3(-30,0,0))+Vector3.UP*0.6,115.0,7.0,[])
	await _warte(30)
	_pruefe("Menschen",leute[0].leben < 90.0 and leute[0]._stolpert_bis > leute[0]._jetzt()+1.0 and leute[1].leben == 100.0 and leute[1].in_panik(),
			[leute[0].leben,leute[1].leben,leute[1].in_panik()])
	await _warte(60)
	_pruefe("Kamera_ruhig",absf(kamera.h_offset)+absf(kamera.v_offset) < 0.0001,[kamera.h_offset,kamera.v_offset])
	print("DRUCKWELLE Ende Fehler=",fehler)
	quit(mini(fehler,1))
