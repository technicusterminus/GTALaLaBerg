extends "res://pruefung/alltagstest.gd"
## Die Straße im Westen hat hier weder Fahrverkehr noch Fußgängerrouten.
## Der Versuch richtet sich in den freien Himmel. Die Detailkamera beobachtet
## dieselben Hülsen, die der Spieler auswirft, ohne sie zu versetzen.
const ORT := Vector3(-1932.65, 33.3, 1821.7)
const BLICK := Vector3(-0.33, 0.41, -0.94)
var s
var w
var h
var k := Camera3D.new()
var anzahl := 0


func _pruefe(titel: String, ok: bool, wert: Variant) -> void:
	anzahl += 1
	if not ok: fehler += 1
	print("HUELSEN ", titel, " ok=", ok, " ", wert)


func _detail(titel: String, teil: Dictionary, boden: bool) -> void:
	if bild.is_empty(): return
	await process_frame
	var mitte: Vector3 = teil.ort
	var achse: Vector3 = teil.basis.y.normalized()
	var seite := achse.cross(Vector3.UP)
	if seite.length_squared() < 0.02: seite = Vector3.RIGHT
	var von := (seite.normalized() + achse * 0.55 + Vector3.UP * (0.63 if boden else 0.14)).normalized()
	k.global_position = mitte + von * 0.22
	k.look_at(mitte)
	k.make_current()
	await RenderingServer.frame_post_draw
	var datei := bild + titel + ".png"
	var ok := root.get_texture().get_image().save_png(datei) == OK
	_pruefe("Bild_" + titel, ok and mitte.distance_to(k.global_position) < 0.25, mitte)


func _bereit(art: int) -> void:
	root.get_node("Konto").gib_waffe(art)
	s.waehle_waffe(art)
	var ende := Time.get_ticks_msec() + 4500
	while Time.get_ticks_msec() < ende:
		if w.ladeende == 0.0 and Time.get_ticks_msec() / 1000.0 - w._letzter_schuss > w.KENNZAHLEN[art].feuerrate:
			return
		await physics_frame


func _schuss() -> bool:
	return s.feuere_auf(s.global_position + Vector3.UP * s.augenhoehe + BLICK * 250.0)


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	create_timer(140.0, true, false, true).timeout.connect(func():
		print("HUELSEN Zeitgrenze ok=false")
		quit(1))
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	s = welt.spieler
	w = s.waffe
	welt.hud.hide()
	welt.karte.hide()
	welt.wetter.stunde = 15.8
	welt.wetter.minuten_je_sekunde = 0
	welt.wetter.regen = 0
	welt.wetter._regen_ziel = 0
	welt.wetter.naesse = 0
	welt.wetter._stelle()
	await welt._gehe_zu(ORT)
	for i in 550:
		await physics_frame
		if i > 50 and welt.stadt._in_arbeit.is_empty(): break
	_pruefe("Stand", s.is_on_floor() and s.global_position.distance_to(ORT) < 1.0, s.global_position)
	if fehler:
		quit(1)
		return
	welt.add_child(k)
	k.fov = 28.0
	k.near = 0.014
	k.far = 1300.0
	k.global_position = s.global_position + Vector3(1, 1, 2)
	welt.kamera.yaw = atan2(-BLICK.x, -BLICK.z)
	welt.kamera.pitch = asin(BLICK.normalized().y)
	s._koerper.rotation.y = welt.kamera.yaw
	await _bereit(w.Art.PRAEZISION)
	var ergebnis := _schuss()
	h = w.huelsen
	_pruefe("Einzelauswurf", ergebnis and is_instance_valid(h) and h.anzahl == 1 and h.teile.size() == 1, ergebnis)
	if fehler:
		quit(1)
		return
	var teil: Dictionary = h.teile[0]
	var hoch: float = teil.start.y
	var basis: Basis = teil.basis
	_pruefe("Gesperrt", not _schuss() and h.anzahl == 1, h.anzahl)
	await _warte(7)
	_pruefe("Drehung", not basis.is_equal_approx(teil.basis) and teil.ort.distance_to(teil.start) > 0.05, teil.ort)
	await _detail("Flug", teil, false)
	var aufwaerts := false
	var nach_kontakt := -INF
	for i in 200:
		await physics_frame
		if h.kontakte > 0:
			if is_finite(nach_kontakt) and teil.ort.y > nach_kontakt + 0.001:
				aufwaerts = true
			nach_kontakt = teil.ort.y
		if teil.ruht: break
	_pruefe("Abprall", aufwaerts and not teil.weich and h.kontakte >= 2, [h.kontakte, teil.weich])
	_pruefe("Klang", h.klang.anzahl > 0, h.klang.anzahl)
	_pruefe("Landung", teil.ruht and hoch - teil.ort.y > 0.60 and teil.normal.y > 0.95, [teil.ort, teil.normal])
	var ruhe: Vector3 = teil.ort
	await _warte(5)
	_pruefe("Endlage", ruhe.distance_to(teil.ort) < 0.001, teil.ort)
	await _detail("Boden", teil, true)
	welt.kamera.aktivieren()
	await _wechsel(hoch)
	await _last()
	_pruefe("MausFrei", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, Input.mouse_mode)
	print("HUELSEN Ende Proben=", anzahl, " Fehler=", fehler)
	quit(0 if fehler == 0 else 1)


func _wechsel(hoch: float) -> void:
	s.ducke(true)
	await _bereit(w.Art.PRAEZISION)
	var vorher: int = h.anzahl
	var schuss := _schuss()
	_pruefe("Hocke", schuss and h.anzahl == vorher + 1 and h.teile.back().start.y < hoch - 0.25, h.teile.back().start.y)
	s.ducke(false)
	for art in [w.Art.PISTOLE, w.Art.MASCHINE, w.Art.SCHROTFLINTE, w.Art.KARABINER, w.Art.SCHNELLPISTOLE]:
		await _bereit(art)
		vorher = h.anzahl
		schuss = _schuss()
		_pruefe(w.NAMEN[art], schuss and h.anzahl == vorher + 1 and h.teile.back().art == art, h.anzahl)
	vorher = h.anzahl
	for i in 2:
		await _bereit(w.Art.REVOLVER)
		_pruefe("Revolver_" + str(i), _schuss() and h.anzahl == vorher, h.anzahl)
	w.nachladen()
	for i in 210:
		await physics_frame
		if w.ladeende == 0.0: break
	_pruefe("RevolverLeer", h.anzahl == vorher + 2 and h.teile.back().art == w.Art.REVOLVER, h.anzahl)


func _last() -> void:
	var start: Vector3 = s.global_position
	for i in h.MAXIMUM + 7:
		h.auswurf(w.Art.PISTOLE, start + Vector3(0.35, 1.5, 0), BLICK.normalized(), s)
	_pruefe("Obergrenze", h.teile.size() == h.MAXIMUM, h.teile.size())
	await _warte(ceili(h.DAUER * 60) + 35)
	_pruefe("Abbau", h.teile.is_empty() and not h.is_physics_processing(), h.teile.size())
	_pruefe("FreierStand", s.is_on_floor() and start.distance_to(s.global_position) < 0.10, s.global_position)
