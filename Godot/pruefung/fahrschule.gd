extends SceneTree
## Fahrt nur über Gas, Lenkung und Bremse des Spielers. Kein Versetzen im Lauf.
## --script res://pruefung/fahrschule.gd -- --testkonto --fahrschule --spielbeginn=frei --bild=<Präfix>
var welt
var kurs
var wagen
var bild := ""
var fehler := 0

func _initialize() -> void:
	_lauf.call_deferred()

func _pruefe(titel: String, ok: bool, wert) -> void:
	print("FAHRSCHULE ", titel, " ", "ok " if ok else "FEHLT ", wert)
	if not ok:
		fehler += 1

func _foto(name: String) -> void:
	await process_frame
	var rect: Rect2 = kurs._text.get_global_rect()
	var ansicht: Rect2 = root.get_visible_rect()
	_pruefe("Anzeige "+name, ansicht.encloses(rect) and absf(ansicht.get_center().x-rect.get_center().x)<2.0 and rect.has_area(), rect)
	if bild.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var datei := bild + "_" + name + ".png"
	_pruefe(name, root.get_texture().get_image().save_png(datei) == OK, datei)

func _taste(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	welt._unhandled_input(e)

func _los() -> void:
	for a in ["vorwaerts", "rueckwaerts", "links", "rechts", "handbremse"]:
		Input.action_release(a)

func _bereit() -> void:
	for i in 200:
		if kurs.vorlauf <= 0 or not kurs.aktiv:
			break
		await physics_frame

func _lenke(p: Vector2, seitlich: float) -> void:
	var v: Vector3 = kurs._achsen.inverse() * (-wagen.global_basis.z)
	var winkel := Vector2(v.x,v.z).angle_to(Vector2(6.5,seitlich-p.y))
	var lenkung := clampf(winkel * 1.9,-1.0,1.0)
	Input.action_release("links")
	Input.action_release("rechts")
	if absf(lenkung)>0.002:
		Input.action_press("rechts" if lenkung>0 else "links", absf(lenkung))

func _linie(meter: float) -> float:
	var alt := Vector2.ZERO
	for tor: Vector2 in kurs.TORE:
		if meter < tor.x:
			return lerpf(alt.y, tor.y, smoothstep(alt.x, tor.x, meter))
		alt = tor
	return 0.0

func _fahrt(slalom: bool) -> void:
	await _bereit()
	var foto := false
	var bremsen := false
	for i in 1750:
		if kurs.fertig or not kurs.aktiv:
			break
		var p: Vector2 = kurs.ort()
		var v: float = wagen.linear_velocity.length()
		_lenke(p, _linie(p.x + 6.5) if slalom else 0.0)
		if not slalom and p.x + v*v/16.5 >= 90:
			bremsen = true
		if bremsen:
			Input.action_release("vorwaerts")
			if v > 1.15:
				Input.action_press("rueckwaerts")
			else:
				Input.action_release("rueckwaerts")
				Input.action_press("handbremse")
		else:
			var gas := clampf(((8.8 if slalom else 13.0) - v)*0.55,0,1)
			Input.action_press("vorwaerts", gas)
		if not foto and p.x > (11 if slalom else 68):
			foto = true
			await _foto("slalom" if slalom else "bremsen")
		await physics_frame
	_los()
	print("FAHRSCHULE Fahrt ",kurs.ort()," | ",kurs.meldung," | Zeit ",kurs.zeit," | Kegel ",kurs.fehler," | Wertung ",kurs.punktezeit)

func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if "--testkonto" not in args or "--fahrschule" not in args:
		print("Fahrschulprüfung benötigt --testkonto und --fahrschule")
		quit(1)
		return
	for arg in args:
		if arg.begins_with("--bild="):
			bild = arg.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	kurs = welt.fahrschule
	var bis := Time.get_ticks_msec()+90000
	while not kurs.aktiv and Time.get_ticks_msec() < bis:
		await physics_frame
	_pruefe("Direktstart",kurs.aktiv,kurs.uebung)
	if not kurs.aktiv:
		quit(1)
		return
	wagen = welt.aktuelles_auto
	var ursprung: Transform3D = kurs._zurueck
	await _bereit()
	_pruefe("Pistenboden",wagen == welt.auto and absf(wagen.global_position.y-kurs._ursprung.y)<1.0,wagen.global_position)
	_pruefe("Richtung",not kurs.durchfahrt(Vector2(28,3),Vector2(18,3),Vector2(23,3),2.85), "Rückwärtsfahrt")
	# Geradeaus durch den inneren Kegel des ersten Tors.
	for i in 430:
		if kurs.fertig:
			break
		_lenke(kurs.ort(),0.0)
		Input.action_press("vorwaerts")
		await physics_frame
	_los()
	_pruefe("Abkürzung",kurs.fertig and not kurs.bestanden and kurs.tor==0,kurs.meldung)
	_pruefe("Kegel",kurs.fehler==1 and is_equal_approx(kurs.punktezeit,kurs.zeit+2.0),kurs.fehler)
	_taste(KEY_F6)
	_pruefe("Wiederholung",kurs.zeit==0 and kurs.fehler==0 and not kurs.fertig,kurs.zeit)
	await _fahrt(true)
	_pruefe("Slalom",kurs.bestanden and kurs.tor == 6 and kurs.fehler == 0,kurs.tor)
	_taste(KEY_F7)
	await _fahrt(false)
	_pruefe("Messstelle", kurs.mess_kmh >= 40.0, kurs.mess_kmh)
	_pruefe("Stillstand",kurs.bestanden and kurs._halt>=0.6 and kurs.abstand <= 3.2,kurs.abstand)
	_pruefe("Rekorde",kurs._test and kurs._rekorde.has_section_key("bestzeit","1") and kurs._rekorde.has_section_key("bestzeit","2"),kurs._test)
	await _foto("ziel")
	await physics_frame
	_taste(KEY_G)
	for i in 90:
		await physics_frame
	var rueckweg: float = wagen.global_position.distance_to(ursprung.origin)
	_pruefe("Rückkehr",not kurs.aktiv and welt.stadt.fokus == wagen and welt.aktuelles_auto == wagen and not wagen.gesperrt and rueckweg<1.6,rueckweg)
	_taste(KEY_F7)
	_pruefe("Freies Spiel",kurs.aktiv and kurs.uebung == 2, kurs.aktiv)
	if kurs.aktiv:
		_taste(KEY_G)
	await process_frame
	print("FAHRSCHULE_ENDE fehler=",fehler)
	quit(0 if fehler == 0 else 1)
