extends SceneTree
## Paket 2, Bewegung und Kamera: misst Anfahren, Anhalten, Kehrtwende, Fussgleiten,
## Luftpose, Bodenhaftung am Hang und auf der Treppe, Kamera in der Gasse und im Baum,
## Zielen mit der Maus. Die Maus des Rechners wird nie eingefangen.
##   ... -s res://pruefung/bewegung.gd -- --spielbeginn=frei --bild=<Pfad ohne Endung>

var welt
var fehler := 0
var bild := ""
var _frei_start := Vector3.ZERO
var _frei_gier := 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			bild = a.trim_prefix("--bild=")
	_lauf.call_deferred()


func _check(name: String, ok: bool, wert: String) -> void:
	if not ok:
		fehler += 1
	print("BEWEGUNG %s %s %s" % ["ok" if ok else "FEHLT", name, wert])


func _sek(s: float) -> void:
	await create_timer(s).timeout


func _foto(name: String) -> void:
	if bild == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s_%s.png" % [bild, name])


func _los() -> void:
	for a in ["vorwaerts", "rueckwaerts", "links", "rechts", "rennen", "springen", "zielen"]:
		if InputMap.has_action(a):
			Input.action_release(a)


func _lauf() -> void:
	change_scene_to_file("res://szenen/welt.tscn")
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	welt = current_scene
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
	welt.wetter.stunde = 13.0
	await _flach()
	await _fuesse()
	await _luft()
	var steil := await _steilste(Vector2(176.0, 96.0))
	await _hang("gasse_steil", steil[0], steil[1])
	await _hang("treppe", Vector2(-1596.6, -57.1), Vector2(-1591.2, -74.9))
	await _gasse((steil[0] + steil[1]) / 2.0, _gier_zu(steil[0], steil[1]))
	await _baum()
	await _maus()
	await _flussbett()
	_los()
	print("BEWEGUNG_ENDE fehler=%d" % fehler)
	quit(0 if fehler == 0 else 1)


## Figur an einen Punkt stellen, Kamera in Blickrichtung, warten bis sie steht.
func _stelle(ort: Vector2, gier: float) -> void:
	var s = welt.spieler
	_los()
	s.setze_auf_boden(Vector3(ort.x, 0, ort.y))
	welt.kamera.yaw = gier
	for i in 600:
		await physics_frame
		if not s._warte_boden:
			break
	await _sek(1.2)
	s.velocity = Vector3.ZERO
	await _sek(0.4)


func _gier_zu(von: Vector2, nach: Vector2) -> float:
	var d := nach - von
	return atan2(-d.x, -d.y)


## Wie lange bis 90 % des Endtempos, gemessen in Physikbildern.
func _anfahrt(rennen: bool) -> Vector2:
	var s = welt.spieler
	await _stelle(Vector2(_frei_start.x, _frei_start.z), _frei_gier)
	if rennen:
		Input.action_press("rennen")
	Input.action_press("vorwaerts")
	var t := 0.0
	var spur: Array[float] = []
	for i in 120:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		spur.append(Vector2(s.velocity.x, s.velocity.z).length())
	var ende: float = spur.back()
	var bis := 0.0
	for i in spur.size():
		if spur[i] >= ende * 0.9:
			bis = (i + 1.0) / Engine.physics_ticks_per_second
			break
	return Vector2(bis, ende)


func _flach() -> void:
	var s = welt.spieler
	# Freie Richtung am Startpunkt: dorthin, wo am weitesten nichts im Weg steht.
	_frei_start = s.global_position
	var raum = s.get_world_3d().direct_space_state
	var beste := -1.0
	for i in 16:
		var g := TAU * i / 16.0
		var d := Vector3(-sin(g), 0, -cos(g))
		var von: Vector3 = _frei_start + Vector3(0, 1.0, 0)
		var q := PhysicsRayQueryParameters3D.create(von, von + d * 60.0, 1, [s.get_rid()])
		var t = raum.intersect_ray(q)
		var weit: float = 60.0 if t.is_empty() else von.distance_to(t["position"])
		if weit > beste:
			beste = weit
			_frei_gier = g
	print("BEWEGUNG frei start=%s gier=%.2f weit=%.0f" % [_frei_start, _frei_gier, beste])
	var gehen := await _anfahrt(false)
	_check("anfahren_gehen", gehen.x >= 0.2 and gehen.x <= 0.45, "t90=%.2f s v=%.2f" % [gehen.x, gehen.y])
	var sprint := await _anfahrt(true)
	_check("anfahren_sprint", sprint.x >= 0.5 and sprint.x <= 0.95, "t90=%.2f s v=%.2f" % [sprint.x, sprint.y])
	# Anhalten aus dem Sprint.
	_los()
	var t := 0.0
	while Vector2(s.velocity.x, s.velocity.z).length() > 0.3 and t < 3.0:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	_check("anhalten_sprint", t >= 0.3 and t <= 0.75, "t=%.2f s" % t)
	# Kehrtwende im Rennen: Kamera bleibt, Eingabe kehrt um.
	await _stelle(Vector2(_frei_start.x, _frei_start.z), _frei_gier)
	Input.action_press("rennen")
	Input.action_press("vorwaerts")
	await _sek(1.6)
	var v0 := Vector3(s.velocity.x, 0, s.velocity.z)
	var dreh0: float = s._koerper.rotation.y
	Input.action_release("vorwaerts")
	Input.action_press("rueckwaerts")
	t = 0.0
	var gegen := -1.0
	var max_dreh := 0.0
	var vorher: float = dreh0
	var minimum := 99.0
	for i in 90:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		var v := Vector3(s.velocity.x, 0, s.velocity.z)
		minimum = minf(minimum, v.length())
		if gegen < 0 and v.dot(-v0.normalized()) > v0.length() * 0.5:
			gegen = t
		max_dreh = maxf(max_dreh, absf(angle_difference(vorher, s._koerper.rotation.y)))
		vorher = s._koerper.rotation.y
	_los()
	_check("kehrtwende", gegen >= 0.3 and gegen <= 0.8, "t50=%.2f s tiefstes=%.1f m/s" % [gegen, minimum])
	_check("kehrtwende_drehung", rad_to_deg(max_dreh) <= 25.0, "max %.0f grad je Bild" % rad_to_deg(max_dreh))


## Rutschen die Fuesse? Der tiefere Fuss steht; seine Geschwindigkeit ueber Grund.
func _fuesse() -> void:
	var s = welt.spieler
	var sk: Skeleton3D = null
	if s._figur != null:
		for k in s._figur.find_children("*", "Skeleton3D", true, false):
			sk = k
			break
	if sk == null:
		_check("fuesse", false, "kein Skelett")
		return
	var li := sk.find_bone("foot_l")
	var re := sk.find_bone("foot_r")
	# Schrittlaenge passt zum Tempo: Abspieltempo mal Eigentempo des Clips (gemessen mit
	# pruefung/schrittmass.gd) gleich Tempo ueber Grund, hoechstens 15 % daneben.
	for stufe in [["langsam", 0.4, false], ["gehen", 1.0, false], ["sprint", 1.0, true]]:
		await _stelle(Vector2(_frei_start.x, _frei_start.z), _frei_gier)
		if stufe[2]:
			Input.action_press("rennen")
		Input.action_press("vorwaerts", stufe[1])
		await _sek(1.3)
		var werte: Array[float] = []
		var clips := {}
		for i in 30:
			await process_frame
			var lauf := Vector2(s.velocity.x, s.velocity.z).length()
			var clip: String = s._figur.clip()
			clips[clip] = true
			var eigen: float = s._gang.eigentempo(clip, s.augenhoehe / 1.5)
			werte.append(absf(s._figur._anim.speed_scale) * eigen / maxf(lauf, 0.1))
		var tempo: float = Vector2(s.velocity.x, s.velocity.z).length()
		_los()
		werte.sort()
		var mitte: float = werte[werte.size() / 2]
		_check("schritt_" + stufe[0], absf(mitte - 1.0) <= 0.15, "Schritt/Grund %.2f bei %.1f m/s, clip %s" % [mitte, tempo, ",".join(clips.keys())])
		await _foto("lauf_" + stufe[0])


## Im Sprung eine Sprungpose, nicht der eingefrorene Laufschritt.
func _luft() -> void:
	var s = welt.spieler
	await _stelle(Vector2(_frei_start.x, _frei_start.z), _frei_gier)
	Input.action_press("vorwaerts")
	await _sek(0.8)
	Input.action_press("springen")
	var clips := {}
	var in_luft := false
	for i in 60:
		await physics_frame
		if not s.is_on_floor():
			in_luft = true
			clips[s._figur.clip()] = true
		if i == 12:
			await _foto("sprung")
	Input.action_release("springen")
	_los()
	_check("sprungpose", in_luft and clips.keys().any(func(c): return String(c).begins_with("Jump")), str(clips.keys()))


## Bergab und bergauf rennen: am Boden bleiben, nicht stuerzen.
func _hang(name: String, oben: Vector2, unten: Vector2) -> void:
	var s = welt.spieler
	for richtung in [[oben, unten, "ab"], [unten, oben, "auf"]]:
		await _stelle(richtung[0], _gier_zu(richtung[0], richtung[1]))
		var y0: float = s.global_position.y
		var stuerze: float = s.leben
		Input.action_press("rennen")
		Input.action_press("vorwaerts")
		var boden := 0
		var bilder := 0
		var weg: float = (richtung[0] as Vector2).distance_to(richtung[1])
		var start: Vector3 = s.global_position
		var max_t := weg / 6.0 + 2.0
		var t := 0.0
		while t < max_t and Vector2(s.global_position.x - start.x, s.global_position.z - start.z).length() < weg - 1.0:
			await physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			# Kamera folgt der Linie, damit die Figur nicht abdriftet.
			var p := Vector2(s.global_position.x, s.global_position.z)
			welt.kamera.yaw = _gier_zu(p, richtung[1])
			bilder += 1
			if s.is_on_floor():
				boden += 1
		_los()
		var anteil := float(boden) / maxi(bilder, 1)
		var gefallen: float = stuerze - s.leben
		_check("%s_%s" % [name, richtung[2]], anteil >= 0.98 and gefallen <= 0.0,
				"boden %.0f %%, hoehe %.1f m, weg %.0f m in %.1f s, schaden %.0f" % [anteil * 100.0, s.global_position.y - y0,
				Vector2(s.global_position.x - start.x, s.global_position.z - start.z).length(), t, gefallen])
		if richtung[2] == "ab":
			await _foto(name)


## Die steilste freie Gerade von 14 bis 22 m in der Altstadt: Bodenhoehen im Raster, dann
## pruefen, dass auf Brusthoehe nichts im Weg steht.
func _steilste(mitte: Vector2) -> Array:
	await _stelle(mitte, 0.0)
	var raum = welt.spieler.get_world_3d().direct_space_state
	var punkte: Array[Vector3] = []
	for x in range(-45, 46, 3):
		for z in range(-45, 46, 3):
			var p := Vector3(mitte.x + x, 200.0, mitte.y + z)
			var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 400.0, 1)
			var t = raum.intersect_ray(q)
			if not t.is_empty() and (t["normal"] as Vector3).y > 0.85:
				punkte.append(t["position"])
	var beste := [Vector2.ZERO, Vector2.ZERO]
	var neigung := 0.0
	for a in punkte:
		for b in punkte:
			var d := Vector2(b.x - a.x, b.z - a.z).length()
			if d < 14.0 or d > 22.0 or a.y - b.y < neigung * d or a.y - b.y > 0.3 * d:
				continue
			# Gehbar: Boden unterwegs ohne Stufe ueber 40 cm, auf Brusthoehe frei.
			var frei := true
			var hoehen: Array[float] = []
			for i in 9:
				var m := a.lerp(b, i / 8.0)
				var q := PhysicsRayQueryParameters3D.create(m + Vector3.UP * 3.0, m + Vector3.DOWN * 3.0, 1)
				var t = raum.intersect_ray(q)
				if t.is_empty() or (t["normal"] as Vector3).y < 0.85 or (hoehen.size() > 0 and absf(t["position"].y - hoehen.back()) > 0.4):
					frei = false
					break
				hoehen.append(t["position"].y)
			for i in 8:
				if not frei:
					break
				var u := Vector3(a.lerp(b, i / 8.0).x, hoehen[i] + 1.0, a.lerp(b, i / 8.0).z)
				var w := Vector3(a.lerp(b, (i + 1) / 8.0).x, hoehen[i + 1] + 1.0, a.lerp(b, (i + 1) / 8.0).z)
				var q := PhysicsRayQueryParameters3D.create(u, w, 1, [welt.spieler.get_rid()])
				if not raum.intersect_ray(q).is_empty():
					frei = false
					break
			if frei:
				neigung = (a.y - b.y) / d
				beste = [Vector2(a.x, a.z), Vector2(b.x, b.z)]
	print("BEWEGUNG steil %s -> %s neigung %.0f %%" % [beste[0], beste[1], neigung * 100.0])
	return beste


## Kamera in der engen Gasse einmal rundherum: rueckt sie weich wieder aus?
func _gasse(ort: Vector2, gier: float) -> void:
	var k = welt.kamera
	await _stelle(ort, gier)
	var sprung := 0.0
	var alt := -1.0
	var kurz := 99.0
	for i in 240:
		k.yaw += TAU / 240.0
		await RenderingServer.frame_pre_draw
		var l: float = k._kamera.global_position.distance_to(k._arm.global_position)
		kurz = minf(kurz, l)
		if alt >= 0.0:
			sprung = maxf(sprung, (l - alt) / maxf(root.get_process_delta_time(), 0.001))
		alt = l
		if i == 60:
			await _foto("gasse")
	_check("gasse_ausfahren", sprung <= 8.0, "schnellstes Ausfahren %.1f m/s, kuerzester Arm %.2f m" % [sprung, kurz])


## Baum: steht die Kamera in einer Krone, deckt Laub das Bild zu.
func _baum() -> void:
	var s = welt.spieler
	var naechster := Vector3.INF
	var mitte: Vector3 = s.global_position
	for mmi: MultiMeshInstance3D in welt.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or not mmi.is_visible_in_tree():
			continue
		var laub := false
		for f in mm.mesh.get_surface_count():
			var m := mm.mesh.surface_get_material(f)
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.contains("laub"):
				laub = true
		if not laub or mm.mesh.get_aabb().size.y < 6.0:
			continue
		for i in mini(mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count, 4000):
			var p: Vector3 = mmi.global_transform * mm.get_instance_transform(i).origin
			if p.distance_to(mitte) < naechster.distance_to(mitte):
				naechster = p
	if naechster == Vector3.INF:
		_check("baum", false, "kein Baum gefunden")
		return
	print("BEWEGUNG baum bei %s" % naechster)
	# Unter die Krone, zwei Meter neben den Stamm, Blick schraeg nach unten.
	await _stelle(Vector2(naechster.x + 2.0, naechster.z + 0.5), 0.0)
	var k = welt.kamera
	k.pitch = -0.75
	var bedeckt := 0
	for i in 8:
		k.yaw = TAU * i / 8.0
		await _sek(0.25)
		await RenderingServer.frame_post_draw
		# Mitte des Bildes: sieht man die Figur oder gruenes Laub?
		var img := root.get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		var gruen := 0
		var n := 0
		for x in range(int(w * 0.3), int(w * 0.7), 16):
			for y in range(int(h * 0.2), int(h * 0.8), 16):
				var c := img.get_pixel(x, y)
				n += 1
				if c.g > c.r * 1.08 and c.g > c.b * 1.05 and c.v < 0.55:
					gruen += 1
		var anteil := float(gruen) / n
		var fu = root.get_node_or_null("Kamerafuehrung")
		if fu != null:
			print("BEWEGUNG baum blick %d laub %.0f %% krone %.1f arm %.1f" % [i, anteil * 100.0, fu.krone, fu.laenge])
		if anteil > 0.45:
			bedeckt += 1
		if i == 2 or anteil > 0.45:
			await _foto("baum_%d" % i)
	k.pitch = -0.25
	_check("baum_frei", bedeckt == 0, "%d von 8 Blickrichtungen von Laub bedeckt" % bedeckt)


## Unter der Wasserflaeche liegt ein Grund: von unten schaut man nicht ins Leere.
func _flussbett() -> void:
	var ort := Vector3(-232.0, -3.1, 88.0)
	await _stelle(Vector2(-200.0, 60.0), 0.0)
	welt.spieler.global_position = Vector3(-200.0, 40.0, 60.0)
	await _sek(4.0)
	var betten: Array = welt.find_children("Flussbett", "MeshInstance3D", true, false)
	var kam := Camera3D.new()
	welt.add_child(kam)
	kam.fov = 70.0
	var leer := 0
	var blicke := [[Vector3(0, -0.6, 0), Vector3(6, -2.0, -4)], [Vector3(0, -0.4, 0), Vector3(-6, -1.5, 3)], [Vector3(0, 6.0, 9.0), Vector3(0, -1.0, 0)]]
	for i in blicke.size():
		kam.global_position = ort + blicke[i][0]
		kam.look_at(ort + blicke[i][1])
		kam.current = true
		await _sek(0.3)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		# Leere unter Wasser: der graue Hintergrund ohne Struktur in der unteren Bildhaelfte.
		var grau := 0
		var n := 0
		for x in range(0, img.get_width(), 24):
			for y in range(img.get_height() / 2, img.get_height(), 24):
				var c := img.get_pixel(x, y)
				n += 1
				if absf(c.r - c.g) < 0.03 and absf(c.g - c.b) < 0.03 and c.v > 0.3:
					grau += 1
		if i < 2 and float(grau) / n > 0.5:
			leer += 1
		await _foto("flussbett_%d" % i)
	kam.queue_free()
	welt.kamera.aktivieren()
	_check("flussbett", betten.size() > 0 and leer == 0, "%d Flussbetten, %d von 2 Blicken unter Wasser leer" % [betten.size(), leer])


## Rechte Maustaste: Zielen ueber die Schulter wie mit LT. Ereignis von Geraet 0.
func _maus() -> void:
	var s = welt.spieler
	var k = welt.kamera
	await _stelle(Vector2(_frei_start.x, _frei_start.z), _frei_gier)
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_RIGHT
	m.pressed = true
	Input.parse_input_event(m)
	await _sek(0.5)
	var zielt: bool = s._zielt()
	var schulter: float = k._arm.position.x
	var fov: float = k._kamera.fov
	await _foto("maus_zielen")
	m = InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_RIGHT
	m.pressed = false
	Input.parse_input_event(m)
	await _sek(0.6)
	_check("maus_zielen", zielt and schulter > 0.4 and fov < 60.0, "zielt=%s schulter=%.2f fov=%.0f" % [zielt, schulter, fov])
	_check("maus_zielen_ende", not s._zielt() and k._arm.position.x < 0.05 and k._kamera.fov > 69.0,
			"zielt=%s schulter=%.2f fov=%.0f" % [s._zielt(), k._arm.position.x, k._kamera.fov])
	# Sprint: das Bild weitet sich etwas.
	Input.action_press("rennen")
	Input.action_press("vorwaerts")
	await _sek(1.5)
	var sprint_fov: float = k._kamera.fov
	await _foto("sprint")
	_los()
	await _sek(1.5)
	_check("sprint_weite", sprint_fov >= 73.0 and sprint_fov <= 78.0 and absf(k._kamera.fov - 70.0) < 0.5,
			"sprint %.1f, danach %.1f" % [sprint_fov, k._kamera.fov])
