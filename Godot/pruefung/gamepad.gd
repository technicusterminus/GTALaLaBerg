extends SceneTree
## Prueft das Gamepad im laufenden Spiel mit echten Joypad-Ereignissen (Docs/Qualitaetsplan.md, 1):
##   python Tools/teste_godot_verdeckt.py GODOT --path Godot -s res://pruefung/gamepad.gd
##       -- --spielbeginn=frei [--padbild=<Pfad ohne Endung>]
## Braucht ein Fenster (verdeckt): ohne Anzeige kennt Godot keine gefangene Maus, und ohne sie
## schiesst die Figur nicht.

var welt: Node3D
var pad: Node
var konto: Node
var fehler := 0
var bild := ""
var teil := 0               ## --teil=1 Figur und Zielen, --teil=2 Wagen und Menues, sonst alles
var _start := Vector3.INF


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--padbild="):
			bild = a.trim_prefix("--padbild=")
		elif a.begins_with("--teil="):
			teil = int(a.trim_prefix("--teil="))
	_lauf.call_deferred()


func _check(name: String, ok: bool, wert = "") -> void:
	print("GAMEPAD %s ok=%s %s" % [name, ok, wert])
	if not ok:
		fehler += 1


class Aktionszaehler extends Node:
	var zahl := 0
	func _input(e: InputEvent) -> void:
		if e.is_action_pressed("radio"):
			zahl += 1


func _knopf(nr: int, an: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = nr as JoyButton
	e.pressed = an
	e.pressure = 1.0 if an else 0.0
	Input.parse_input_event(e)


func _druecke(nr: int, bilder := 3) -> void:
	_knopf(nr, true)
	for i in bilder:
		await process_frame
	_knopf(nr, false)
	for i in 3:
		await process_frame


func _achse(nr: int, wert: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = nr as JoyAxis
	e.axis_value = wert
	Input.parse_input_event(e)


func _los() -> void:
	for i in 6:
		_achse(i, 0.0)


func _sek(s: float) -> void:
	await create_timer(s).timeout


func _foto(name: String) -> void:
	if bild == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s_%s.png" % [bild, name])


## Laeuft immer vom selben Fleck los, sonst steht die Figur beim dritten Mal vor einer Hecke.
func _tempo_zu_fuss(neigung: float) -> float:
	if _start == Vector3.INF:
		_start = welt.spieler.global_position
	welt.spieler.global_position = _start
	await physics_frame
	_achse(JOY_AXIS_LEFT_Y, -neigung)
	var v := 0.0
	for i in 45:
		await physics_frame
		var t: Vector3 = welt.spieler.velocity
		v = maxf(v, Vector2(t.x, t.z).length())
	_achse(JOY_AXIS_LEFT_Y, 0.0)
	await _sek(0.3)
	return v


## Dreht im festen Takt und misst die Gier; so zaehlt nur die Rechnung, nicht die Bildrate.
func _drehung(schritte: int, dauer: float) -> float:
	pad._voll_seit = 0.0
	var vorher: float = welt.kamera.yaw
	for i in int(schritte * dauer):
		pad.blicke(1.0 / schritte)
	return absf(welt.kamera.yaw - vorher)


func _lauf() -> void:
	change_scene_to_file("res://szenen/welt.tscn")
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	welt = current_scene
	pad = root.get_node("Gamepad")
	konto = root.get_node("Konto")
	if welt.get("stadt") == null:
		_check("welt", false, "Skriptfehler, siehe Protokoll")
		quit(1)
		return
	var frist := Time.get_ticks_msec() + 70000
	var ladetext := ""
	while welt.auto == null and Time.get_ticks_msec() < frist:
		await process_frame
		# Im Ladebild ein Knopf ohne Belegung: danach muss der Hinweis das Pad nennen.
		if ladetext == "" and pad.lage == pad.Lage.START:
			for l in welt.hud.get_children():
				if l is Label and l.text.contains("zum Loslegen"):
					await _druecke(JOY_BUTTON_LEFT_STICK, 1)
					ladetext = l.text if is_instance_valid(l) else "-"
					await _foto("laden")
					break
	if welt.auto == null:
		_check("welt", false, "nicht geladen")
		quit(1)
		return
	welt.drehbuch.automatisch = false    # der Prolog kommt in _film() dran
	await _sek(1.5)
	welt.polizei.set_physics_process(false)
	# Die Maus des Rechners bleibt frei (--kein-mausfang); geschossen wird deshalb nicht
	# wirklich, geprueft wird, dass RT die Aktion "feuer" ausloest.
	await process_frame

	_check("ladebild", ladetext.contains("A zum Loslegen"), ladetext)
	# Der Spielstand kann im Wagen beginnen (zuletzt im Wagen gespeichert): erst aussteigen,
	# dann warten, bis man zu Fuss spielen kann.
	var s0 = welt.spieler
	var frist2 := Time.get_ticks_msec() + 30000
	while (not s0.kann_interagieren() or pad.lage != pad.Lage.FUSS) and Time.get_ticks_msec() < frist2:
		if pad.lage == pad.Lage.WAGEN and welt.aktuelles_auto != null:
			welt._aussteigen()
			await _sek(1.0)
		await process_frame
	print("GAMEPAD_GELADEN nach %.0f s" % (Time.get_ticks_msec() / 1000.0))
	if teil != 2:
		await _zu_fuss()
		await _kamera()
		await _zielhilfe()
		await _grenzfaelle()
	if teil != 1:
		await _im_wagen()
		await _menues()
		await _film()
		await _symbole()
		await _trennen()
	_los()
	print("GAMEPAD_ENDE fehler=%d" % fehler)
	quit(0 if fehler == 0 else 1)


func _zu_fuss() -> void:
	var s = welt.spieler
	var ruhe := await _tempo_zu_fuss(0.12)
	_check("totzone_figur", ruhe < 0.05, "v=%.2f" % ruhe)
	var voll := await _tempo_zu_fuss(1.0)
	var halb := await _tempo_zu_fuss(0.5)
	_check("gehen_voll", voll > 4.5 * 0.9, "v=%.2f soll=%.2f" % [voll, 4.5])
	_check("gehen_halb", halb > voll * 0.35 and halb < voll * 0.65, "anteil=%.2f" % (halb / maxf(voll, 0.01)))
	_knopf(JOY_BUTTON_A, true)
	var rennt := await _tempo_zu_fuss(1.0)
	_knopf(JOY_BUTTON_A, false)
	_check("rennen", rennt > voll * 1.4, "v=%.2f" % rennt)
	var y: float = s.global_position.y
	_knopf(JOY_BUTTON_X, true)
	var hoch: float = y
	for i in 30:
		await physics_frame
		hoch = maxf(hoch, s.global_position.y)
	_knopf(JOY_BUTTON_X, false)
	_check("springen", hoch > y + 0.3, "hoehe=%.2f" % (hoch - y))
	await _sek(0.6)
	for art in range(1, 3):
		konto.gib_waffe(art)
	var art0: int = s.waffe.art
	await _druecke(JOY_BUTTON_LEFT_SHOULDER)
	var art1: int = s.waffe.art
	await _druecke(JOY_BUTTON_DPAD_LEFT)
	_check("waffe_vor_zurueck", art1 != art0 and s.waffe.art == art0, "%d>%d>%d" % [art0, art1, s.waffe.art])
	pad.letzte_vibration = [0.0, 0.0, 0.0]
	_achse(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _sek(0.2)
	var feuer := Input.is_action_pressed("feuer")
	_achse(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _sek(0.1)
	_check("feuern", feuer and not Input.is_action_pressed("feuer"), "RT halb gedrueckt ab 35 %")
	s.waffe.schuesse += 1          # ein Schuss, wie ihn die Waffe zaehlt
	await process_frame
	await process_frame
	_check("vibration_schuss", pad.letzte_vibration[2] > 0.0, str(pad.letzte_vibration))
	pad.letzte_vibration = [0.0, 0.0, 0.0]
	s.verletze(10.0, Vector3.RIGHT, load("res://scripts/schaden.gd").Art.STURZ)
	await process_frame
	await process_frame
	_check("vibration_treffer", pad.letzte_vibration[2] > 0.0, str(pad.letzte_vibration))
	s.leben = 100.0
	pad.vibration = false
	pad.letzte_vibration = [0.0, 0.0, 0.0]
	pad.ruettle(1, 1, 1)
	_check("vibration_aus", pad.letzte_vibration[2] == 0.0)
	pad.vibration = true
	for aktion: String in ["ansprechen", "einsteigen", "karte", "menue"]:
		var da := false
		for e in InputMap.action_get_events(aktion):
			da = da or e is InputEventJoypadButton
		_check("belegt_" + aktion, da)
	# Nachladen (radio) zu Fuss: B reicht es weiter, wenn niemand in Schlagweite steht.
	var zaehler := Aktionszaehler.new()
	root.add_child(zaehler)
	_knopf(JOY_BUTTON_B, true)
	await process_frame
	_knopf(JOY_BUTTON_B, false)
	for i in 3:
		await process_frame
	_check("belegt_radio", zaehler.zahl == 1, "B -> radio %d mal" % zaehler.zahl)
	zaehler.queue_free()


func _kamera() -> void:
	_achse(JOY_AXIS_RIGHT_X, 0.12)
	await process_frame
	var ruhe := _drehung(60, 1.0)
	_check("totzone_kamera", ruhe < 0.0001, "dreh=%.4f" % ruhe)
	_achse(JOY_AXIS_RIGHT_X, 1.0)
	await process_frame
	var langsam := _drehung(30, 2.0)
	var schnell := _drehung(120, 2.0)
	var rund := TAU / (schnell / 2.0)
	_check("kamera_tempo", rund > 1.5 and rund < 3.0, "360 Grad in %.2f s" % rund)
	_check("kamera_bildrate", absf(langsam / schnell - 1.0) < 0.05, "abweichung=%.1f%%" % (absf(langsam / schnell - 1.0) * 100.0))
	_achse(JOY_AXIS_RIGHT_X, 0.0)
	_achse(JOY_AXIS_RIGHT_Y, -1.0)
	await process_frame
	var p0: float = welt.kamera.pitch
	for i in 10:
		pad.blicke(1.0 / 60)
	var hoch: bool = welt.kamera.pitch > p0
	pad.umkehren = true
	p0 = welt.kamera.pitch
	for i in 10:
		pad.blicke(1.0 / 60)
	_check("umkehren", hoch and welt.kamera.pitch < p0)
	pad.umkehren = false
	_achse(JOY_AXIS_RIGHT_Y, 0.0)
	await process_frame
	var y0: float = welt.kamera.yaw
	_knopf(JOY_BUTTON_RIGHT_STICK, true)
	await process_frame
	await process_frame
	var gedreht := absf(angle_difference(y0, welt.kamera.yaw))
	_knopf(JOY_BUTTON_RIGHT_STICK, false)
	await process_frame
	await process_frame
	_check("rueckblick", gedreht > 3.0 and absf(angle_difference(y0, welt.kamera.yaw)) < 0.05)


## Mit allen Passanten: was kostet die Suche, und rastet es in der Menge ein?
func _menge() -> void:
	var zahl := get_nodes_in_group("passanten").size()
	var t0 := Time.get_ticks_usec()
	for i in 20:
		pad._naechstes(welt, pad.ZIEL_KEGEL)
	var us := (Time.get_ticks_usec() - t0) / 20.0
	_check("zielsuche_kosten", us < 1000.0, "%.0f us bei %d Passanten" % [us, zahl])
	# Den naechsten sichtbaren Passanten 6 Grad neben die Bildmitte drehen.
	var s: Node3D = welt.spieler
	var bester: Node3D = null
	var weite: float = pad.ZIEL_WEIT
	for p: Node3D in get_nodes_in_group("passanten"):
		var d := p.global_position.distance_to(s.global_position)
		if d > 6.0 and d < weite and pad._frei(p, welt):
			bester = p
			weite = d
	if bester == null:
		_check("zielhilfe_menge", false, "kein freier Passant in 45 m")
		return
	var v := bester.global_position - s.global_position
	welt.kamera.yaw = atan2(-v.x, -v.z) + deg_to_rad(6.0)
	welt.kamera.pitch = -0.12
	for i in 6:
		await process_frame
	_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
	var start := Time.get_ticks_msec()
	var ms := -1
	while Time.get_ticks_msec() - start < 900:
		await process_frame
		if is_instance_valid(pad._ziel) and rad_to_deg(pad._abweichung(welt.kamera, pad._zielpunkt(pad._ziel)).length()) < 1.0:
			ms = Time.get_ticks_msec() - start
			break
	await _foto("menge")
	_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_check("zielhilfe_menge", ms >= 0 and ms <= 350, "%d ms, %d Passanten, Ziel in %.0f m" % [ms, zahl, weite])
	await _sek(0.3)


## Tod, Festnahme, Schwimmen und Pause mit gehaltenem LT.
func _grenzfaelle() -> void:
	var s = welt.spieler
	var kamera = welt.kamera
	for fall: String in ["tod", "festnahme"]:
		_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
		_achse(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		await _sek(0.3)
		var zielte: bool = pad._zielt
		if fall == "tod":
			s.verletze(500.0, Vector3.RIGHT, load("res://scripts/schaden.gd").Art.BESCHUSS)
		else:
			welt.polizei._festnahme()
		await _sek(0.6)
		_check(fall + "_zielen_endet", zielte and not pad._zielt and absf(kamera._arm.position.x) < 0.01
				and absf(kamera._kamera.fov - 70.0) < 0.5 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),
				"arm=%.2f fov=%.1f" % [kamera._arm.position.x, kamera._kamera.fov])
		_achse(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
		await _sek(0.1)
		_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
		await _sek(0.2)
		_check(fall + "_wieder_zielen", pad._zielt)
		_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
		await _sek(0.3)
	s.leben = 100.0
	# Schwimmen kennt die Figur erst mit dem Wasser-Stand; ohne es gibt es nichts zu pruefen.
	var kann_schwimmen: bool = s.get("schwimmt") != null
	_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await process_frame
	# Die Figur setzt "schwimmt" an Land in jedem Physikschritt zurueck: deshalb im selben
	# Schritt pruefen, in dem sie als schwimmend gilt.
	var schwimmend := false
	if kann_schwimmen:
		pad._ziel_aus()
		s.set("schwimmt", true)
		pad._zielen(welt, 1.0 / 60.0)
		schwimmend = pad._zielt
	if kann_schwimmen:
		s.set("schwimmt", false)
	_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_check("schwimmen_kein_zielen", not kann_schwimmen or not schwimmend, "schwimmen=%s" % kann_schwimmen)
	await _sek(0.2)
	_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _sek(0.2)
	var vorher: bool = pad._zielt
	welt.karte.oeffne_menue()
	await process_frame
	_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await process_frame
	welt.karte.schliesse_menue()
	for i in 3:
		await process_frame
	_check("pause_nichts_haengt", vorher and not pad._zielt and not Input.is_action_pressed("feuer")
			and absf(kamera._arm.position.x) < 0.3)
	await _sek(0.4)


## Ein Passant steht neben der Bildmitte; dann dasselbe mit einer Wand davor.
func _zielhilfe() -> void:
	await _menge()
	for p: Node3D in get_nodes_in_group("passanten"):
		p.remove_from_group("passanten")
	welt.kamera.pitch = -0.12
	for i in 20:
		await process_frame
	var mensch: Node3D = load("res://scripts/passant.gd").new()
	welt.add_child(mensch)
	var weite: Array = []
	for grad: float in [-10.0, -5.0, 5.0, 10.0]:
		var gier: float = welt.kamera.yaw
		var dir := Vector3(-sin(gier + deg_to_rad(grad)), 0, -cos(gier + deg_to_rad(grad)))
		mensch.global_position = welt._boden(welt.spieler.global_position + dir * 10.0)
		mensch.set_physics_process(false)
		for i in 4:
			await physics_frame
		_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
		var start := Time.get_ticks_msec()
		var fertig := -1
		while Time.get_ticks_msec() - start < 900:
			await process_frame
			if rad_to_deg(pad._abweichung(welt.kamera, pad._zielpunkt(mensch)).length()) < 1.0:
				fertig = Time.get_ticks_msec() - start
				break
		weite.append(fertig)
		if grad == 5.0:
			await _sek(0.5)
			await _foto("zielen")
		_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
		await _sek(0.25)
	_check("zielhilfe_rastet", weite.min() >= 0 and weite.max() <= 350, "ms=%s" % [weite])
	print("GAMEPAD_BILDRATE %d" % Engine.get_frames_per_second())
	_check("zielen_endet", not pad._zielt and pad._ziel == null)

	var wand := StaticBody3D.new()
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	form.shape.size = Vector3(14, 8, 0.4)
	wand.add_child(form)
	welt.add_child(wand)
	var v: Vector3 = mensch.global_position - welt.spieler.global_position
	wand.global_position = welt.spieler.global_position + v * 0.6
	wand.rotation.y = atan2(v.x, v.z)
	for i in 4:
		await physics_frame
	_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _sek(0.2)
	_check("zielhilfe_wand", pad._zielt and pad._ziel == null)
	_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
	wand.queue_free()
	pad.zielhilfe = false
	await _sek(0.2)
	_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _sek(0.2)
	_check("zielhilfe_aus", pad._zielt and pad._ziel == null)
	_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
	pad.zielhilfe = true
	# Das eingerastete Ziel verschwindet (Sektorwechsel, Tod): kein Fehler, Zielen bleibt.
	await _sek(0.3)
	_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _sek(0.3)
	var hatte := is_instance_valid(pad._ziel)
	mensch.queue_free()
	for i in 6:
		await process_frame
	_check("ziel_verschwindet", hatte and pad._zielt and not is_instance_valid(pad._ziel))
	_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _sek(0.4)


func _im_wagen() -> void:
	var a = welt.auto
	welt.spieler.global_position = a.global_position + a.global_basis.x * 2.0 + Vector3.UP * 0.3
	await _sek(0.4)
	_knopf(JOY_BUTTON_Y, true)
	await process_frame
	_knopf(JOY_BUTTON_Y, false)
	await _sek(2.5)
	_check("einsteigen", welt.aktuelles_auto != null)
	if welt.aktuelles_auto == null:
		welt._steige_ein(a)
		await _sek(0.3)
	a = welt.aktuelles_auto
	await _foto("wagen")
	_achse(JOY_AXIS_TRIGGER_RIGHT, 0.5)
	await physics_frame
	await physics_frame
	var halb := Input.get_axis("rueckwaerts", "vorwaerts")
	_check("gas_halb", halb > 0.4 and halb < 0.6, "gas=%.2f" % halb)
	_achse(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _sek(1.2)
	var tempo: float = a.tempo_ms
	_check("gas_voll", tempo > 2.0, "v=%.1f" % tempo)
	_achse(JOY_AXIS_LEFT_X, 0.5)
	await _sek(0.3)
	var l := Input.get_axis("links", "rechts")
	_check("lenken", l > 0.3 and l < 0.5 and a.steering < -0.02, "lenk=%.2f rad=%.2f" % [l, a.steering])
	_achse(JOY_AXIS_LEFT_X, 0.0)
	_achse(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_achse(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _sek(0.5)
	_check("bremsen", a.tempo_ms < tempo, "v=%.1f" % a.tempo_ms)
	_achse(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_knopf(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _sek(0.2)
	# Die Handbremse blockiert nur die Hinterraeder (auto.gd), vorn rollt es weiter.
	var hinten := 0.0
	for k in range(2, a._raeder.size()):
		hinten = minf(hinten if k > 2 else INF, a._raeder[k].brake)
	_check("handbremse", Input.is_action_pressed("handbremse") and hinten > 0.0, "Bremse hinten %.0f" % hinten)
	_knopf(JOY_BUTTON_RIGHT_SHOULDER, false)
	pad.letzte_vibration = [0.0, 0.0, 0.0]
	a.linear_velocity = Vector3(8, 0, 0)
	await physics_frame
	await physics_frame
	a.linear_velocity = Vector3.ZERO
	await physics_frame
	await physics_frame
	_check("vibration_aufprall", pad.letzte_vibration[2] > 0.0, str(pad.letzte_vibration))
	# Versetzt (Bergung, Mission): kein Aufprall.
	var ort: Vector3 = a.global_position
	a.linear_velocity = Vector3(8, 0, 0)
	await physics_frame
	await physics_frame
	pad.letzte_vibration = [0.0, 0.0, 0.0]
	a.global_position = ort + Vector3(0, 0.3, 40)
	a.linear_velocity = Vector3.ZERO
	await physics_frame
	await physics_frame
	_check("versetzen_ruhig", pad.letzte_vibration[2] == 0.0, str(pad.letzte_vibration))
	a.global_position = ort + Vector3(0, 0.3, 0)
	a.linear_velocity = Vector3.ZERO
	await _sek(0.5)
	var sender: int = welt.radio.nummer
	await _druecke(JOY_BUTTON_DPAD_RIGHT)
	_check("radio", welt.radio.nummer != sender)
	await _sek(1.0)
	await _druecke(JOY_BUTTON_Y)
	await _sek(1.5)
	_check("aussteigen", welt.aktuelles_auto == null)


func _menues() -> void:
	await _druecke(JOY_BUTTON_START)
	var karte = welt.karte
	var wahl := root.gui_get_focus_owner()
	_check("menue_auf", karte.menue_offen and wahl is Button and wahl.text == "Weiter")
	await _foto("menue")
	await _druecke(JOY_BUTTON_DPAD_DOWN)
	await _druecke(JOY_BUTTON_DPAD_DOWN)
	wahl = root.gui_get_focus_owner()
	_check("menue_blaettern", wahl is Button and wahl.text == "Steuerung", wahl.text if wahl is Button else "-")
	await _druecke(JOY_BUTTON_A)
	_check("steuerung_auf", karte._steuerung.visible)
	var tempo0: float = pad.kamera_tempo
	await _druecke(JOY_BUTTON_DPAD_RIGHT)
	_check("regler", pad.kamera_tempo == tempo0 + 1.0, "%.0f" % pad.kamera_tempo)
	await _druecke(JOY_BUTTON_DPAD_DOWN)
	await _druecke(JOY_BUTTON_A)
	_check("schalter_umkehren", pad.umkehren)
	await _foto("steuerung")
	var kann: bool = welt.spieler.waffe.has_method("nachladen")
	_check("nachladezeile", karte._nachladezeile.visible == kann, "nachladen=%s" % kann)
	await _druecke(JOY_BUTTON_B)
	_check("steuerung_zu", not karte._steuerung.visible and karte.menue_offen)
	# Ein neuer Start liest dieselbe Datei.
	var neu: Node = load("res://scripts/gamepad.gd").new()
	neu.lade()
	_check("einstellungen_bleiben", neu.kamera_tempo == tempo0 + 1.0 and neu.umkehren)
	neu.free()
	pad.kamera_tempo = tempo0
	pad.umkehren = false
	pad.speichere()
	await _druecke(JOY_BUTTON_B)
	_check("menue_zu", not karte.menue_offen and not paused)
	# Speichern ueber das Menue, nur mit dem Pad.
	await _druecke(JOY_BUTTON_START)
	for i in 5:
		var f := root.gui_get_focus_owner()
		if f is Button and f.text == "Speichern":
			break
		await _druecke(JOY_BUTTON_DPAD_DOWN)
	await _druecke(JOY_BUTTON_A)
	_check("speichern", not karte.menue_offen and not paused and welt.hud._l_rueck.text.contains("gespeichert"),
			welt.hud._l_rueck.text)

	await _druecke(JOY_BUTTON_BACK)
	_check("karte_auf", karte.voll)
	var z0: Vector2 = karte._zeiger
	_achse(JOY_AXIS_LEFT_X, 1.0)
	await _sek(0.4)
	_achse(JOY_AXIS_LEFT_X, 0.0)
	await process_frame
	_check("karte_zeiger", karte._zeiger.x > z0.x + 50.0, "%.0f px" % (karte._zeiger.x - z0.x))
	await _druecke(JOY_BUTTON_A)
	var daneben: float = karte._auf_vollkarte(karte.markierung).distance_to(karte._zeiger) if karte.markierung.is_finite() else INF
	_check("karte_ziel", daneben < 1.5, "daneben=%.2f px" % daneben)
	await _foto("karte")
	await _druecke(JOY_BUTTON_X)
	_check("karte_loeschen", not karte.markierung.is_finite())
	await _druecke(JOY_BUTTON_B)
	_check("karte_zu", not karte.voll and not paused)

	if not konto._pruefung:
		_check("testkonto", false, "Die Inventarprobe braucht das Testkonto.")
		quit(1)
		return
	# Laden: in den Verkaufsraum gestellt, blaettern und kaufen.
	var laeden = welt.laeden
	laeden.set_physics_process(false)
	laeden.offen = 0
	laeden.auswahl = 0
	await process_frame
	await process_frame
	await _druecke(JOY_BUTTON_DPAD_DOWN)
	_check("laden_blaettern", laeden.auswahl == 1)
	konto.gutschrift(5000)
	var geld: int = konto.geld()
	# In dieser Kaufprobe ohne die frei verfügbaren Startwaffen testen.
	var ausruestung: int = konto._stand.waffen
	konto._stand.waffen = 1
	# Eine Ware nehmen, die noch niemand besitzt: nur dann beweist das Geld den Kauf.
	while laeden.hat_schon(laeden._laeden[0]["waren"][laeden.auswahl]):
		laeden.auswahl += 1
	var preis: int = laeden._laeden[0]["waren"][laeden.auswahl]["preis"]
	await _druecke(JOY_BUTTON_A)
	_check("laden_kaufen", konto.geld() == geld - preis, "geld %d>%d" % [geld, konto.geld()])
	konto._stand.waffen = ausruestung
	laeden.offen = -1
	laeden.set_physics_process(true)
	await _sek(0.2)


func _film() -> void:
	var kino = welt.drehbuch.kino
	var antwort := [-1]
	var frage := func() -> void: antwort[0] = await kino.frage("Wohin?", [{"text": "Bayertor"}, {"text": "Lechwehr"}, {"text": "Hauptplatz"}])
	frage.call()
	await _sek(0.6)
	await _druecke(JOY_BUTTON_DPAD_DOWN)
	await _foto("frage")
	await _druecke(JOY_BUTTON_A)
	_check("film_antwort", antwort[0] == 1, str(antwort[0]))
	await _sek(0.2)
	# Der echte Prolog, von der ersten Zeile an nur mit A.
	welt.drehbuch.automatisch = true
	for i in 40:
		await _sek(0.1)
		if kino.nimmt_eingaben():
			break
	var lief: bool = kino.nimmt_eingaben()
	await _sek(0.5)
	await _foto("prolog")
	var beginn := Time.get_ticks_msec()
	var gedrueckt := 0
	var szene := false
	# Titelkarte, dann Szene: fertig ist erst, wenn die Szene lief und nichts mehr wartet.
	while kino.nimmt_eingaben() or not szene:
		szene = szene or kino.laeuft()
		if gedrueckt >= 150:
			break
		await _druecke(JOY_BUTTON_A, 1)
		gedrueckt += 1
	_check("film_weiter", lief and szene and not kino.nimmt_eingaben(), "druecke=%d in %.1f s" % [gedrueckt, (Time.get_ticks_msec() - beginn) / 1000.0])


func _symbole() -> void:
	await process_frame
	var mit_pad: String = pad.zeichen("einsteigen")
	var t := InputEventKey.new()
	t.keycode = KEY_F12
	t.physical_keycode = KEY_F12
	t.pressed = true
	Input.parse_input_event(t)
	await process_frame
	await process_frame
	var mit_taste: String = pad.zeichen("einsteigen")
	await _foto("tastatur")
	_knopf(JOY_BUTTON_LEFT_STICK, true)
	await process_frame
	await process_frame
	_knopf(JOY_BUTTON_LEFT_STICK, false)
	var wieder: String = pad.zeichen("einsteigen")
	_check("symbole_wechseln", mit_pad == "Y" and mit_taste == "F" and wieder == "Y", "%s>%s>%s" % [mit_pad, mit_taste, wieder])
	pad.playstation = true
	_check("symbole_ps", pad.zeichen("einsteigen") == "ps_dreieck" and pad.zeichen("gas") == "R2")
	pad.playstation = false
	var u: String = pad.uebersetze("F  aussteigen   V  Ansicht   M  Navi")
	_check("hinweis_uebersetzt", u == "{einsteigen} aussteigen   {cockpit} Ansicht   {karte} Navi", u)
	_check("meldungen", pad.meldung_fuer_pad("Steig ein – Taste F") == "Steig ein   {einsteigen} einsteigen"
			and pad.meldung_fuer_pad("Werfer gekauft – Taste 3") == "Werfer gekauft   {waffe} Waffe wechseln"
			and pad.meldung_fuer_pad("Gespeichert") == "")
	_check("hinweis_ohne_taste", pad.uebersetze("RB 69  ·  Richtung Kaufering") == "RB 69  ·  Richtung Kaufering")


func _trennen() -> void:
	await _druecke(JOY_BUTTON_LEFT_STICK)
	var ziel: String = welt.hud._l_drehbuch.text
	_check("missionsziel", ziel.contains("Taste Y"), ziel)
	await _foto("auftrag")
	# Symbole muessen auch bei Nacht und im Regen lesbar sein.
	welt.wetter.stunde = 22.5
	welt.wetter._regen_ziel = 1.0
	welt.wetter.regen = 1.0
	welt.wetter.naesse = 1.0
	welt.wetter._regen_uhr = 5.0
	await _sek(2.0)
	await _foto("nacht")
	_check("hinweis_einmal", not (pad._hinweis.visible and pad._meldung.visible and pad._meldung.text.contains("{einsteigen}")))
	pad._verbindung(0, false)
	await process_frame
	_check("getrennt_pause", welt.karte.menue_offen and paused and not pad.aktiv)
	welt.karte.schliesse_menue()
