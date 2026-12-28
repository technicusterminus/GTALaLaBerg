extends "res://pruefung/alltagstest.gd"
## Drehungen erst nach der Physik auslösen. So trifft dieselbe Prüfung auch
## den Moment, in dem der Federarm noch die Länge des vorigen Bildes meldet.

var _wende := 0
var _ecken := 0
var _schulter := 0
var _fronten := 0
var _kapsel := 0
var _rueckkehr := 0.0
var _nah := 0


func _strahl(a: Vector3, b: Vector3) -> Dictionary:
	if a.distance_squared_to(b) < 0.000001:
		return {}
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, [welt.spieler.get_rid()])
	q.hit_from_inside = true
	return welt.get_world_3d().direct_space_state.intersect_ray(q)


func _eckentreffer(cam: Camera3D) -> int:
	var anzahl := 0
	var groesse := root.get_visible_rect().size
	for x: float in [0.0, groesse.x]:
		for y: float in [0.0, groesse.y]:
			var ecke := cam.project_position(Vector2(x, y), cam.near)
			if not _strahl(cam.global_position, ecke).is_empty():
				anzahl += 1
	return anzahl


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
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
		_pruefe("Spielstart", false, "Frist")
		quit(1)
		return
	await welt._gehe_zu(Vector3(-16, 9, -21))
	await _warte(140)
	welt.hud.hide()
	welt.karte.hide()
	var s = welt.spieler
	var k = welt.kamera
	s.set_physics_process(false)
	k.pitch = 0.0
	k.folge_yaw = NAN
	k.yaw = 0.0
	await _warte(8)
	_pruefe("Freie Sicht", is_equal_approx(k._kamera.near, 0.5), k._kamera.near)
	var daten = load("res://scripts/hauptplatz_daten.gd")
	for front: Array in daten.FRONTEN:
		await _pruefe_haus(front)
	_pruefe("Geprüfte Fassaden", _fronten >= 20, _fronten)
	_pruefe("Kapsel stößt an", _kapsel == _fronten, _kapsel)
	_pruefe("Wand zwischen Auge und Kamera", _wende == 0, _wende)
	_pruefe("Seitlicher Durchtritt", _schulter == 0, _schulter)
	_pruefe("Angeschnittene Ecken", _ecken == 0, _ecken)
	_pruefe("Wieder ausfahren in m/s", _rueckkehr <= 8.0, _rueckkehr)
	_pruefe("Nahe Wand erreicht", _nah > 0, _nah)
	s.global_position = Vector3(-16, 9, -21)
	await process_frame
	await RenderingServer.frame_post_draw
	var sprung: float = k.global_position.distance_to(s.global_position + Vector3.UP * k.hoehe)
	_pruefe("Großer Zielwechsel", sprung < 0.01, sprung)
	k.abstand_setzen(0.0)
	await _warte(5)
	_pruefe("Nullstellung", k._kamera.position.length() < 0.001, k._kamera.position)
	_pruefe("Maus", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, Input.mouse_mode)
	print("ALTSTADTKAMERA_ENDE fehler=", fehler)
	quit(0 if fehler == 0 else 1)


func _pruefe_haus(front: Array) -> void:
	var s = welt.spieler
	var k = welt.kamera
	var f = root.get_node("Kamerafuehrung")
	var cam: Camera3D = k._kamera
	var a := Vector2(front[1], front[2])
	var b := Vector2(front[3], front[4])
	var achse := a.direction_to(b)
	var n := Vector3(-achse.y, 0, achse.x)
	var p := a.lerp(b, 0.26) + Vector2(n.x, n.z) * 1.8
	var boden: float = welt.platz.boden(p)
	if not is_finite(boden):
		return
	var von := Vector3(p.x, boden + 1.5, p.y)
	var hit := _strahl(von, von - n * 2.4)
	if hit.is_empty() or hit.normal.dot(n) < 0.8:
		return
	var fuss: Vector3 = hit.position + n * 0.46
	fuss.y = welt.platz.boden(Vector2(fuss.x, fuss.z))
	if not is_finite(fuss.y) or absf(fuss.y - boden) > 0.36:
		return
	fuss.y += 0.025
	s.global_position = fuss
	var kopf: Vector3 = fuss + Vector3.UP * k.hoehe
	k.global_position = kopf
	k.yaw = atan2(n.x, n.z)
	f._schulter = 0.0
	await _warte(3)
	# Die ursprüngliche Armlänge ohne Einfluss der vorherigen Prüfstelle.
	f.laenge = -1.0
	await process_frame
	await RenderingServer.frame_post_draw
	var lang: float = cam.position.z
	if lang < 1.0:
		return
	_fronten += 1
	if s.test_move(s.global_transform, -n * 0.8):
		_kapsel += 1
	await process_frame
	k.yaw += PI
	await RenderingServer.frame_post_draw
	var dahinter := not _strahl(kopf, cam.global_position).is_empty()
	if dahinter:
		_wende += 1
	_ecken += _eckentreffer(cam)
	var kurz: float = cam.position.z
	if kurz < 0.6:
		_nah += 1
	if _fronten == 2 and not bild.is_empty():
		root.get_texture().get_image().save_png(bild + "_wende.png")
	await process_frame
	k.yaw -= PI
	await RenderingServer.frame_post_draw
	_rueckkehr = maxf(_rueckkehr, (cam.position.z - kurz) / maxf(root.get_process_delta_time(), 0.001))
	# Eine noch auslaufende seitliche Schulterbewegung gegen die Hausfront.
	await process_frame
	f._schulter = 0.55
	k.yaw = atan2(achse.x, achse.y)
	await RenderingServer.frame_post_draw
	var seitlich := not _strahl(kopf, cam.global_position).is_empty()
	if seitlich:
		_schulter += 1
	_ecken += _eckentreffer(cam)
	if _fronten == 2 and not bild.is_empty():
		root.get_texture().get_image().save_png(bild + "_seite.png")
	_pruefe("Figur bleibt " + str(front[0]), s.global_position.distance_to(fuss) < 0.01, fuss)
	print("KAMERA ", front[0], " lang=", lang, " kurz=", kurz, " Durchtritt=", dahinter, " seitlich=", seitlich, " nah=", cam.near)
