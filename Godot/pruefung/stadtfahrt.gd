extends SceneTree
## Drei kurze Fahrten mit der echten Fahrzeugphysik. Der Windows-Teststarter
## übergibt --kein-mausfang. Optional schreibt --bilder=ORDNER sechs Spielbilder.

const STRECKEN := [
	["Breslauer", Vector2(-1423.5, 60.3), Vector2(-1340.8, 210.7)],
	["Bruecke", Vector2(-198.2, 258.3), Vector2(-96.5, 215.0)],
	["Altstadt", Vector2(69.4, -10.8), Vector2(128.3, 37.1)],
]
const HAUSANSICHTEN := [
	["Gartenreihe", Vector2(-1623, -33), Vector2(-1605, -27)],
	["Wohnhof", Vector2(-1655, -34), Vector2(-1649, -22)],
	["Frieda", Vector2(-1701, 45), Vector2(-1690, 48)],
]

var welt: Node3D
var wagen: VehicleBody3D
var bildordner := ""
var ok := true
var wiese_gesehen := false


func _initialize() -> void:
	seed(4713)
	_pruefe.call_deferred()


func _pruefe() -> void:
	var args := OS.get_cmdline_user_args()
	if "--kein-mausfang" not in args or "--testkonto" not in args or DisplayServer.get_name() == "headless":
		printerr("Die Fahrmessung braucht Grafikausgabe, --kein-mausfang und --testkonto.")
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--bilder="):
			bildordner = ProjectSettings.globalize_path(arg.trim_prefix("--bilder="))
			if DirAccess.make_dir_recursive_absolute(bildordner) != OK:
				printerr("Bildordner nicht beschreibbar: ", bildordner)
				quit(2)
				return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	welt.wetter.stunde = 13.5
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter._regen_uhr = INF
	var frist := Time.get_ticks_msec() + 45000
	while welt.auto == null and Time.get_ticks_msec() < frist:
		await process_frame
	if welt.auto == null:
		printerr("Kein fahrbereites Auto am Start.")
		quit(1)
		return
	wagen = welt.auto
	welt._steige_ein(wagen)
	for strecke in STRECKEN:
		await _fahre(strecke[0], strecke[1], strecke[2])
	wagen.freeze = true
	welt._aussteigen()
	await process_frame
	await process_frame
	var nativ := is_equal_approx(root.scaling_3d_scale, 1.0)
	var maus_frei := Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	welt.karte.oeffne_menue()
	welt.karte.schliesse_menue()
	maus_frei = maus_frei and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	welt.karte.schalte_vollkarte(true)
	welt.karte.schalte_vollkarte(false)
	maus_frei = maus_frei and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	var klick := InputEventMouseButton.new()
	klick.button_index = MOUSE_BUTTON_LEFT
	klick.pressed = true
	welt._unhandled_input(klick)
	maus_frei = maus_frei and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	print("FAHRTEST Ausstieg volle Aufloesung=", nativ, " Maus frei=", maus_frei)
	print("FAHRTEST Gras an der Strecke=", wiese_gesehen)
	ok = ok and nativ and maus_frei and wiese_gesehen
	if not bildordner.is_empty():
		await _fotografiere()
	welt.stadt.fokus = null
	while not welt.stadt._in_arbeit.is_empty():
		await process_frame
	welt.queue_free()
	await process_frame
	await process_frame
	quit(0 if ok else 1)


func _geladen(p: Vector2) -> bool:
	var id: String = welt.stadt.eintrag_fuer(Vector3(p.x, 30, p.y)).id
	welt.stadt._aktualisiere()
	var frist := Time.get_ticks_msec() + 45000
	while not welt.stadt.ist_geladen(id) and Time.get_ticks_msec() < frist:
		await process_frame
	for j in 5:
		await physics_frame
	return welt.stadt.ist_geladen(id)


func _hoehe(p: Vector2) -> float:
	var strahl := PhysicsRayQueryParameters3D.create(Vector3(p.x, 80, p.y), Vector3(p.x, -15, p.y), 1)
	var treffer := welt.get_world_3d().direct_space_state.intersect_ray(strahl)
	return treffer.position.y if not treffer.is_empty() else NAN


func _fahre(abschnitt: String, a: Vector2, b: Vector2) -> void:
	var richtung := a.direction_to(b)
	a += Vector2(-richtung.y, richtung.x) * 1.35
	wagen.freeze = true
	wagen.position = Vector3(a.x, 35, a.y)
	if not await _geladen(a):
		ok = false
		return
	var y := _hoehe(a)
	if not is_finite(y):
		printerr("Kein Boden am Start von ", abschnitt)
		ok = false
		return
	wagen.position = Vector3(a.x, y + 1.0, a.y)
	wagen.rotation = Vector3(0, atan2(-richtung.x, -richtung.y), 0)
	wagen.linear_velocity = Vector3.ZERO
	wagen.angular_velocity = Vector3.ZERO
	welt.kamera.yaw = wagen.rotation.y
	wagen.freeze = false
	await create_timer(4.0).timeout
	var start := Vector2(wagen.position.x, wagen.position.z)
	var weg := 0.0
	var dauer := 0.0
	var bildzeiten: Array[float] = []
	var vorher := Time.get_ticks_usec()
	Input.action_press("vorwaerts")
	while weg < 54.0 and dauer < 11.0:
		await RenderingServer.frame_post_draw
		var jetzt := Time.get_ticks_usec()
		var sekunden := (jetzt - vorher) / 1000000.0
		vorher = jetzt
		dauer += sekunden
		bildzeiten.append(sekunden)
		weg = start.distance_to(Vector2(wagen.position.x, wagen.position.z))
	Input.action_release("vorwaerts")
	var bueschel: int = welt.gras.bueschel_zahl
	wiese_gesehen = wiese_gesehen or bueschel > 0
	bildzeiten.sort()
	var p95 := bildzeiten[ceili(bildzeiten.size() * 0.95) - 1]
	print("FAHRTEST ", abschnitt, " Meter=", snappedf(weg, 0.1),
			" FPS=", snappedf(bildzeiten.size() / dauer, 0.1), " P95_ms=", snappedf(p95 * 1000.0, 0.1),
			" Skala=", root.scaling_3d_scale, " Grasbueschel=", bueschel)
	ok = ok and weg >= 48.0
	if not bildordner.is_empty():
		_speichere("Fahrt-" + abschnitt)


func _fotografiere() -> void:
	var kamera := Camera3D.new()
	welt.add_child(kamera)
	kamera.fov = 64
	kamera.make_current()
	welt.stadt.fokus = kamera
	welt.hud.hide()
	welt.karte.hide()
	for ansicht in HAUSANSICHTEN:
		var p: Vector2 = ansicht[1]
		var ziel: Vector2 = ansicht[2]
		kamera.position = Vector3(p.x, 30, p.y)
		if not await _geladen(p):
			ok = false
			continue
		var y := _hoehe(p)
		if not is_finite(y):
			ok = false
			continue
		kamera.position.y = y + 1.75
		kamera.look_at(Vector3(ziel.x, y + 4.3, ziel.y))
		await create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		_speichere(ansicht[0])


func _speichere(motiv: String) -> void:
	var pfad := bildordner.path_join(motiv + ".jpg")
	if root.get_texture().get_image().save_jpg(pfad, 0.97) != OK:
		printerr("Bild konnte nicht gespeichert werden: ", pfad)
		ok = false
