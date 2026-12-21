extends SceneTree
## Paket 3 Teil A, Kampf: Waffenrad (Tab/LB halten, Zeitlupe, Maus oder Stick zeigt, Loslassen
## nimmt), Tippen, Sperren in Wagen und Pause, Bilder der Waffen. Maus nie eingefangen.
##   ... -s res://pruefung/kampf.gd -- --spielbeginn=frei --bild=<Pfad ohne Endung>

var welt
var rad
var fehler := 0
var bild := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			bild = a.trim_prefix("--bild=")
	_lauf.call_deferred()


func _check(name: String, ok: bool, wert: String) -> void:
	if not ok:
		fehler += 1
	print("KAMPF %s %s %s" % ["ok" if ok else "FEHLT", name, wert])


func _sek(s: float) -> void:
	# Echte Zeit, auch in der Zeitlupe.
	var ende := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < ende:
		await process_frame


func _foto(name: String) -> void:
	if bild == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s_%s.png" % [bild, name])


func _knopf(nr: int, an: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = nr as JoyButton
	e.pressed = an
	e.pressure = 1.0 if an else 0.0
	Input.parse_input_event(e)


func _achse(nr: int, wert: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = nr as JoyAxis
	e.axis_value = wert
	Input.parse_input_event(e)


func _maus(d: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = d
	Input.parse_input_event(e)


func _taste_tab(an: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_TAB
	e.keycode = KEY_TAB
	e.pressed = an
	Input.parse_input_event(e)


## Zurueck zur Tastatur: das Pad gilt als nicht mehr benutzt.
func _tastatur() -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W
	e.pressed = true
	Input.parse_input_event(e)
	e = InputEventKey.new()
	e.physical_keycode = KEY_W
	e.pressed = false
	Input.parse_input_event(e)
	await _sek(0.1)


## Zaehlt Mausbewegungen, die bis zur Kamera durchkommen (_unhandled_input wie kamera.gd).
class Fuehler extends Node:
	var zahl := 0
	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			zahl += 1


func _lauf() -> void:
	change_scene_to_file("res://szenen/welt.tscn")
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	welt = current_scene
	rad = root.get_node("Waffenrad")
	var konto = root.get_node("Konto")
	var frist := Time.get_ticks_msec() + 70000
	while welt.auto == null and Time.get_ticks_msec() < frist:
		await process_frame
	if welt.auto == null:
		_check("welt", false, "nicht geladen")
		quit(1)
		return
	welt.drehbuch.automatisch = false
	await _sek(1.5)
	welt.polizei.set_physics_process(false)
	for art in [1, 2]:
		konto.gib_waffe(art)
	var s = welt.spieler
	s.waehle_waffe(0)
	await _sek(0.3)
	await _rad_tastatur(s)
	await _rad_pad(s)
	await _sperren(s)
	await _bilder()
	print("KAMPF_ENDE fehler=%d" % fehler)
	quit(0 if fehler == 0 else 1)


func _rad_tastatur(s) -> void:
	await _tastatur()
	var fuehler := Fuehler.new()
	welt.add_child(fuehler)
	_maus(Vector2(5, 0))
	await process_frame
	await process_frame
	var ohne_rad := fuehler.zahl
	fuehler.zahl = 0
	_taste_tab(true)
	await _sek(0.1)
	_check("rad_tippen_zu", not rad.offen, "nach 0,1 s offen=%s" % rad.offen)
	await _sek(0.25)
	_check("rad_oeffnet", rad.offen and is_equal_approx(Engine.time_scale, 0.3), "offen=%s zeit=%.2f" % [rad.offen, Engine.time_scale])
	# Maus nach rechts: Platz 1 (rechts), die Kamera dreht nicht.
	for i in 6:
		_maus(Vector2(40, 0))
		await process_frame
	_check("rad_maus_waehlt", rad.gewaehlt == 1, "gewaehlt=%d" % rad.gewaehlt)
	_check("rad_kamera_steht", ohne_rad > 0 and fuehler.zahl == 0, "Maus bei der Kamera: ohne Rad %d, mit Rad %d" % [ohne_rad, fuehler.zahl])
	await _foto("rad")
	_taste_tab(false)
	await _sek(0.15)
	_check("rad_nimmt", s.waffe.art == 1 and not rad.offen and is_equal_approx(Engine.time_scale, 1.0),
			"art=%d offen=%s zeit=%.2f" % [s.waffe.art, rad.offen, Engine.time_scale])
	# Kurz tippen: die vorige Waffe.
	_taste_tab(true)
	await _sek(0.08)
	_taste_tab(false)
	await _sek(0.15)
	_check("rad_tippen_vorige", s.waffe.art == 0 and not rad.offen, "art=%d" % s.waffe.art)
	# Nicht gekaufte Waffe (links, Platz 3): bleibt bei der jetzigen.
	_taste_tab(true)
	await _sek(0.35)
	for i in 6:
		_maus(Vector2(-40, 0))
		await process_frame
	var gezeigt: int = rad.gewaehlt
	await _foto("rad_gesperrt")
	_taste_tab(false)
	await _sek(0.15)
	_check("rad_nicht_gekauft", gezeigt == 3 and s.waffe.art == 0, "gezeigt=%d art=%d" % [gezeigt, s.waffe.art])


func _rad_pad(s) -> void:
	var pad = root.get_node("Gamepad")
	_knopf(JOY_BUTTON_A, true)
	_knopf(JOY_BUTTON_A, false)
	await _sek(0.1)
	var vorher: int = s.waffe.art
	# Kurz tippen: naechste Waffe.
	_knopf(JOY_BUTTON_LEFT_SHOULDER, true)
	await _sek(0.08)
	_knopf(JOY_BUTTON_LEFT_SHOULDER, false)
	await _sek(0.15)
	_check("lb_tippen_weiter", s.waffe.art == (vorher + 1) % 4 or (s.waffe.art != vorher), "vorher=%d jetzt=%d" % [vorher, s.waffe.art])
	# Halten, Stick nach unten: Platz 2.
	var gier: float = welt.kamera.yaw
	_knopf(JOY_BUTTON_LEFT_SHOULDER, true)
	await _sek(0.35)
	var offen: bool = rad.offen
	_achse(JOY_AXIS_RIGHT_Y, 1.0)
	await _sek(0.2)
	var gezeigt: int = rad.gewaehlt
	var dreh := angle_difference(gier, welt.kamera.yaw)
	_knopf(JOY_BUTTON_LEFT_SHOULDER, false)
	await _sek(0.05)
	_achse(JOY_AXIS_RIGHT_Y, 0.0)
	await _sek(0.15)
	_check("lb_halten_rad", offen and gezeigt == 2 and s.waffe.art == 2 and absf(dreh) < 0.001 and is_equal_approx(Engine.time_scale, 1.0),
			"offen=%s gezeigt=%d art=%d dreh=%.3f zeit=%.2f pad=%s" % [offen, gezeigt, s.waffe.art, dreh, Engine.time_scale, pad.aktiv])


func _sperren(s) -> void:
	await _tastatur()
	# Pause schliesst das Rad und stellt die Zeit zurueck.
	_taste_tab(true)
	await _sek(0.35)
	var war: bool = rad.offen
	paused = true
	await _sek(0.1)
	_check("rad_pause", war and not rad.offen and is_equal_approx(Engine.time_scale, 1.0), "war=%s offen=%s zeit=%.2f" % [war, rad.offen, Engine.time_scale])
	paused = false
	_taste_tab(false)
	await _sek(0.1)
	# Im Wagen geht es nicht auf.
	var a = welt.auto
	a.global_position = s.global_position + Vector3(3, 0.5, 0)
	await _sek(0.3)
	welt._steige_ein(a)
	await _sek(0.5)
	var im_wagen: bool = welt.aktuelles_auto != null
	_taste_tab(true)
	await _sek(0.4)
	_check("rad_nicht_im_wagen", not im_wagen or not rad.offen, "im_wagen=%s offen=%s" % [im_wagen, rad.offen])
	_taste_tab(false)
	await _sek(0.1)
	if im_wagen:
		welt._aussteigen()
		await _sek(0.5)


func _bilder() -> void:
	var gut := 0
	for i in welt.spieler.waffe.NAMEN.size():
		var t: Texture2D = rad._bilder.get(i)
		if t == null:
			continue
		var img := t.get_image()
		var voll := 0
		var n := 0
		for x in range(0, img.get_width(), 4):
			for y in range(0, img.get_height(), 4):
				n += 1
				if img.get_pixel(x, y).a > 0.5:
					voll += 1
		if float(voll) / n > 0.04:
			gut += 1
	_check("rad_bilder", gut == welt.spieler.waffe.NAMEN.size(), "%d von %d Waffenbildern zeigen ein Modell" % [gut, welt.spieler.waffe.NAMEN.size()])
