extends SceneTree
## Mit --spielbeginn=frei und optional --bild=<Präfix>. Nur auf dem Testkonto.
var welt
var fehler := 0
var bild := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			bild = a.trim_prefix("--bild=")
	_lauf.call_deferred()

func _pruefe(name: String, ok: bool, wert: Variant) -> void:
	if not ok:
		fehler += 1
	print("ALLTAG ", name, " ", "ok " if ok else "FEHLT ", wert)

func _foto(name: String) -> void:
	if bild.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(bild + name + ".png")

func _warte(n: int) -> void:
	for i in n:
		await physics_frame

func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec() + 100000
	while welt.auto == null and Time.get_ticks_msec() < frist:
		await process_frame
	if welt.auto == null:
		_pruefe("Welt", false, "Start abgelaufen")
		quit(1)
		return
	await _warte(75)
	# Die Leitstelle schickt keine weiteren Streifen. Der Beamte verfolgt und
	# verhaftet weiterhin selbstständig, auch im Moment des Nahkampftreffers.
	welt.polizei.set_physics_process(false)
	var s = welt.spieler
	var start: Vector3 = s.global_position
	s.setze_auf_boden(welt.auto.global_position + welt.auto.global_basis.x * 2.4)
	root.get_node("Konto").gib_waffe(s.waffe.Art.PRAEZISION)
	s.waehle_waffe(s.waffe.Art.PRAEZISION)
	await _warte(55)
	await _fernrohr(false)
	await _fernrohr(true)
	s.waehle_waffe(s.waffe.Art.PISTOLE)
	s.setze_auf_boden(start)
	welt.kamera.yaw = 0.0
	await _warte(60)
	await _polizei(s)
	if not "--alt" in OS.get_cmdline_user_args():
		s.setze_auf_boden(start)
		welt.kamera.yaw = 0.0
		await _warte(60)
		await _hindernis(s)
	print("ALLTAG_ENDE fehler=", fehler)
	quit(0 if fehler == 0 else 1)

func _zielen(pad: bool, an: bool) -> void:
	if pad:
		var lt := InputEventJoypadMotion.new()
		lt.axis = JOY_AXIS_TRIGGER_LEFT
		lt.axis_value = 1.0 if an else 0.0
		Input.parse_input_event(lt)
	else:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_RIGHT
		m.pressed = an
		Input.parse_input_event(m)

func _fernrohr(pad: bool) -> void:
	var g = root.get_node("Gamepad")
	var h = welt.hud
	var geraet := "Pad" if pad else "Maus"
	_pruefe(geraet + "_nah", h.hinweis.contains("einsteigen") and g._hinweis.visible, h.hinweis)
	_zielen(pad, true)
	await _warte(38)
	await _foto("fernrohr" + geraet)
	_pruefe(geraet + "_Zoom", h.zoom and g.aktiv == pad and welt.kamera._kamera.fov < 20.0, [g.aktiv, h.zoom, welt.kamera._kamera.fov])
	_pruefe(geraet + "_frei", h.hinweis.is_empty() and h._l_hinweis.text.is_empty() and not g._hinweis.visible and h._l_rueck.modulate.a==0.0, [h.hinweis, g._hinweis.visible, h._l_rueck.modulate.a])
	_zielen(pad, false)
	await _warte(44)
	_pruefe(geraet + "_zurueck", not h.zoom and h.hinweis.contains("einsteigen") and g._hinweis.visible, h.hinweis)

func _schlag() -> void:
	for an in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_C
		e.keycode = KEY_C
		e.pressed = an
		Input.parse_input_event(e)
		await process_frame

func _polizei(s) -> void:
	var nk = root.get_node("Nahkampf")
	var vor: int = welt.polizei.festnahmen
	welt.polizei.setze_sterne(3)
	var p = load("res://scripts/polizist.gd").new()
	p.polizei = welt.polizei
	welt.add_child(p)
	p.global_position = s.global_position + Vector3.FORWARD * 8.0
	var leben: float = p.leben
	await _schlag()
	await _warte(30)
	_pruefe("Distanz", is_instance_valid(p) and p.leben == leben and nk.ziel != p, leben)
	if not is_instance_valid(p):
		_pruefe("Beamter", false, "bereits entfernt")
		return
	p.global_position = s.global_position + Vector3.FORWARD * 1.16
	p.velocity = Vector3.ZERO
	var t: int = nk.treffer
	await _schlag()
	var frist := Time.get_ticks_msec() + 1500
	while is_instance_valid(p) and nk.treffer == t and Time.get_ticks_msec() < frist:
		await physics_frame
	var rest: float = p.leben if is_instance_valid(p) else INF
	_pruefe("Polizeitreffer", nk.treffer == t+1 and rest < leben and welt.polizei.festnahmen == vor, [leben, rest, nk.treffer-t])
	await _foto("polizei")
	frist = Time.get_ticks_msec() + 4500
	while welt.polizei.festnahmen == vor and Time.get_ticks_msec() < frist:
		await physics_frame
	_pruefe("Festnahme", welt.polizei.festnahmen == vor+1 and welt.polizei.sterne == 0, welt.polizei.festnahmen-vor)


func _hindernis(s) -> void:
	# Schmale Prüfwand auf der Parkebene. Beide Figuren bleiben in Schlag- und Griffweite.
	var wand := StaticBody3D.new()
	wand.collision_layer = 16
	wand.collision_mask = 0
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size = Vector3(3.0, 2.4, 0.1)
	form.shape = kasten
	wand.add_child(form)
	welt.add_child(wand)
	wand.global_position = s.global_position + Vector3(0, 1.2, -0.62)
	welt.polizei.setze_sterne(3)
	var p = load("res://scripts/polizist.gd").new()
	p.polizei = welt.polizei
	welt.add_child(p)
	p.global_position = s.global_position + Vector3.FORWARD * 1.24
	var leben: float = p.leben
	var vor: int = welt.polizei.festnahmen
	var nk = root.get_node("Nahkampf")
	var t: int = nk.treffer
	await _warte(4)
	var nah: bool = s.global_position.distance_to(p.global_position) < nk.TREFFWEITE
	_pruefe("Parkebene", nah and s.kann_interagieren() and not nk.ziel_in_reichweite(), nah)
	await _schlag()
	_pruefe("SchlagAnWand", nk.schlag >= 0 and nk.ziel == null, nk.schlag)
	await _warte(70)
	var frei: bool = is_instance_valid(p) and welt.polizei.festnahmen == vor
	_pruefe("KeinDurchgriff", frei and p.leben == leben and nk.treffer == t, welt.polizei.festnahmen-vor)
	wand.queue_free()
	if is_instance_valid(p):
		p.queue_free()
