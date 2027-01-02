extends RefCounted
## Gemeinsame Kellerprüfung. Der Bildlauf startet mit ausruestung.gd --bewegung.


static func _warte(welt, t, bis: float) -> void:
	if "--rauchtest" in OS.get_cmdline_user_args():
		# Nur die Trainingszeit in festen Schritten vorziehen. Der Weg der
		# Spielfigur bleibt kollisionsgeprüft, der normale Weltlauf unangetastet.
		t.set_physics_process(false)
		var s: Spieler = welt.spieler
		const DT := 1.0/30.0
		for i in 270:
			if not t.aktiv or t.zeit>=bis: break
			t._physics_process(DT)
			if t.aktiv and s._gang.zug.is_finite():
				s.move_and_collide(s._gang.zug*DT)
				s._gang.drehe(s._koerper,s._gang.zug,Vector3.ZERO,DT)
	else:
		var ende := Time.get_ticks_msec()+9000
		while t.aktiv and t.zeit<bis and Time.get_ticks_msec()<ende:
			await welt.get_tree().physics_frame
	# Die Gelenkstellungen und den Griff am wirklichen Skelett ablesen.
	for i in 2: await welt.get_tree().process_frame


static func _bild(welt, titel: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bild="):
			await RenderingServer.frame_post_draw
			var pfad := arg.trim_prefix("--bild=")+"Kraft"+titel+".png"
			return welt.get_viewport().get_texture().get_image().save_png(pfad)==OK
	return true


static func pruefe(welt) -> Dictionary:
	var s: Spieler = welt.spieler
	var t = welt.innen.training
	var keller := welt.innen.zuhause.nah.get_node("Keller") as Node3D
	var ort := s.global_transform
	var blick := s._koerper.rotation.y
	var konto = welt.get_node("/root/Konto")
	var ausdauer: float = konto._stand.ausdauer
	var sichtbar := s.waffe.visible
	var verstaut := s._weggesteckt
	var werte := {}
	var paar: Array[Node3D] = [keller.get_node("Kurzhantel0") as Node3D,keller.get_node("Kurzhantel1") as Node3D]
	var ablage := [paar[0].position,paar[1].position]
	s.global_position = keller.to_global(Vector3(0.35,0.07,2.4))
	s.velocity = Vector3.ZERO
	for i in 12: await welt.get_tree().physics_frame
	welt.innen.wechsle(s)
	werte.kraft_start = t.aktiv and s.gesperrt and not s.waffe.visible
	var hoehen := PackedFloat32Array()
	var fehler := 0.0
	var bilder := true
	var gesicht := true
	for lage: Array in [[3.02,"Stand"],[3.99,"Heben"],[7.33,"Stemmen"]]:
		await _warte(welt,t,lage[0])
		if not t.aktiv or t.zeit<lage[0]: break
		gesicht = gesicht and t._kamera.current and s._figur.is_visible_in_tree()
		for i in 2:
			fehler = maxf(fehler,paar[i].global_position.distance_to(t._pose.griff[i]))
			gesicht = gesicht and paar[i].is_visible_in_tree() and t._kamera.is_position_in_frustum(paar[i].global_position)
		hoehen.append(minf(paar[0].position.y,paar[1].position.y))
		bilder = (await _bild(welt,lage[1])) and bilder
	werte.kraft_sicht = hoehen.size()==3 and gesicht and bilder
	werte.kraft_griff = hoehen.size()==3 and fehler<0.003
	werte.kraft_heben = hoehen.size()==3 and hoehen[1]-hoehen[0]>0.31
	werte.kraft_stemmen = hoehen.size()==3 and hoehen[2]-hoehen[1]>0.26
	werte.kraft_keine_vorleistung = is_equal_approx(konto._stand.ausdauer,ausdauer)
	await _warte(welt,t,20.0)
	werte.kraft_abgelegt = not t.aktiv and paar[0].position==ablage[0] and paar[1].position==ablage[1]
	werte.kraft_wertung = is_equal_approx(konto._stand.ausdauer,minf(1000.0,ausdauer+15.0))
	var nachher: float = konto._stand.ausdauer
	welt.innen.wechsle(s)
	await _warte(welt,t,1.58)
	var aufgenommen: bool = t.aktiv and paar[0].position.distance_to(ablage[0])>0.08
	var e := InputEventAction.new()
	e.action = "ansprechen"
	e.pressed = true
	Input.parse_input_event(e)
	await welt.get_tree().process_frame
	e = InputEventAction.new()
	e.action = "ansprechen"
	Input.parse_input_event(e)
	await _warte(welt,t,20.0)
	werte.kraft_abbruch = aufgenommen and t.abbruch and not t.aktiv and is_equal_approx(nachher,konto._stand.ausdauer) \
			and paar[0].position==ablage[0] and paar[1].position==ablage[1]
	werte.kraft_frei = s.kann_interagieren() and s.waffe.visible==sichtbar and s._weggesteckt==verstaut \
			and s._gang.zug==Vector3.INF and s._gang.blick==Vector3.ZERO and welt.kamera._kamera.current
	if t.aktiv: t._beenden(false)
	konto._stand.ausdauer = ausdauer
	s.global_transform = ort
	s._koerper.rotation.y = blick
	s.velocity = Vector3.ZERO
	print("KRAFT Höhen ",hoehen," Griffabweichung ",fehler," Ausdauer ",ausdauer," -> ",nachher," ",werte)
	return werte
