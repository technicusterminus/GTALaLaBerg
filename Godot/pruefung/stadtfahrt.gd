extends SceneTree
## Drei kurze Fahrten mit der echten Fahrzeugphysik. Der Windows-Teststarter
## übergibt --kein-mausfang. Optional schreibt --bilder=ORDNER sechs Spielbilder.

const STRECKEN := [
	["Breslauer", Vector2(-1423.5, 60.3), Vector2(-1340.8, 210.7)],
	["Bruecke", Vector2(-198.2, 258.3), Vector2(-96.5, 215.0)],
	["Altstadt", Vector2(69.4, -10.8), Vector2(128.3, 37.1)],
]
## Startpunkte liegen jeweils auf der Fahrbahn kurz hinter dem Brückenkopf.
const WEST := Vector2(-199.2,259.0)
const OST := Vector2(-102.4,217.51)
const BRUECKENFAHRTEN := [
	["Ost1", WEST, OST], ["West1", OST, WEST],
	["Ost2", WEST, OST], ["West2", OST, WEST],
]
## 38 m Katharinenstraße vor dem westlichen Brückenkopf, dann über den Lech.
const ZUFAHRT := [["Zufahrt", Vector2(-237.4,275.74), OST]]
const HAUSANSICHTEN := [
	["Garagenzufahrt", Vector2(-1651.64,-32.0), Vector2(-1624.24,-38.5)],
	["Garagengasse", Vector2(-1646.75,-32.41), Vector2(-1625.8,-39.35)],
	["Hofeinfahrt", Vector2(-1616.43,-39.04), Vector2(-1634.6,-37.38)],
	["Gartenreihe", Vector2(-1623, -33), Vector2(-1605, -27)],
	["Wohnhof", Vector2(-1655, -34), Vector2(-1649, -22)],
	["Frieda", Vector2(-1701, 45), Vector2(-1690, 48)],
]

var welt: Node3D
var wagen: VehicleBody3D
var bildordner := ""
var brueckenfahrt := false
var zufahrt := false
var streckenbilder := false
var sektorzahl := 0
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
	zufahrt = "--brueckenzufahrt" in args
	streckenbilder = zufahrt and "--streckenbilder" in args
	brueckenfahrt = zufahrt or "--brueckenfahrt" in args
	for arg in args:
		if arg.begins_with("--bilder="):
			bildordner = ProjectSettings.globalize_path(arg.trim_prefix("--bilder="))
			if DirAccess.make_dir_recursive_absolute(bildordner) != OK:
				printerr("Bildordner nicht beschreibbar: ", bildordner)
				quit(2)
				return
	if streckenbilder and bildordner.is_empty():
		printerr("--streckenbilder braucht --bilder=ORDNER")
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
	welt.stadt.sektor_bereit.connect(func(_id: String): sektorzahl += 1)
	var strecken := BRUECKENFAHRTEN if brueckenfahrt else STRECKEN
	for strecke in (ZUFAHRT if zufahrt else strecken):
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
	ok = ok and nativ and maus_frei and (brueckenfahrt or wiese_gesehen)
	if not bildordner.is_empty() and not streckenbilder:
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
	if brueckenfahrt and not zufahrt:
		# Nach dem Versetzen von der Klinik an den Lech alle umliegenden Sektoren
		# aufbauen. Die normale Stadtfahrt misst weiterhin während des Nachladens.
		var frist := Time.get_ticks_msec() + 90000
		while Time.get_ticks_msec() < frist:
			welt.stadt._aktualisiere()
			if welt.stadt.umgebung_geladen():
				break
			await process_frame
		if not welt.stadt.umgebung_geladen():
			printerr("Stadt lädt noch bei ", abschnitt)
			ok = false
	wagen.freeze = false
	await create_timer(0.4 if zufahrt else 4.0).timeout
	var start := Vector2(wagen.position.x, wagen.position.z)
	var weg := 0.0
	var dauer := 0.0
	var bildzeiten: Array[float] = []
	var sektoren_vorher := sektorzahl
	var min_skala := root.scaling_3d_scale
	var motive := [0.0,34.0,88.0]
	var vorher := Time.get_ticks_usec()
	Input.action_press("vorwaerts")
	var spurfehler := 0.0
	var quer := Vector2(-richtung.y, richtung.x)
	var zielweg := 140.0 if zufahrt else (90.0 if brueckenfahrt else 54.0)
	while weg < zielweg and dauer < (35.0 if zufahrt else (16.0 if brueckenfahrt else 11.0)):
		await RenderingServer.frame_post_draw
		var jetzt := Time.get_ticks_usec()
		var sekunden := (jetzt - vorher) / 1000000.0
		vorher = jetzt
		dauer += sekunden
		bildzeiten.append(sekunden)
		var hier := Vector2(wagen.position.x, wagen.position.z)
		weg = start.distance_to(hier)
		min_skala = minf(min_skala, root.scaling_3d_scale)
		if streckenbilder and not motive.is_empty() and weg >= motive.front():
			_speichere("Zufahrt-%03d-m" % int(motive.pop_front()))
		if brueckenfahrt:
			var versatz := (hier - a).dot(quer)
			spurfehler = maxf(spurfehler, absf(versatz))
			var voraus := maxf(6.0, wagen.linear_velocity.length() * 0.65)
			var soll := (richtung * voraus - quer * versatz).normalized()
			var nase := Vector2(-wagen.global_basis.z.x, -wagen.global_basis.z.z).normalized()
			var lenkung := clampf(nase.angle_to(soll) * 2.7, -1.0, 1.0)
			Input.action_release("links")
			Input.action_release("rechts")
			if absf(lenkung) > 0.005:
				Input.action_press("rechts" if lenkung > 0.0 else "links", absf(lenkung))
	Input.action_release("vorwaerts")
	if brueckenfahrt:
		Input.action_release("links")
		Input.action_release("rechts")
	if streckenbilder:
		ok = ok and motive.is_empty() and weg >= zielweg and spurfehler <= 1.65
		print("BILDERFAHRT Meter=",weg," MinSkala=",min_skala," FehlendeMotive=",motive.size())
		return
	var bueschel: int = welt.gras.bueschel_zahl
	wiese_gesehen = wiese_gesehen or bueschel > 0
	bildzeiten.sort()
	var p95 := bildzeiten[ceili(bildzeiten.size() * 0.95) - 1]
	var p99 := bildzeiten[ceili(bildzeiten.size() * 0.99) - 1]
	var fps := bildzeiten.size() / dauer
	print("FAHRTEST ", abschnitt, " Meter=", snappedf(weg, 0.1),
			" FPS=", snappedf(fps, 0.1), " P95_ms=", snappedf(p95 * 1000.0, 0.1),
			" P99_ms=", snappedf(p99 * 1000.0, 0.1), " Skala=", root.scaling_3d_scale, " Grasbueschel=", bueschel)
	if brueckenfahrt:
		var streckenfortschritt := (Vector2(wagen.position.x, wagen.position.z) - start).dot(richtung)
		var scharf := min_skala >= 0.61 - 0.00001
		var stabil := scharf and streckenfortschritt >= zielweg - 4.0 and spurfehler <= 1.65 and fps >= 30.0 and p95 <= 1.0 / 30.0
		print("BRUECKENZIEL ", abschnitt, " Strecke_m=", snappedf(streckenfortschritt, 0.1), " Spurfehler_m=", snappedf(spurfehler, 0.1), " MinSkala=", snappedf(min_skala,0.01), " NeueSektoren=", sektorzahl - sektoren_vorher, " Max_ms=", snappedf(bildzeiten[-1]*1000,0.1), " stabil=", stabil)
		ok = ok and stabil and (not zufahrt or sektorzahl > sektoren_vorher)
	else:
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
		var hof: bool = ansicht[0] in ["Garagenzufahrt","Garagengasse","Hofeinfahrt"]
		kamera.look_at(Vector3(ziel.x, y + (1.55 if hof else 4.3), ziel.y))
		await create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		_speichere(ansicht[0])


func _speichere(motiv: String) -> void:
	var pfad := bildordner.path_join(motiv + ".jpg")
	if root.get_texture().get_image().save_jpg(pfad, 0.97) != OK:
		printerr("Bild konnte nicht gespeichert werden: ", pfad)
		ok = false
