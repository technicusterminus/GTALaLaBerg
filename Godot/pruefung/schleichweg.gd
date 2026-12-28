extends "res://pruefung/hausweg.gd"
## Echte Eingaben auf dem Schulhof. Der niedrige Prüfsturz existiert nur
## während der Durchgangsprobe und wird vor dem Versetzen wieder entfernt.
const START := Vector3(5.40, 0, 4.42)
const HOF := preload("res://scripts/schulwand.gd").LAGE
var s
var anzahl := 0

func _probe(titel: String, ok: bool, wert: Variant) -> void:
	anzahl += 1
	if not ok: fehler += 1
	print("SCHLEICH ", titel, " ok=", ok, " ", wert)

func _bild(titel: String) -> void:
	if bild.is_empty(): return
	await RenderingServer.frame_post_draw
	_probe("Bild_" + titel, root.get_texture().get_image().save_png(bild + titel + ".png") == OK, s.global_position)

func _reihe(titel: String) -> void:
	for lage in [["", 14.0, 0.0], ["Abend", 19.3, 0.0], ["Nacht", 23.0, 0.0], ["Regen", 13.0, 1.0]]:
		wetter(lage[1], lage[2])
		await warte(18)
		await _bild(titel + lage[0])
		if "--kurz" in OS.get_cmdline_user_args(): break
	wetter(14, 0)

func _taste(code: Key, an: bool, echo := false) -> void:
	var t := InputEventKey.new()
	t.keycode = code
	t.physical_keycode = code
	t.pressed = an
	t.echo = echo
	Input.parse_input_event(t)

func _ducken(pad := false) -> void:
	for an in [true, false]:
		if pad:
			var j := InputEventJoypadButton.new()
			j.button_index = JOY_BUTTON_LEFT_STICK
			j.pressed = an
			Input.parse_input_event(j)
		else:
			_taste(KEY_CTRL, an)
		await warte(5)
	await warte(16)

func _tempo() -> float:
	return Vector2(s.velocity.x, s.velocity.z).length()

func _lauf():
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	for a in args:
		if a.begins_with("--bild="): bild = a.trim_prefix("--bild=")
	create_timer(120.0, true, false, true).timeout.connect(func():
		print("SCHLEICH Zeitgrenze ok=false")
		quit(1))
	if change_scene_to_file("res://szenen/welt.tscn") != OK:
		quit(1)
		return
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	s = welt.spieler
	welt.kino_modus(false)
	# Testkonto überspringt das Startmenü. Die normale Auswahl von Tobi
	# passt auch die Höhe der Hüfte in allen Schrittfolgen an.
	var auswahl = load("res://scripts/figurenwahl.gd")
	s.waehle_modell(auswahl.PROFILE[1], auswahl.HOEHEN[1], 1)
	welt.hud.hide()
	welt.karte.hide()
	welt.add_child(k)
	k.fov = 52
	k.near = 0.07
	k.far = 1800
	k.global_position = HOF * (START + Vector3(1.05, 0.96, 2.67))
	k.look_at(HOF * (START + Vector3.UP * 0.77))
	k.make_current()
	welt.stadt.fokus = k
	wetter(14, 0)
	for i in 850:
		await physics_frame
		if i > 220 and welt.stadt.umgebung_geladen() and welt.stadt._in_arbeit.is_empty(): break
	welt.kamera.yaw = HOF.basis.get_euler().y
	welt.kamera.folge_yaw = NAN
	s.setze_auf_boden(HOF * START)
	await warte(55)
	# Die Spielfigur für die Vergleichsbilder seitlich ins Licht drehen.
	Input.action_press("rechts")
	await warte(8)
	Input.action_release("rechts")
	await warte(32)
	_probe("Start", s.is_on_floor() and absf(s.global_position.y - HOF.origin.y) < 0.3, s.global_position)
	var stand: Vector3 = s.global_position
	var blick: float = s.augenhoehe
	var form := s._spielform.shape as CapsuleShape3D
	var hoch := form.height
	_taste(KEY_0, true)
	await warte(2)
	_taste(KEY_0, false)
	await warte(2)
	_probe("HaendeFrei", not s.waffe.visible, s.waffe.visible)
	await _reihe("Stand")
	welt.karte.menue_offen = true
	await _ducken()
	welt.karte.menue_offen = false
	await warte(8)
	_probe("Menue", not s.geduckt, s.geduckt)
	_taste(KEY_CTRL, true)
	await warte(14)
	_taste(KEY_CTRL, true, true)
	await warte(14)
	_taste(KEY_CTRL, false)
	await warte(15)
	_probe("Ducken", s.geduckt and form.height <= hoch * 0.70 and s._figur._aktuell == "Crouch_Idle", [form.height, s._figur._aktuell])
	_probe("Boden", absf(s.global_position.y - stand.y) < 0.02 and absf(s._spielform.position.y - form.height * 0.5) < 0.01, s.global_position.y - stand.y)
	_probe("Blick", s.augenhoehe < blick - 0.25 and welt.kamera.hoehe < blick - 0.25, [s.augenhoehe, welt.kamera.hoehe])
	await _reihe("Hocke")
	await _ducken(true)
	_probe("Stick", not s.geduckt and is_equal_approx(form.height, hoch), form.height)
	_probe("Maus", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, Input.mouse_mode)
	await _ducken(true)
	_probe("StickHocke", s.geduckt, s.geduckt)
	Input.action_press("rechts")
	Input.action_press("rennen")
	await warte(20)
	_probe("Schleichen", s.schleicht() and absf(_tempo() - 1.30) < 0.05 and s._figur._aktuell == "Crouch_Fwd", [_tempo(), s._figur._aktuell])
	await _bild("Schleichen")
	Input.action_release("rennen")
	Input.action_release("rechts")
	await warte(18)
	await _ducken()
	_probe("Aufstehen", not s.geduckt and absf(s.augenhoehe - blick) < 0.03 and absf(welt.kamera.hoehe - blick) < 0.03, [s.augenhoehe, welt.kamera.hoehe])
	_taste(KEY_ALT, true)
	Input.action_press("links")
	await warte(20)
	_probe("Leise", not s.geduckt and s.schleicht() and absf(_tempo() - 1.60) < 0.05, _tempo())
	_taste(KEY_ALT, false)
	await warte(16)
	_probe("Normal", not s.schleicht() and _tempo() > 3.5, _tempo())
	Input.action_release("links")
	await warte(20)
	_taste(KEY_1, true)
	await warte(3)
	_taste(KEY_1, false)
	_probe("Gewählt", s.waffe.visible, s.waffe.visible)
	await _durchgang()
	for i in [0, 2, 3]:
		s.waehle_modell(auswahl.PROFILE[i], auswahl.HOEHEN[i], i)
		var vorher: float = s.augenhoehe
		await _ducken()
		_probe("Tief_" + auswahl.NAMEN[i], s.geduckt and s._figur._aktuell == "Crouch_Idle" and s.augenhoehe < vorher and form.height < auswahl.HOEHEN[i]*0.7, [form.height, s.augenhoehe])
		await _ducken()
		_probe("Hoch_" + auswahl.NAMEN[i], not s.geduckt and is_equal_approx(s.augenhoehe, vorher) and is_equal_approx(form.height, auswahl.HOEHEN[i]), form.height)
	_probe("MausFrei", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, Input.mouse_mode)
	print("SCHLEICH Ende Proben=", anzahl, " Fehler=", fehler)
	quit(0 if fehler == 0 else 1)

func _durchgang() -> void:
	k.clear_current()
	welt.kamera.aktivieren()
	welt._fokus_auf(s)
	s.setze_auf_boden(HOF * START)
	await warte(35)
	var anfang: Vector3 = s.global_position
	var vor := (HOF.basis * Vector3(0.39, 0, 1)).normalized()
	welt.kamera.yaw = atan2(-vor.x, -vor.z)
	var sturz := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size = Vector3(2.4, 0.20, 1.2)
	form.shape = kasten
	sturz.add_child(form)
	welt.add_child(sturz)
	sturz.global_position = anfang + vor * 1.60 + Vector3.UP * 1.50
	sturz.rotation.y = welt.kamera.yaw
	await warte(5)
	# Die Kontrollprobe muss im Stehen an der Vorderkante stoppen.
	Input.action_press("vorwaerts")
	await warte(42)
	Input.action_release("vorwaerts")
	await warte(16)
	var strecke: float = vor.dot(s.global_position - anfang)
	_probe("ZuNiedrig", strecke > 0.40 and strecke < 1.05 and not s.geduckt, strecke)
	await _ducken()
	Input.action_press("vorwaerts")
	for i in 100:
		await physics_frame
		if vor.dot(s.global_position - anfang) >= 1.55: break
	Input.action_release("vorwaerts")
	await warte(16)
	var fuss: Vector3 = s.global_position
	var q := PhysicsRayQueryParameters3D.create(fuss + Vector3.UP, fuss + Vector3.UP * 2, 1, [s.get_rid()])
	var hit := sturz.get_world_3d().direct_space_state.intersect_ray(q)
	var luft: float = hit.position.y - fuss.y if not hit.is_empty() else INF
	_probe("UnterSturz", hit.get("collider") == sturz and absf(luft - 1.4) < 0.04, luft)
	await _ducken()
	_probe("Kopffreiheit", s.geduckt and s._spielform.shape.height < luft and s.global_position.distance_to(fuss) < 0.04, [s.geduckt, s._spielform.shape.height])
	Input.action_press("vorwaerts")
	for i in 120:
		await physics_frame
		if vor.dot(s.global_position - anfang) >= 3.10: break
	Input.action_release("vorwaerts")
	await warte(18)
	strecke = vor.dot(s.global_position - anfang)
	_probe("Durch", strecke >= 3.10 and s.is_on_floor(), strecke)
	if s.geduckt: await _ducken()
	_probe("WiederFrei", not s.geduckt and is_equal_approx(s._spielform.shape.height, s._standhoehe), s._spielform.shape.height)
	sturz.queue_free()
	await _ducken()
	_probe("VorVersetzen", s.geduckt, s.geduckt)
	s.setze_auf_boden(HOF * START)
	await warte(35)
	_probe("Versetzt", not s.geduckt and s.is_on_floor() and is_equal_approx(s._spielform.shape.height, s._standhoehe), [s.geduckt, s.global_position])
