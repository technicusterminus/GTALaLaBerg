extends Node
## Der Fahrer im Test nutzt dieselben Aktionen wie die Tastatur.
const Ring := preload("res://ort/ring.gd")
var welt
var a
var bild := ""
var fehler := 0
var pruefungen := 0


func _pruefe(titel: String,gut: bool,wert: Variant) -> void:
	pruefungen += 1
	if not gut:
		fehler += 1
	print("WERK ",titel," ", "ok " if gut else "FEHLT ",wert)


func _warte(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _foto(name: String) -> void:
	if bild.is_empty():
		return
	await RenderingServer.frame_post_draw
	var foto := get_viewport().get_texture().get_image()
	if foto.save_png(bild+name+".png")!=OK:
		fehler += 1


func _los() -> void:
	for aktion: String in ["gas","bremse","links","rechts","handbremse","rueckblick","zuruecksetzen"]:
		Input.action_release(aktion)


func _neu() -> void:
	_los()
	Input.action_press("zuruecksetzen")
	await _warte(3)
	_los()
	await _warte(45)


func _tempo() -> float:
	return a.linear_velocity.slide(Vector3.UP).length()*3.6


func _beschleunige() -> int:
	Input.action_press("gas")
	for i in 550:
		await get_tree().physics_frame
		if _tempo()>=50:
			Input.action_release("gas")
			return i+1
	_los()
	return 550


func start(w) -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		get_tree().quit(2)
		return
	welt = w
	a = w.auto
	for arg in args:
		if arg.begins_with("--bild="):
			bild = arg.trim_prefix("--bild=")
	await _warte(63)
	if "--fpsmessung" in args:
		await _leistung()
	else:
		var stand: Vector3 = a.global_position
		await _foto("Start")
		var blick := Camera3D.new()
		w.add_child(blick)
		blick.global_position = a.global_position+Vector3(-4.3,1.15,5.2)
		blick.fov = 43
		blick.look_at(a.global_position+Vector3.UP*0.52)
		blick.make_current()
		await _foto("Profil")
		w.kamera.make_current()
		blick.queue_free()
		Input.action_press("rueckblick")
		await _warte(3)
		await _foto("Front")
		_los()
		await _warte(300)
		var kontakt := 0
		for rad in a.raeder:
			if rad.is_in_contact():
				kontakt += 1
		_pruefe("Stand",kontakt==4 and stand.distance_to(a.global_position)<0.2,[kontakt,stand,a.global_position])
		var zeit := float(await _beschleunige())/60.0
		_pruefe("Antritt",zeit>=3.0 and zeit<=7.0,[zeit,_tempo(),a.global_position])
		_pruefe("Tacho",absf(w.get_node("Instrumente").tempo-_tempo())<2.0 and a.gang>1 and a.drehzahl>2400,[w.get_node("Instrumente").tempo,a.gang,a.drehzahl])
		var anfang := _tempo()
		var p: Vector3 = a.global_position
		await _warte(60)
		_pruefe("Ausrollen",_tempo()<anfang and a.global_position.distance_to(p)>11.0,[_tempo(),a.global_position.distance_to(p)])
		await _beschleunige()
		p = a.global_position
		Input.action_press("bremse")
		await _warte(4)
		_pruefe("Bremslicht",a.bremst,a.bremst)
		_foto("Bremsen")
		for i in 220:
			await get_tree().physics_frame
			if _tempo()<0.8:
				break
		var weg := p.distance_to(a.global_position)
		_pruefe("Bremsweg",weg>=8.0 and weg<=22.0 and not a.rueckwaerts,[weg,_tempo()])
		p = a.global_position
		await _warte(149)
		_pruefe("Rueckwaerts",a.rueckwaerts and a.global_position.z>p.z+3.0,a.global_position.z-p.z)
		for seite: String in ["links","rechts"]:
			await _neu()
			_pruefe("Reset",a.global_position.distance_to(a.START)<0.12 and _tempo()<0.5,[a.global_position,_tempo()])
			await _beschleunige()
			Input.action_press(seite,0.64)
			var winkel := 0.0
			for i in 26:
				await get_tree().physics_frame
				winkel = maxf(winkel,absf(rad_to_deg(asin(a.global_basis.x.y))))
			var drehung: float = rad_to_deg(a.rotation.y)
			_pruefe(seite,winkel>=1.0 and winkel<14.0 and drehung*(1 if seite=="links" else -1)>4.0,[winkel,drehung])
			Input.action_press("handbremse")
			var drift := 0.0
			for i in 42:
				await get_tree().physics_frame
				drift = maxf(drift,a.schlupf)
				if i==17:
					_foto("Drift"+seite)
			_los()
			await _warte(33)
			_pruefe("Drift_"+seite,drift>8.0 and is_equal_approx(a.raeder[2].wheel_friction_slip,a.GRIFF) and a.global_basis.y.y>0.86,[drift,a.raeder[2].wheel_friction_slip,a.global_position])
		_pruefe("Reifenspuren",w.spur.multimesh.visible_instance_count>10,w.spur.multimesh.visible_instance_count)
		_pruefe("Motor",a.klang.erzeugt>2048 and a.klang.spitze>0.05 and a.klang.spitze<1.0,[a.klang.erzeugt,a.klang.spitze])
		await _neu()
		if not "--kurz" in args:
			await _runde()
	_pruefe("Maus_frei",Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,Input.mouse_mode)
	print("WERK ENDE pruefungen=",pruefungen," fehler=",fehler)
	get_tree().quit(0 if fehler==0 else 1)


func _lenke(m: float) -> void:
	var blick := 9.0+_tempo()*0.06
	var lokal: Vector3 = a.to_local(Ring.punkt(m+blick,1.5))
	var soll := atan(5.62*lokal.x/(blick*blick))
	var faktor := lerpf(0.55,0.088,smoothstep(0.0,96.0,_tempo()))
	_los()
	if absf(soll)>0.001:
		Input.action_press("rechts" if soll>0.0 else "links",minf(1.0,absf(soll)/faktor))
	if _tempo()<58.0:
		Input.action_press("gas",minf(1.0,(60.0-_tempo())*0.26))


func _weiter(m: float) -> float:
	var vor := (Ring.mitte(m+0.3)-Ring.mitte(m-0.3)).normalized()
	var plus: float = (a.global_position-Ring.mitte(m)).dot(vor)
	return m+clampf(plus,-0.5,0.65)


func _runde() -> void:
	var m := 29.0
	var max_seite := 0.0
	var fotos := [98,254,338,504,620,820]
	for i in 5200:
		m = _weiter(m)
		max_seite = maxf(max_seite,Ring.mitte(m).distance_to(a.global_position))
		_lenke(m)
		if not fotos.is_empty() and m>=fotos[0]:
			_foto("Ring%d"%fotos.pop_front())
		if m>=29+Ring.LAENGE or max_seite>7.72:
			break
		if i%600==0:
			print("WERK Runde ",[m,a.global_position,_tempo()])
		await get_tree().physics_frame
	_los()
	_pruefe("Runde",m>=29+Ring.LAENGE and max_seite<5.4,[m-29,max_seite,a.global_position])
	await _neu()
	Input.action_press("gas")
	await _warte(174)
	Input.action_press("rechts")
	var aussen := -100.0
	for i in 84:
		await get_tree().physics_frame
		aussen = maxf(aussen,a.global_position.x)
	_los()
	_pruefe("Leitplanke",aussen> -94.45 and aussen< -92.9 and a.global_position.x< -93.0 and a.global_position.x> -95.0 and a.global_basis.y.y>0.75,[aussen,a.global_position])


func _leistung() -> void:
	var m := 29.0
	var werte: Array[float] = []
	var zeit := Time.get_ticks_usec()
	var startbild := Engine.get_frames_drawn()
	while werte.size()<27:
		m = _weiter(m)
		_lenke(m)
		await get_tree().physics_frame
		var jetzt := Time.get_ticks_usec()
		var sek := float(jetzt-zeit)/1e6
		if sek<1.0:
			continue
		var gerendert := Engine.get_frames_drawn()
		var fps := (gerendert-startbild)/sek
		werte.append(fps)
		print("WERK FPS ",[werte.size(),snappedf(fps,0.01),m,_tempo(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		startbild = gerendert
		zeit = jetzt
	_los()
	werte = werte.slice(5)
	var mittel: float = werte.reduce(func(summe: float,x: float):return summe+x,0.0)/werte.size()
	print("WERK LEISTUNG ",[get_viewport().size,werte.min(),mittel,werte.max(),m,DisplayServer.window_get_vsync_mode()])
