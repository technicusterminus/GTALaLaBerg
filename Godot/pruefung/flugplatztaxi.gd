extends "res://pruefung/alltagstest.gd"
## Freier Spielstart, reguläre Einstiegstaste, kein Fund und keine Missionshilfe.

func _einsteigen() -> void:
	var taste := InputEventAction.new()
	taste.action = "einsteigen"
	taste.pressed = true
	welt._unhandled_input(taste)


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args and "--spielbeginn=frei" in args):
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	var frist := Time.get_ticks_msec()+120000
	while welt.auto == null and Time.get_ticks_msec()<frist:
		await process_frame
	if welt.auto==null:
		quit(1)
		return
	await _warte(72)
	var taxi = welt.flugplatztaxi
	var s = welt.spieler
	var heli = welt.hubschrauber
	var konto = root.get_node("Konto")
	var start: Vector3 = s.global_position
	var stand: Vector3 = taxi.wagen.position_jetzt()
	_pruefe("Stand",stand.distance_to(start)>5 and stand.distance_to(start)<9 and not taxi.nah() and taxi.wagen._am_lenkrad.visible,stand)
	_pruefe("Ohne_Schluessel",not konto.hat_fund(konto.Fund.ROTOR) and not heli.gesperrt_fuer_spieler(),heli.sperrtext())
	await welt._gehe_zu(heli.position_jetzt()+Vector3(0,0,5))
	await _warte(25)
	var h: float = heli.position_jetzt().y
	_einsteigen()
	await _warte(25)
	_pruefe("Rettungsheli",welt.aktuelles_sonder==heli,heli.position_jetzt())
	Input.action_press("springen")
	await _warte(128)
	Input.action_release("springen")
	var hub: float = heli.position_jetzt().y-h
	_pruefe("Abheben",hub>8.0,hub)
	await _foto("Abheben")
	for i in 750:
		await physics_frame
		if heli.position_jetzt().y<=h+0.18: break
	await _warte(36)
	_einsteigen()
	await _warte(20)
	_pruefe("Aussteigen",welt.aktuelles_sonder==null and s.kann_interagieren(),s.global_position)
	if welt.aktuelles_sonder!=null:
		quit(1)
		return
	await welt._gehe_zu(start)
	welt.kamera.yaw = -2.72
	welt.kamera.folge_yaw = NAN
	welt.kamera.pitch = -0.21
	await _warte(35)
	await _foto("Stand")
	s.setze_auf_boden(stand+Vector3(-2.2,0,0))
	await _warte(36)
	var geld: int = konto.geld()
	_pruefe("Fahrziel",taxi.nah() and welt.hud.hinweis.contains("Flugplatz"),welt.hud.hinweis)
	await _foto("Taxi")
	_einsteigen()
	await _warte(62)
	_einsteigen()
	_pruefe("Fahrgast",taxi.unterwegs and s.gesperrt and taxi.wagen.position_jetzt().distance_to(stand)>0.6,taxi.wagen.position_jetzt())
	await _foto("Abfahrt")
	for i in 850:
		await physics_frame
		if not taxi.unterwegs:break
	await _warte(56)
	var feld = welt.sued
	var lage: Vector3 = s.global_position
	_pruefe("Vorfeld",taxi.abgesetzt and not taxi.unterwegs and s.is_on_floor() and s.kann_interagieren() and welt.aktuelles_sonder==null and not feld.kurs.uebung,lage)
	_pruefe("Gratis",welt.polizei.sterne==0 and konto.geld()==geld,konto.geld())
	_pruefe("Maus_frei",Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,Input.mouse_mode)
	await _foto("Ankunft")
	if feld.flugzeuge.size()==2:
		var rot = feld.flugzeuge[0]
		_pruefe("Schulplatz",lage.distance_to(rot.position_jetzt())<welt.SONDER_M and not feld.flugzeuge[0].gesperrt_fuer_spieler() and feld.flugzeuge[1].gesperrt_fuer_spieler(),lage.distance_to(rot.position_jetzt()))
		_einsteigen()
		await _warte(18)
		_pruefe("Schulmaschine",welt.aktuelles_sonder==rot,welt.aktuelles_sonder)
	else:
		_pruefe("Schulplatz",false,feld.flugzeuge.size())
	print("FLUGPLATZTAXI Ende fehler=",fehler)
	quit(0 if fehler==0 else 1)
