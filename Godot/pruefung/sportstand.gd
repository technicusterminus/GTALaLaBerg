extends "res://pruefung/alltagstest.gd"
## Zuerst das volle Waffenrad auf der Brücke zeigen, dann den Laden prüfen. Nur die
## Wegstrecken werden abgekürzt. Alle Bedieneingaben laufen durch das Spiel.
var waffe
var anzahl := 0

func _pruefe(titel: String, ok: bool, wert: Variant) -> void:
	anzahl += 1
	if not ok: fehler += 1
	print("SPORTSTAND ", titel, " ok=", ok, " ", wert)


func _foto(titel: String) -> void:
	if bild.is_empty(): return
	await RenderingServer.frame_post_draw
	_pruefe("Bild_" + titel, root.get_texture().get_image().save_png(bild + titel + ".png") == OK, welt.spieler.global_position)


func _taste(code: Key, an: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = an
	Input.parse_input_event(e)


func _tippe(code: Key) -> void:
	_taste(code, true)
	await _warte(3)
	_taste(code, false)
	await _warte(4)


func _knopf(code: JoyButton) -> void:
	for an in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = code
		e.pressed = an
		Input.parse_input_event(e)
		await _warte(3)


func _ausloeser(an: bool) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_TRIGGER_RIGHT
	e.axis_value = 1.0 if an else 0.0
	Input.parse_input_event(e)


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	create_timer(150, true, false, true).timeout.connect(func():
		print("SPORTSTAND Zeitgrenze ok=false")
		quit(1))
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	waffe = welt.spieler.waffe
	var konto = root.get_node("Konto")
	_pruefe("Start", konto.geld() == 0 and waffe.magazin.size() == 8, waffe.magazin)
	# Die Sektoren für Laden und Brücke laden. Noch keinen Kauf auslösen.
	await welt._gehe_zu(Vector3(-376.3, 0, 260))
	# Nördlicher Fußweg der Karolinenbrücke, Blick Richtung Wehr.
	await welt._gehe_zu(Vector3(-151.7, 7.0, 232.0))
	welt.kamera.folge_yaw = NAN
	welt.kamera.yaw = 0.23
	welt.kamera.pitch = -0.035
	welt.wetter.stunde = 15.0
	welt.wetter.minuten_je_sekunde = 0
	welt.wetter.regen = 0
	welt.wetter._regen_ziel = 0
	welt.wetter.naesse = 0
	welt.wetter._stelle()
	for i in 600:
		await physics_frame
		if i > 50 and welt.stadt._in_arbeit.is_empty(): break
	_pruefe("Bruecke", welt.spieler.is_on_floor() and absf(welt.spieler.global_position.y - 6.7) < 0.25, welt.spieler.global_position)
	await _wahl()
	await _optik()
	await _serie()
	await _ladenprobe()
	_pruefe("MausFrei", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, Input.mouse_mode)
	print("SPORTSTAND Ende Proben=", anzahl, " Fehler=", fehler)
	quit(0 if fehler == 0 else 1)


func _ladenprobe() -> void:
	var laden = welt.laeden
	await welt._gehe_zu(laden.ort_von(laden.Ladenart.WAFFEN))
	var konto = root.get_node("Konto")
	# Die Kaufprobe braucht unabhängig von der Startausrüstung ein
	# eingeschränktes Inventar. Der flüchtige Teststand bleibt erhalten.
	var start: Dictionary = konto._stand
	konto._stand = start.duplicate(true)
	konto.gutschrift(1600)
	var geld: int = konto.geld()
	_pruefe("Laden", laden.offen == laden.Ladenart.WAFFEN, laden.offen)
	_pruefe("NurMesserFehlt", laden.menue_text().count("im Waffenrad") == 7 and laden.menue_text().count("€") == 1 and laden.menue_text().contains("Messer   85 €"), laden.offen)
	konto._stand.messer = true
	_pruefe("ImRad", laden.menue_text().count("im Waffenrad") == 8 and not laden.menue_text().contains("€"), laden.offen)
	konto._stand.messer = false
	_pruefe("KeinAbzug", not laden.kaufe(6) and konto.geld() == geld, konto.geld())
	konto._stand.waffen = 1
	var kauf: bool = laden.kaufe(6)
	_pruefe("Kauf", kauf and konto.hat_waffe(7) and konto.geld() == geld - 540, konto.geld())
	_pruefe("Doppelkauf", not laden.kaufe(6) and konto.geld() == geld - 540, konto.geld())
	_pruefe("Gewehr", laden.kaufe(3) and konto.hat_waffe(4) and konto.geld() == geld - 1490, konto.geld())
	konto._stand = start


func _wahl() -> void:
	var konto = root.get_node("Konto")
	var tasten := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]
	for i in tasten.size():
		await _tippe(tasten[i])
		_pruefe("Startplatz" + str(i+1), konto.hat_waffe(i) and waffe.art == i and waffe.magazin[i] == waffe.kapazitaet(i), waffe.art_name())
	await _tippe(KEY_0)
	_pruefe("Wegstecken", not waffe.visible, waffe.visible)
	await _tippe(KEY_8)
	_pruefe("Taste8", waffe.art == 7 and waffe.kapazitaet() == 20, waffe.art_name())
	await _tippe(KEY_1)
	await _knopf(JOY_BUTTON_DPAD_LEFT)
	_pruefe("Pad", waffe.art == 7, waffe.art_name())
	await _tippe(KEY_1)
	var rad = root.get_node("Waffenrad")
	_taste(KEY_TAB, true)
	var ende := Time.get_ticks_msec() + 2000
	while not rad.offen and Time.get_ticks_msec() < ende: await process_frame
	var maus := InputEventMouseMotion.new()
	maus.relative = Vector2(-110, -110)
	Input.parse_input_event(maus)
	await _warte(6)
	_pruefe("Rad", rad.offen and rad.gewaehlt == 7 and rad.munitionsstand(waffe, 7) == "20/20" and rad._bilder.size() == 8, [rad.gewaehlt, rad._bilder.size()])
	var belegung: Array[String] = []
	for i in 8:
		belegung.append(rad.munitionsstand(waffe, i))
	_pruefe("Startbild", not belegung.has("") and konto.geld() == 0, belegung)
	await _foto("Rad")
	_taste(KEY_TAB, false)
	await _warte(6)
	_pruefe("Uebernahme", not rad.offen and waffe.art == 7 and Engine.time_scale == 1.0, waffe.art_name())


func _optik() -> void:
	await _tippe(KEY_5)
	_pruefe("Taste5", waffe.art == 4, waffe.art_name())
	_zielen(false, true)
	await _winkelprobe("Normal", 13)
	await _foto("Normal")
	for schritt in [7, 7, 13, 23, 23, 13]:
		var bisher := roundi(welt.kamera._kamera.fov)
		var nah: bool = schritt < bisher or schritt == 7
		for an in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_WHEEL_UP if nah else MOUSE_BUTTON_WHEEL_DOWN
			e.pressed = an
			Input.parse_input_event(e)
			await _warte(2)
		await _winkelprobe("Maus", schritt)
		if schritt == 7 and bisher != 7: await _foto("Nah")
		if schritt == 23 and bisher != 23: await _foto("Weit")
	_zielen(false, false)
	await _warte(42)
	_pruefe("Aus", not welt.hud.zoom and welt.kamera._kamera.fov > 69, welt.kamera._kamera.fov)
	_zielen(true, true)
	await _winkelprobe("PadNormal", 13)
	for schritt in [7, 23, 13]:
		await _knopf(JOY_BUTTON_DPAD_UP)
		await _winkelprobe("Pad", schritt)
	_zielen(true, false)
	await _warte(42)
	_pruefe("PadAus", not welt.hud.zoom and welt.kamera._kamera.fov > 69, welt.kamera._kamera.fov)


func _winkelprobe(titel: String, grad: float) -> void:
	await _warte(38)
	var h = welt.hud
	var wert: float = welt.kamera._kamera.fov
	var frei: bool = h.hinweis.is_empty() and h._l_hinweis.text.is_empty() and h._l_rueck.modulate.a == 0 and not root.get_node("Gamepad")._hinweis.visible
	_pruefe(titel + str(roundi(grad)), h.zoom and frei and absf(wert - grad) < 0.25, [wert, frei])


func _serie() -> void:
	# Die Serie geht über die freie Wasserfläche in den Himmel. Die
	# Feuerrate läuft mit der Echtzeituhr, auch bei festem Bildtakt.
	welt.kamera.pitch = 0.54
	await _tippe(KEY_8)
	await _warte(35)
	var vorher: int = waffe.schuesse
	var start := Time.get_ticks_msec()
	_ausloeser(true)
	while Time.get_ticks_msec() - start < 900: await physics_frame
	_ausloeser(false)
	await _warte(3)
	var zahl: int = waffe.schuesse
	_pruefe("Serie", zahl - vorher >= 3 and waffe.magazin[7] == 20 - (zahl - vorher), [zahl - vorher, Time.get_ticks_msec() - start])
	await _warte(23)
	_pruefe("Loslassen", zahl == waffe.schuesse, waffe.schuesse)
	waffe.nachladen()
	_pruefe("Nachladen", waffe.ladeende > 0, waffe.ladeende)
	_ausloeser(true)
	await _warte(5)
	_ausloeser(false)
	_pruefe("Ladesperre", waffe.schuesse == zahl, waffe.schuesse)
	var ende := Time.get_ticks_msec() + 5000
	while waffe.ladeende > 0 and Time.get_ticks_msec() < ende: await physics_frame
	_pruefe("Voll", waffe.ladeende == 0 and waffe.magazin[7] == 20, waffe.art_name())
	# Mit dem vollen Magazin auch das automatische Nachladen bei null prüfen.
	var beginn: int = waffe.schuesse
	ende = Time.get_ticks_msec() + 8000
	_ausloeser(true)
	while waffe.ladeende == 0 and Time.get_ticks_msec() < ende: await physics_frame
	_ausloeser(false)
	_pruefe("Automatik", waffe.schuesse == beginn + 20 and waffe.magazin[7] == 0 and waffe.ladeende > 0, [waffe.schuesse - beginn, waffe.magazin[7]])
	ende = Time.get_ticks_msec() + 5000
	while waffe.ladeende > 0 and Time.get_ticks_msec() < ende: await physics_frame
	_pruefe("WiederVoll", waffe.ladeende == 0 and waffe.magazin[7] == 20 and waffe.schuesse == beginn + 20, waffe.art_name())
