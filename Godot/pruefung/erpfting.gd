extends "res://pruefung/fahren.gd"
## --spielbeginn=frei --bild=<Präfix> und optional --vorher.
## Die Fahrten passieren genau dieselbe Grenze in beiden Richtungen.
const KANTE := Vector3(-2165,43.397,1980.3)
const HIN := Vector3(-1,0,0.8)
const ABSATZ := Vector3(-1792.89,32.59,1753.41)
const AUSWAERTS := Vector3(-67.1,0,47.4)
var kamera: Camera3D
var vorher := "--vorher" in OS.get_cmdline_user_args()


func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args() or not "--kein-mausfang" in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec()+90000
	while welt.auto == null and Time.get_ticks_msec()<frist:
		await physics_frame
	if welt.auto == null:
		quit(1)
		return
	welt.polizei.set_physics_process(false)
	welt.hud.hide()
	welt.karte.hide()
	kamera = Camera3D.new()
	welt.add_child(kamera)
	kamera.global_position = KANTE+Vector3(10,4,-1)
	kamera.look_at(KANTE)
	kamera.make_current()
	welt.stadt.fokus = kamera
	welt.wetter.stunde = 13.5
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.regen = 0.0
	welt.wetter._regen_ziel = 0.0
	welt.wetter._stelle()
	frist = Time.get_ticks_msec()+40000
	while not welt.stadt.ist_geladen("S_N5_P3") and Time.get_ticks_msec()<frist:
		await process_frame
	await _takte(95)
	var sprung := 0.0
	var welle := 0.0
	var stichproben := 0
	for z: float in [-2.5,0.0,2.5]:
		var punkt := KANTE+Vector3.BACK*z
		var h1 := _asphalt(punkt+Vector3.RIGHT*0.02)
		var h2 := _asphalt(punkt+Vector3.LEFT*0.02)
		sprung = maxf(sprung,absf(h1-h2))
		print("ERPFTING Naht ",[punkt,h1,h2])
	for i in range(-24,105):
		var ort := KANTE+HIN*i
		var y := _asphalt(ort)
		if is_finite(y):
			stichproben += 1
	# Vergleich der zwei Senken und des Rückens auf der Asphaltachse.
	for stelle in [Vector2(-2496,2225.5),Vector2(-2576,2279.7),Vector2(-2676,2322.3)]:
		var steigung := 0.71 if stelle.x> -2530 else (0.59 if stelle.x> -2610 else 0.24)
		var p := Vector3(stelle.x,48.0,stelle.y)
		var schritt := Vector3(-40,0,40*steigung)
		var y: float = welt.sued.grund(p)
		var mittel: float = (welt.sued.grund(p+schritt)+welt.sued.grund(p-schritt))*0.5
		print("ERPFTING Profil ",[stelle,y,mittel])
		welle = maxf(welle,absf(y-mittel))
	_check("Naht",sprung<0.015 and stichproben==129,str([sprung,stichproben]))
	_check("Bodenwelle",welle<0.48,str(welle))
	await _foto("Anschluss")
	var a = welt.auto
	welt._steige_ein(a)
	await _fahrt(a,HIN.normalized(),"Hin")
	await _fahrt(a,-HIN.normalized(),"Zurueck")
	kamera.global_position = ABSATZ+AUSWAERTS.normalized()*8.0+Vector3.UP*1.6
	kamera.look_at(ABSATZ+Vector3.UP*0.5)
	kamera.make_current()
	welt.stadt.fokus = kamera
	frist = Time.get_ticks_msec()+40000
	while not welt.stadt.ist_geladen("S_N4_P3") and Time.get_ticks_msec()<frist:
		await process_frame
	await _takte(30)
	var richtung := AUSWAERTS.normalized()
	var quer := richtung.cross(Vector3.UP)
	var stufe := 0.0
	for spur: float in [-2.0,0.0,2.0]:
		var ort := ABSATZ+quer*spur
		var alt := _asphalt(ort-richtung*2.0)
		for i in range(-7,9):
			var neu := _asphalt(ort+richtung*(0.25*i))
			stufe = maxf(stufe,absf(neu-alt)) if is_finite(neu) and is_finite(alt) else INF
			alt = neu
	_check("Betonabsatz",stufe<0.035,str(stufe))
	await _foto("Absatz")
	await _fahrt(a,-richtung,"Stadteinwaerts",ABSATZ)
	await _fahrt(a,richtung,"Stadtauswaerts",ABSATZ)
	_check("Maus_frei",Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,str(Input.mouse_mode))
	print("ERPFTING Ende vorher=",vorher," fehler=",fehler)
	quit(0 if vorher or fehler==0 else 1)


func _asphalt(p: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*3.0,p-Vector3.UP*6.0,1,[welt.auto.get_rid()])
	var hit := kamera.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if not hit.is_empty() else INF


func _fahrt(a, vor: Vector3, titel: String, mitte: Vector3 = KANTE) -> void:
	var start := mitte-vor*27.0
	start.y = _asphalt(start)+0.62
	if not start.is_finite():
		_check(titel,false,"Kein Boden am Start")
		return
	_los()
	await _versetze(a,Transform3D(Basis.looking_at(vor),start))
	await _takte(45)
	var weg := 0.0
	var hub := 0.0
	var boden := 4
	var foto := false
	var anschlag := false
	var ende := _vor(a)
	Input.action_press("vorwaerts")
	for i in 8*Engine.physics_ticks_per_second:
		await physics_frame
		var p: Vector3 = a.global_position
		var delta := (p-start).dot(vor)
		weg = maxf(weg,delta)
		kamera.position = p-vor*7.2+Vector3.UP*3.5
		kamera.look_at(p+vor*3.0)
		kamera.make_current()
		if delta>18.0:
			hub = maxf(hub,absf(a.linear_velocity.y))
			# Vergleichsversionen vor Einführung der Randbremse kennen dieses Feld nicht.
			if not vorher or "_randbremse" in a:
				anschlag = anschlag or a._randbremse
			var kontakt := 0
			for rad: VehicleWheel3D in a._raeder:
				if rad.is_in_contact():
					kontakt += 1
			boden = mini(boden,kontakt)
		if delta>=25.0 and not foto:
			await _foto(titel)
			foto = true
		if delta>54.0:
			break
	ende = _vor(a)
	_los()
	_check(titel,weg>=54.0 and ende>5.0 and not anschlag and boden>=2 and hub<1.6,str([weg,ende,hub,boden,anschlag]))
