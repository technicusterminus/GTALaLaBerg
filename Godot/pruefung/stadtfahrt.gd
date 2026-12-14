extends SceneTree
## Drei kurze Fahrten mit der echten Fahrzeugphysik. Der Windows-Teststarter
## übergibt --kein-mausfang. Optional schreibt --bilder=ORDNER sechs Spielbilder.

## --ladeprofil erfasst GPU- und Renderthread-Zeiten, Sektorwechsel und
## Bilder ab 50 ms. Erst nach der
## Fahrt schreiben, damit die Protokollausgabe nicht die Folgebilder bremst.
## Startpunkte liegen jeweils auf der Fahrbahn kurz hinter dem Brückenkopf.
const WEST := Vector2(-199.2,259.0)
const OST := Vector2(-102.4,217.51)
const ANFAHRT := Vector2(-237.4,275.74)
const STRECKEN := [
	["Bruecke", ANFAHRT, OST],
	["Breslauer", Vector2(-1423.5, 60.3), Vector2(-1340.8, 210.7)],
	["Altstadt", Vector2(69.4, -10.8), Vector2(128.3, 37.1)],
]
const BRUECKENFAHRTEN := [
	["Ost1", WEST, OST], ["West1", OST, WEST],
	["Ost2", WEST, OST], ["West2", OST, WEST],
]
## 38 m Katharinenstraße vor dem westlichen Brückenkopf, dann über den Lech.
const ZUFAHRT := [["Zufahrt", ANFAHRT, OST]]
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
var ladeprofil := false
var fertig: Array[String] = []
var ok := true
var wiese_gesehen := false


func _initialize() -> void:
	seed(4713)
	_pruefe.call_deferred()


func _physics_process(_delta: float) -> bool:
	if is_instance_valid(wagen) and (not wagen.global_transform.is_finite() or not wagen.linear_velocity.is_finite()):
		printerr("FAHRTEST Fahrzeugzustand ungültig, Lauf abgebrochen")
		quit(1)
	return false


func _pruefe() -> void:
	var args := OS.get_cmdline_user_args()
	if "--kein-mausfang" not in args or "--testkonto" not in args or DisplayServer.get_name() == "headless":
		printerr("Die Fahrmessung braucht Grafikausgabe, --kein-mausfang und --testkonto.")
		quit(2)
		return
	ladeprofil = "--ladeprofil" in args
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
	welt.stadt.sektor_bereit.connect(func(id: String):
		sektorzahl += 1
		if ladeprofil:
			fertig.append(id))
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
	await ladeende(welt)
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
	var spurmitte := 2.85 if abschnitt == "Breslauer" else 1.35
	a += Vector2(-richtung.y, richtung.x) * spurmitte
	var lenken := brueckenfahrt or abschnitt in ["Breslauer", "Bruecke", "Altstadt"]
	# Für jede unabhängige Messstrecke ein frisches Fahrwerk. Beim Versetzen
	# über Kilometer können alte Radkontakte den nächsten Lauf verfälschen.
	wagen.queue_free()
	welt.auto = wagen.get_script().new()
	wagen = welt.auto
	wagen.freeze = true
	wagen.position = Vector3(a.x,55,a.y)
	welt.add_child(wagen)
	welt._steige_ein(welt.auto)
	if not await _geladen(a):
		ok = false
		return
	var y := _hoehe(a)
	if not is_finite(y):
		printerr("Kein Boden am Start von ", abschnitt)
		ok = false
		return
	wagen.global_transform = Transform3D(Basis(Vector3.UP,atan2(-richtung.x,-richtung.y)),Vector3(a.x,y+1.0,a.y))
	wagen.reset_physics_interpolation()
	# Das Fahrwerk erst am neuen Ort wieder in die Simulation aufnehmen.
	await physics_frame
	await physics_frame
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
	await create_timer(0.4 if zufahrt or abschnitt == "Bruecke" else 4.0).timeout
	var start := Vector2(wagen.position.x, wagen.position.z)
	var weg := 0.0
	var dauer := 0.0
	var bildzeiten: Array[float] = []
	var gpu: Array[float] = []
	var renderthread: Array[float] = []
	var primitive: Array[int] = []
	var port := root.get_viewport_rid()
	if ladeprofil:
		RenderingServer.viewport_set_measure_render_time(port,true)
	var sektoren_vorher := sektorzahl
	var min_skala := root.scaling_3d_scale
	var motive := [0.0,34.0,88.0]
	fertig.clear()
	var spitzen: Array[String] = []
	var pipelines := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) if ladeprofil else 0
	var vorher := Time.get_ticks_usec()
	Input.action_press("vorwaerts")
	var spurfehler := 0.0
	var quer := Vector2(-richtung.y, richtung.x)
	var zielweg := 140.0 if zufahrt else (90.0 if brueckenfahrt or abschnitt == "Bruecke" else 54.0)
	while weg < zielweg and dauer < (35.0 if zufahrt else (16.0 if brueckenfahrt else 18.0)):
		await RenderingServer.frame_post_draw
		if not wagen.global_transform.is_finite() or not wagen.linear_velocity.is_finite():
			printerr("FAHRTEST ungültige Fahrzeugposition in ",abschnitt)
			Input.action_release("vorwaerts")
			ok = false
			return
		var jetzt := Time.get_ticks_usec()
		var sekunden := (jetzt - vorher) / 1000000.0
		vorher = jetzt
		dauer += sekunden
		bildzeiten.append(sekunden)
		var hier := Vector2(wagen.position.x, wagen.position.z)
		weg = start.distance_to(hier)
		min_skala = minf(min_skala, root.scaling_3d_scale)
		if ladeprofil:
			var grafikzeit := RenderingServer.viewport_get_measured_render_time_gpu(port)
			if grafikzeit>0.0:
				gpu.append(grafikzeit)
			renderthread.append(RenderingServer.viewport_get_measured_render_time_cpu(port))
			primitive.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			var neu := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)
			if sekunden >= 0.050 or not fertig.is_empty():
				spitzen.append("LADETEST %s %.1fm %.1fms fertig=%s aktiv=%s DrawPipelines=%d Objekte=%d CPU=%.1f Physik=%.1f" % [
					abschnitt, weg, sekunden*1000, fertig, welt.stadt._in_arbeit.keys(), neu-pipelines,
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
					Performance.get_monitor(Performance.TIME_PROCESS)*1000, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000])
			fertig.clear()
			pipelines = neu
		if streckenbilder and not motive.is_empty() and weg >= motive.front():
			_speichere("Zufahrt-%03d-m" % int(motive.pop_front()))
		if lenken and not brueckenfahrt:
			_abstand_halten(richtung)
		if lenken:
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
	Input.action_release("handbremse")
	if lenken:
		Input.action_release("links")
		Input.action_release("rechts")
	if ladeprofil:
		RenderingServer.viewport_set_measure_render_time(port,false)
		_profil(abschnitt,"GPU_ms",gpu)
		_profil(abschnitt,"RenderCPU_ms",renderthread)
		_profil(abschnitt,"Primitive",primitive)
	for eintrag in spitzen:
		print(eintrag)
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
			" P99_ms=", snappedf(p99 * 1000.0, 0.1), " Skala=", root.scaling_3d_scale, " Grasbueschel=", bueschel,
			" Spurfehler_m=", snappedf(spurfehler,0.01), " Max_ms=", snappedf(bildzeiten[-1]*1000,0.1), " Ueber100ms=", bildzeiten.filter(func(t: float): return t>0.1).size())
	if brueckenfahrt:
		var streckenfortschritt := (Vector2(wagen.position.x, wagen.position.z) - start).dot(richtung)
		var scharf := min_skala >= 0.61 - 0.00001
		var stabil := bildzeiten[-1] <= 0.100 and scharf and streckenfortschritt >= zielweg - 4.0 and spurfehler <= 1.65 and fps >= 30.0 and p95 <= 1.0 / 30.0
		print("BRUECKENZIEL ", abschnitt, " Strecke_m=", snappedf(streckenfortschritt, 0.1), " Spurfehler_m=", snappedf(spurfehler, 0.1), " MinSkala=", snappedf(min_skala,0.01), " NeueSektoren=", sektorzahl - sektoren_vorher, " Max_ms=", snappedf(bildzeiten[-1]*1000,0.1), " stabil=", stabil)
		ok = ok and stabil and (not zufahrt or sektorzahl > sektoren_vorher)
	else:
		ok = ok and weg >= zielweg - 4.0 and (not lenken or spurfehler <= 1.65)
	if not bildordner.is_empty():
		_speichere("Fahrt-" + abschnitt)


## In der gemischten Stadtfahrt kann ein vorausfahrender Wagen auf der
## Spur sein. Die separaten Belastungstests fahren weiter mit Vollgas.
func _abstand_halten(richtung: Vector2) -> void:
	var tempo := wagen.linear_velocity.length()
	var ziel := INF
	for auto in welt.verkehr.autos:
		if not is_instance_valid(auto):
			continue
		var d: Vector3 = auto.position_jetzt() - wagen.global_position
		var flach := Vector2(d.x, d.z)
		var weiter := flach.dot(richtung)
		if absf(d.y) > 3 or weiter <= 0 or weiter > 40 or absf(flach.cross(richtung)) > 2.15:
			continue
		var v: Vector3 = auto.geschwindigkeit_ms()
		var voraus := maxf(0, Vector2(v.x,v.z).dot(richtung))
		ziel = minf(ziel, maxf(0, voraus + (weiter-7.0-tempo*0.65)*0.6))
	if tempo > ziel+0.5:
		Input.action_release("vorwaerts")
		Input.action_press("handbremse")
	else:
		Input.action_release("handbremse")
		if tempo < ziel:
			Input.action_press("vorwaerts")
		else:
			Input.action_release("vorwaerts")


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


func _profil(abschnitt: String, kennzahl: String, messwerte: Array) -> void:
	if messwerte.is_empty():
		print("RENDERTEST ",abschnitt," ",kennzahl," nicht verfügbar")
		return
	messwerte.sort()
	var n := messwerte.size()
	var median := (float(messwerte[(n-1) >> 1])+float(messwerte[n >> 1]))*0.5
	print("RENDERTEST ",abschnitt," ",kennzahl," N=",n,
		" Median=",snappedf(median,0.01),
		" P95=",snappedf(messwerte[ceili(n*0.95)-1],0.01))


## Keine neuen Sektoren anfordern. Der Sektor ist schon befahrbar, während
## Lampen, Vorgärten und Gras ihre letzten Arbeitsschritte noch abschließen.
static func ladeende(szene: Node3D) -> void:
	szene.stadt.fokus = null
	szene.gras.set_process(false)
	while not szene.stadt._in_arbeit.is_empty() or szene.gras._zelle_im_aufbau \
			or szene.strassenmoebel.auftraege_aktiv > 0 or szene.moebel.auftraege_aktiv > 0:
		await szene.get_tree().process_frame
	szene.queue_free()
