extends "res://pruefung/alltagstest.gd"
## Zuerst eine vorgegebene Wagenbewegung für die Kontaktmessung, danach
## dieselbe Fahrtrichtung mit echter Wegverfolgung und Fußgängerbremse.
const ORT := Vector3(-2140,28.06,200)
var s
var kamera: Camera3D
var vorher := "--vorher" in OS.get_cmdline_user_args()


func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null:
		await physics_frame
	s = welt.spieler
	welt.polizei.set_physics_process(false)
	welt.hud.hide()
	welt.karte.hide()
	kamera = Camera3D.new()
	welt.add_child(kamera)
	kamera.fov = 46.0
	kamera.make_current()
	kamera.position = ORT+Vector3(3.2,2.1,8.2)
	kamera.look_at(ORT+Vector3.UP)
	welt.stadt.fokus = kamera
	welt.wetter.stunde = 13.5
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.regen = 0.0
	welt.wetter._regen_ziel = 0.0
	welt.wetter._stelle()
	var frist := Time.get_ticks_msec()+50000
	while not welt.stadt.ist_geladen("S_N5_P0") and Time.get_ticks_msec()<frist:
		await process_frame
	s.setze_auf_boden(ORT)
	await _warte(72)
	_pruefe("Stand",s.is_on_floor() and s.global_position.distance_to(ORT)<1.0,s.global_position)
	await _fahrt("Ruhe",0.0,0.0,0.0)
	await _fahrt("Entfernen",-8.0,0.0,0.0)
	await _fahrt("Stockwerk",11.0,0.0,2.25)
	await _fahrt("Streife",10.0,0.0,0.0)
	await _fahrt("Vorbei",11.0,1.9,0.0)
	await _fahrt("Stoss",2.8,0.0,0.0)
	await _fahrt("Wurf",16.0,0.0,0.0)
	if not vorher:
		await _verkehr(false)
		await _verkehr(true)
		await _verkehr(true,true)
	_pruefe("Maus_frei",Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,Input.mouse_mode)
	print("ANPRALL Ende vorher=",vorher," fehler=",fehler)
	quit(0 if vorher or fehler==0 else 1)


func _verkehr(spaet: bool, letzter := false) -> void:
	# Ohne andere Fahrzeuge auf der Spur, ohne seitliche Ausweichspur.
	# Die KI steuert Fahrt, Bremsung und Richtung ab dem ersten Takt selbst.
	welt.kamera.yaw = 0.0
	welt.kamera.folge_yaw = NAN
	s.setze_auf_boden(ORT+Vector3.BACK*(2.4 if spaet else 0.0))
	s.leben = 5.0 if letzter else 100.0
	var besuche: int = s.krankenhausbesuche
	await _warte(40)
	var start: Vector3 = s.global_position
	var mitte := Vector3(ORT.x,start.y+0.32,ORT.z)
	var wagen = load("res://scripts/verkehrsauto.gd").new()
	wagen.modell = "klein"
	wagen.tempo_ms = 12.0
	wagen.weg.setze(PackedVector3Array([mitte-Vector3.RIGHT*21.0,mitte+Vector3.RIGHT*65.0]),false)
	wagen.weg.halten = true
	wagen.spurversatz = PackedFloat32Array([0.0,0.0])
	wagen.spurrand = PackedFloat32Array([0.0,0.0])
	welt.add_child(wagen)
	var eingabe := false
	var abstand := INF
	var anfahrt := 0.0
	var aufprall := 0.0
	var flug := 0.0
	var schaden := 0
	var leben: float = s.leben
	var stopp := 0
	for i in 5*Engine.physics_ticks_per_second:
		await physics_frame
		var rest: float = start.x-wagen.position_jetzt().x
		var tempo: float = wagen.geschwindigkeit_ms().x
		abstand = minf(abstand,rest)
		anfahrt = maxf(anfahrt,tempo)
		if spaet and not eingabe and rest<=9.4:
			eingabe = true
			Input.action_press("rennen")
			Input.action_press("vorwaerts")
		if s.leben<leben:
			leben = s.leben
			schaden += 1
			aufprall = tempo
		if eingabe and (schaden>0 or s.global_position.z<ORT.z-0.8):
			Input.action_release("rennen")
			Input.action_release("vorwaerts")
		if s._figur.liegt():
			flug = maxf(flug,s._figur._becken.global_position.x-start.x)
		kamera.position = s.global_position+Vector3(2.5,2.5,8.0)
		kamera.look_at(s.global_position+Vector3.UP)
		if not spaet:
			stopp = stopp+1 if anfahrt>6.0 and absf(tempo)<0.15 else 0
			if stopp>=24:
				break
	Input.action_release("rennen")
	Input.action_release("vorwaerts")
	if letzter:
		_pruefe("KI_Letzter_Wurf",schaden==1 and flug>1.0 and s.krankenhausbesuche==besuche+1 and s.leben==100.0 and not s._figur.liegt(),[schaden,flug,s.krankenhausbesuche])
	elif spaet:
		_pruefe("KI_Spaet",eingabe and anfahrt>8.0 and schaden==1 and aufprall>=4.5 and flug>1.0,[anfahrt,schaden,aufprall,flug])
		_pruefe("KI_Aufstehen",s.is_on_floor() and s.kann_interagieren() and s.waffe.visible,s.global_position-start)
	else:
		_pruefe("KI_Stopp",schaden==0 and anfahrt>6.0 and stopp>=24 and abstand>2.5 and abstand<8.0,[anfahrt,abstand,stopp,schaden])
		await _foto("KIStopp")
	wagen.queue_free()
	await _warte(4)


func _fahrt(titel: String, tempo: float, seite: float, hoehe: float) -> void:
	s.setze_auf_boden(ORT)
	s.leben = 100.0
	await _warte(24)
	var start: Vector3 = s.global_position
	var wurf := titel=="Wurf"
	var stoss := titel=="Stoss"
	var wagen = load("res://scripts/verkehrsauto.gd").new()
	wagen.polizei = titel=="Streife"
	wagen.modell = "klein"
	welt.add_child(wagen)
	wagen.set_physics_process(false)
	var x := -2.6 if tempo<=0 else -5.0
	var ort := start+Vector3(x,hoehe+0.32,seite)
	wagen._setze_transform(ort,0.0)
	await _warte(3)
	var maximal := 0.0
	var vor := 0.0
	var anzahl := 0
	var seit := -1
	var waffe_weg := true
	var leben: float = s.leben
	var takt := Engine.physics_ticks_per_second
	var bilder := {"Kontakt":1,"Flug":takt/3,"Sinken":takt*2/3}
	for i in (takt*5 if wurf else (takt*3 if stoss else takt)):
		await physics_frame
		var schritt := tempo/takt
		if stoss:
			schritt = minf(schritt,maxf(0.0,start.x-2.33-ort.x))
		ort.x += schritt
		wagen._geschwindigkeit = Vector3.RIGHT*schritt*takt
		wagen._setze_transform(ort,0.0)
		if s.leben<leben:
			anzahl += 1
			leben = s.leben
			if seit<0:
				seit = 0
		if seit>=0:
			seit += 1
		var pos: Vector3 = s.global_position
		if s._figur.liegt():
			var becken: Vector3 = s._figur._becken.global_position
			maximal = maxf(maximal,becken.y-start.y-0.9)
			vor = maxf(vor,becken.x-start.x)
			waffe_weg = waffe_weg and not s.waffe.visible
		else:
			maximal = maxf(maximal,pos.y-start.y)
			vor = maxf(vor,pos.x-start.x)
		if wurf:
			kamera.position = pos+Vector3(2.5,2.5,8.0)
			kamera.look_at(pos+Vector3.UP)
			for name: String in bilder:
				if seit == bilder[name]:
					await _foto(name)
		if stoss and seit==5:
			await _foto("Stoss")
	wagen.queue_free()
	await _warte(10)
	var weg: Vector3 = s.global_position-start
	_pruefe(titel+"_Treffer",anzahl==(1 if wurf or stoss else 0),[anzahl,leben,vor,maximal])
	if wurf:
		_pruefe("Flug",vor>2.0 and vor<22.0 and maximal>0.38 and maximal<3.0 and waffe_weg,[vor,maximal,waffe_weg])
		_pruefe("Landung",weg.x>1.0 and absf(weg.x-vor)<2.0 and s.is_on_floor() and s.kann_interagieren() and s.waffe.visible,weg)
		await _foto("Landung")
		var hier: Vector3 = s.global_position
		Input.action_press("vorwaerts")
		await _warte(45)
		Input.action_release("vorwaerts")
		_pruefe("Weitergehen",hier.distance_to(s.global_position)>1.0,s.global_position)
	elif stoss:
		_pruefe("Leichter_Stoss",vor>0.03 and maximal<0.24 and s.kann_interagieren(),[vor,maximal])
