extends SceneTree
## Paket 4, Fahren: Fahrdynamik auf einer ebenen Messflaeche hoch ueber der Stadt (kein Gefaelle,
## kein Verkehr), danach Kamera und Spuren. Jede Zahl wird gemessen, nichts wird erzwungen.
##   ... -s res://pruefung/fahren.gd -- --spielbeginn=frei --bild=<Pfad ohne Endung>

const HOEHE := 700.0
const TAKT := 1.0 / 60.0

var welt
var fehler := 0
var bild := ""
var flaeche: StaticBody3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			bild = a.trim_prefix("--bild=")
	_lauf.call_deferred()


func _check(name: String, ok: bool, wert: String) -> void:
	if not ok:
		fehler += 1
	print("FAHREN %s %s %s" % ["ok" if ok else "FEHLT", name, wert])


func _sek(s: float) -> void:
	var ende := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < ende:
		await process_frame


func _takte(n: int) -> void:
	for i in n:
		await physics_frame


func _foto(name: String) -> void:
	if bild == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s_%s.png" % [bild, name])


func _los() -> void:
	for a in ["vorwaerts", "rueckwaerts", "links", "rechts", "handbremse"]:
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
	_baue_flaeche()
	var a = welt.auto
	print("FAHREN_WAGEN modell=%s masse=%.0f" % [a.modell, a.mass])
	await _steige_ein(a)
	await _beschleunigung(a)
	await _bremsen(a)
	await _nicken(a)
	await _rollen(a)
	await _wendekreis(a)
	await _handbremse(a)
	await _ueberschlag(a)
	await _kamera(a)
	await _sport()
	# Echte Strassen vor dem Aufprall: gemessen wird ein heiler Wagen.
	await _strasse(a)
	await _hang(a)
	await _aufprall(a)
	print("FAHREN_ENDE fehler=%d" % fehler)
	quit(0 if fehler == 0 else 1)


## Grosse ebene Asphaltflaeche, weit ueber allem: nur hier ist das Messen sauber.
func _baue_flaeche() -> void:
	flaeche = StaticBody3D.new()
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3000, 2, 3000)
	form.shape = box
	flaeche.add_child(form)
	var netz := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = box.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.22, 0.23)
	mat.roughness = 0.9
	mat.uv1_triplanar = true
	m.material = mat
	netz.mesh = m
	flaeche.add_child(netz)
	welt.add_child(flaeche)
	flaeche.global_position = Vector3(0, HOEHE - 1.0, 0)


## Wagen auf die Flaeche stellen, nach Norden ausgerichtet, ruhig.
func _setze(a, ort := Vector3(0, HOEHE + 0.6, 1000)) -> void:
	_los()
	await _versetze(a, Transform3D(Basis.IDENTITY, ort))
	await _takte(50)


## Wagen sicher versetzen: der Physikserver uebernimmt eine Zuweisung im selben Bild nicht
## immer (schlafender Koerper); darum ueber den Server setzen und nachpruefen.
func _versetze(a, t: Transform3D) -> void:
	for versuch in 3:
		a.freeze = true
		a.global_transform = t
		PhysicsServer3D.body_set_state(a.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, t)
		a.linear_velocity = Vector3.ZERO
		a.angular_velocity = Vector3.ZERO
		await physics_frame
		a.freeze = false
		a.sleeping = false
		await physics_frame
		if a.global_position.distance_to(t.origin) < 1.0:
			return
	print("FAHREN_WARNUNG Wagen liess sich nicht versetzen")


func _steige_ein(a) -> void:
	await _setze(a)
	welt._steige_ein(a)
	await _takte(30)


func _vor(a) -> float:
	return -a.global_basis.z.dot(a.linear_velocity)


## Vollgas bis zum Tempo; liefert die Zeit in s (INF, wenn nicht erreicht).
func _bis(a, ms: float, grenze := 30.0) -> float:
	Input.action_press("vorwaerts", 1.0)
	var n := 0
	while _vor(a) < ms and n < int(grenze / TAKT):
		await physics_frame
		n += 1
	Input.action_release("vorwaerts")
	return INF if _vor(a) < ms else n * TAKT


func _beschleunigung(a) -> void:
	await _setze(a)
	var t := await _bis(a, 100.0 / 3.6)
	_check("null_auf_hundert", t >= 6.0 and t <= 11.0, "%.1f s (GTA V Mittelklasse 7–10 s)" % t)


## Bremsweg aus tempo km/h; dreht sich der Wagen dabei, zaehlt das mit.
func _bremsweg(a, kmh: float) -> Array:
	await _setze(a)
	await _bis(a, kmh / 3.6)
	var start: Vector3 = a.global_position
	var gier: float = a.rotation.y
	Input.action_press("rueckwaerts", 1.0)
	var n := 0
	while _vor(a) > 0.3 and n < 900:
		await physics_frame
		n += 1
	Input.action_release("rueckwaerts")
	var weg: float = Vector2(a.global_position.x - start.x, a.global_position.z - start.z).length()
	return [weg, rad_to_deg(absf(angle_difference(gier, a.rotation.y)))]


func _bremsen(a) -> void:
	var r50 := await _bremsweg(a, 50.0)
	_check("bremsweg_50", r50[0] >= 10.0 and r50[0] <= 16.0, "%.1f m aus 50 km/h (trocken 12–15 m)" % r50[0])
	var r100 := await _bremsweg(a, 100.0)
	_check("bremsweg_100", r100[0] >= 35.0 and r100[0] <= 55.0 and r100[1] < 8.0, "%.1f m aus 100 km/h, dreht %.1f Grad" % [r100[0], r100[1]])


func _nick(a) -> float:
	# Positiv: Nase nach unten.
	return rad_to_deg(-asin(clampf(-a.global_basis.z.y, -1, 1)))


func _roll(a) -> float:
	return rad_to_deg(asin(clampf(a.global_basis.x.y, -1, 1)))


func _nicken(a) -> void:
	await _setze(a)
	await _bis(a, 80.0 / 3.6)
	var ruhe := _nick(a)
	Input.action_press("rueckwaerts", 1.0)
	var tief := 0.0
	for i in 40:
		await physics_frame
		tief = maxf(tief, _nick(a) - ruhe)
	await _foto("bremsen")
	Input.action_release("rueckwaerts")
	_check("nicken_bremsen", tief >= 1.5 and tief <= 5.0, "Nase taucht %.1f Grad ein (sichtbar: 1,5–5)" % tief)
	# Beim Anfahren hebt sich die Nase.
	await _setze(a)
	ruhe = _nick(a)
	Input.action_press("vorwaerts", 1.0)
	var hoch := 0.0
	for i in 40:
		await physics_frame
		hoch = minf(hoch, _nick(a) - ruhe)
	Input.action_release("vorwaerts")
	_check("nicken_anfahren", -hoch >= 0.6, "Nase hebt sich %.1f Grad" % -hoch)


func _rollen(a) -> void:
	await _setze(a)
	await _bis(a, 50.0 / 3.6)
	Input.action_press("vorwaerts", 0.35)
	Input.action_press("links", 1.0)
	var neig := 0.0
	var quer := 0.0
	for i in 90:
		await physics_frame
		neig = maxf(neig, absf(_roll(a)))
		quer = maxf(quer, absf(a.linear_velocity.length() * a.angular_velocity.y))
	await _foto("kurve")
	_los()
	_check("rollen_kurve", neig >= 2.0 and neig <= 6.0, "Aufbau neigt sich %.1f Grad bei %.1f m/s² quer" % [neig, quer])


func _wendekreis(a) -> void:
	await _setze(a)
	await _bis(a, 3.0)
	Input.action_press("vorwaerts", 0.25)
	Input.action_press("links", 1.0)
	await _takte(120)
	var v: float = a.linear_velocity.length()
	var w: float = absf(a.angular_velocity.y)
	_los()
	var radius: float = v / maxf(w, 0.001)
	_check("wendekreis", radius <= 6.5, "Radius %.1f m (Kleinwagen 5–5,5 m)" % radius)


func _schlupf(a) -> float:
	var v: Vector3 = a.linear_velocity
	v.y = 0.0
	if v.length() < 2.0:
		return 0.0
	var vor: Vector3 = -a.global_basis.z
	vor.y = 0.0
	return rad_to_deg(vor.angle_to(v))


## Handbremse in der Kurve: das Heck kommt, der Wagen dreht ein. Losgelassen faengt er sich.
func _handbremse(a) -> void:
	await _setze(a)
	await _bis(a, 60.0 / 3.6)
	Input.action_press("links", 1.0)
	await _takte(6)
	Input.action_press("handbremse", 1.0)
	var schlupf := 0.0
	var gier := 0.0
	var quietscht := false
	var spuren_vor := _spuren()
	for i in 60:
		await physics_frame
		schlupf = maxf(schlupf, _schlupf(a))
		gier = maxf(gier, rad_to_deg(absf(a.angular_velocity.y)))
		quietscht = quietscht or _quietscht(a)
	await _foto("handbremse")
	Input.action_release("handbremse")
	var spuren := _spuren() - spuren_vor
	_check("handbremse_heck", schlupf >= 20.0 and gier >= 60.0, "Schlupfwinkel %.0f Grad, Gierrate %.0f Grad/s" % [schlupf, gier])
	_check("quietschen_rutschen", quietscht, "Reifen quietschen beim Rutschen: %s" % quietscht)
	_check("spuren_rutschen", spuren > 0, "%d neue Reifenspuren" % spuren)
	Input.action_release("links")
	Input.action_press("vorwaerts", 0.5)
	await _takte(150)
	_los()
	var rest := _schlupf(a)
	_check("handbremse_faengt", rest < 10.0, "nach 2,5 s Schlupf %.0f Grad" % rest)
	# Geradeaus ruhig: kein Quietschen, keine Spuren.
	await _setze(a)
	await _bis(a, 70.0 / 3.6)
	spuren_vor = _spuren()
	Input.action_press("vorwaerts", 0.6)
	var laut := false
	for i in 120:
		await physics_frame
		laut = laut or _quietscht(a)
	_los()
	_check("ruhig_geradeaus", not laut and _spuren() == spuren_vor, "quietscht=%s, Spuren +%d" % [laut, _spuren() - spuren_vor])


func _quietscht(a) -> bool:
	for p in a.find_children("*", "AudioStreamPlayer3D", false, false):
		if p.name == "Quietschen" and p.playing and p.volume_db > -30.0:
			return true
	return false


func _spuren() -> int:
	var rs := root.get_node_or_null("Reifenspur")
	return 0 if rs == null else int(rs.zahl)


func _ueberschlag(a) -> void:
	await _setze(a)
	await _bis(a, 100.0 / 3.6)
	Input.action_press("vorwaerts", 1.0)
	Input.action_press("links", 1.0)
	var roll := 0.0
	for i in 150:
		await physics_frame
		roll = maxf(roll, absf(_roll(a)))
	_los()
	_check("kein_ueberschlag", roll < 25.0 and a.global_basis.y.y > 0.8, "groesste Neigung %.0f Grad bei Volleinschlag aus 100 km/h" % roll)


func _kamera(a) -> void:
	var cam: Camera3D = welt.kamera._kamera
	var k = welt.kamera
	await _setze(a)
	await _takte(30)
	await RenderingServer.frame_pre_draw
	var fov_steh := cam.fov
	var arm_steh: float = cam.global_position.distance_to(a.global_position)
	await _bis(a, 100.0 / 3.6)
	Input.action_press("vorwaerts", 0.7)
	await _takte(60)
	await RenderingServer.frame_pre_draw
	var fov_schnell := cam.fov
	var arm_schnell: float = cam.global_position.distance_to(a.global_position)
	await _foto("schnell")
	_los()
	_check("kamera_weite", fov_steh <= 72.0 and fov_schnell >= 78.0, "Bildwinkel %.0f im Stand, %.0f bei 100 km/h" % [fov_steh, fov_schnell])
	_check("kamera_abstand", arm_schnell >= arm_steh * 1.08, "Abstand %.1f m im Stand, %.1f m bei 100 km/h" % [arm_steh, arm_schnell])
	# Nach einer Kurve dreht die Kamera von selbst hinter den Wagen.
	await _setze(a)
	await _bis(a, 40.0 / 3.6)
	Input.action_press("vorwaerts", 0.5)
	Input.action_press("links", 1.0)
	await _takte(80)
	Input.action_release("links")
	var t := 0
	var hinter := false
	while t < 180:
		await physics_frame
		t += 1
		var vor: Vector3 = -a.global_basis.z
		var soll := atan2(-vor.x, -vor.z)
		if absf(angle_difference(k.yaw, soll)) < deg_to_rad(8.0):
			hinter = true
			break
	_los()
	_check("kamera_nachfuehren", hinter and t * TAKT <= 1.0, "hinter dem Wagen nach %.2f s" % (t * TAKT))
	# Im Rutschen schaut die Kamera in die Fahrtrichtung, nicht stur auf die Nase.
	await _setze(a)
	await _bis(a, 60.0 / 3.6)
	Input.action_press("links", 1.0)
	await _takte(6)
	Input.action_press("handbremse", 1.0)
	await _takte(40)
	var v: Vector3 = a.linear_velocity
	var fahrt := atan2(-v.x, -v.z)
	var nase := atan2(a.global_basis.z.x, a.global_basis.z.z)
	var zur_fahrt := rad_to_deg(absf(angle_difference(k.yaw, fahrt)))
	var zur_nase := rad_to_deg(absf(angle_difference(k.yaw, nase)))
	await _foto("drift")
	_los()
	_check("kamera_fahrtrichtung", zur_fahrt < zur_nase, "Kamera zur Fahrtrichtung %.0f Grad, zur Nase %.0f Grad" % [zur_fahrt, zur_nase])


## Ein Sportwagen beschleunigt deutlich schneller und faehrt schneller.
func _sport() -> void:
	var s = load("res://scripts/auto.gd").new()
	s.modell = "sport"
	welt.add_child(s)
	s.global_position = Vector3(20, HOEHE + 0.6, 1000)
	await _takte(10)
	welt._aussteigen()
	await _takte(10)
	welt._steige_ein(s)
	await _setze(s, Vector3(20, HOEHE + 0.6, 1000))
	var t := await _bis(s, 100.0 / 3.6)
	_check("sport_null_auf_hundert", t >= 3.5 and t <= 6.0, "%.1f s (GTA V Sportwagen 4–5,5 s)" % t)
	welt._aussteigen()
	await _takte(10)
	s.queue_free()
	welt._steige_ein(welt.auto)
	await _takte(10)


## Aufprall mit 50 km/h gegen eine Mauer: Delle an der Front, Schaden, kein Durchfahren.
func _aufprall(a) -> void:
	var mauer := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 4, 1)
	form.shape = box
	mauer.add_child(form)
	welt.add_child(mauer)
	mauer.global_position = Vector3(0, HOEHE + 2.0, 1000 - 60)
	await _setze(a)
	var vorher: Mesh = a._karosserie.mesh
	var leben: float = a.leben
	await _bis(a, 50.0 / 3.6)
	Input.action_press("vorwaerts", 1.0)
	var n := 0
	while a.global_position.z > 1000 - 70 and n < 600:
		await physics_frame
		n += 1
	await _takte(30)
	_los()
	await _foto("aufprall")
	var verbeult: bool = a._karosserie.mesh != vorher
	var vor_mauer: bool = a.global_position.z > 1000 - 60
	_check("aufprall_delle", verbeult and a.leben < leben and vor_mauer, "Delle=%s, Leben %.0f -> %.0f, vor der Mauer=%s" % [verbeult, leben, a.leben, vor_mauer])
	mauer.queue_free()


# --- Echte Strassen ---------------------------------------------------------------------

func _boden(x: float, z: float, ohne: Array[RID] = []) -> Vector3:
	var raum: PhysicsDirectSpaceState3D = welt.get_world_3d().direct_space_state
	var t := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 200, z), Vector3(x, -50, z), 1, ohne))
	return Vector3(x, -999, z) if t.is_empty() else t["position"]


## Wagen auf die Strasse stellen, Nase zum Ziel; wartet, bis der Sektor Boden hat.
func _setze_strasse(a, von: Vector2, nach: Vector2) -> bool:
	_los()
	var frist := Time.get_ticks_msec() + 30000
	a.freeze = true
	a.global_position = Vector3(von.x, 100, von.y)
	var ohne: Array[RID] = [a.get_rid()]
	var b := _boden(von.x, von.y, ohne)
	while b.y < -900 and Time.get_ticks_msec() < frist:
		await _sek(0.5)
		b = _boden(von.x, von.y, ohne)
	if b.y < -900:
		return false
	var r := nach - von
	await _versetze(a, Transform3D(Basis(Vector3.UP, atan2(-r.x, -r.y)), b + Vector3(0, 0.8, 0)))
	await _takte(60)
	return true


## Lange Gerade im Westen (663 m): Vollgas, Spur halten, Bodenkontakt, wieder anhalten.
func _strasse(a) -> void:
	var von := Vector2(-1439.1, 31.9)
	var nach := Vector2(-1116.4, 611.0)
	if not await _setze_strasse(a, von, nach):
		_check("strasse_boden", false, "Sektor ohne Boden")
		return
	var linie := (nach - von).normalized()
	# Fremdverkehr auf dieser Strecke ruhen lassen: gemessen wird der Belag, nicht der Bus davor.
	var still := _verkehr_ruht(von, nach, true)
	Input.action_press("vorwaerts", 1.0)
	var spitze := 0.0
	var quer := 0.0
	var ohne := 0
	var laengste := 0
	var neig := 0.0
	var t80 := INF
	for i in 720:
		await physics_frame
		spitze = maxf(spitze, _vor(a))
		if _vor(a) * 3.6 >= 80.0 and t80 == INF:
			t80 = i * TAKT
		var p := Vector2(a.global_position.x, a.global_position.z) - von
		quer = maxf(quer, absf(p.cross(linie)))
		var kontakt := 0
		for r in a._raeder:
			kontakt += 1 if r.is_in_contact() else 0
		ohne = ohne + 1 if kontakt == 0 else 0
		laengste = maxi(laengste, ohne)
		neig = maxf(neig, maxf(absf(_roll(a)), absf(_nick(a))))
		if p.dot(linie) > 560.0:
			break
	await _foto("strasse")
	_los()
	# Vollbremsung auf echtem Belag: Weg gegen die Physik (v²/2a mit 0,8 g) plus Reaktion des Wagens.
	var v0 := _vor(a)
	var ab: Vector3 = a.global_position
	Input.action_press("rueckwaerts", 1.0)
	var n := 0
	while _vor(a) > 0.3 and n < 600:
		await physics_frame
		n += 1
	_los()
	var weg: float = a.global_position.distance_to(ab)
	var soll := v0 * v0 / (2.0 * 7.85)
	_verkehr_ruht(von, nach, false, still)
	_check("strasse_tempo", t80 < 8.0, "0-80 km/h in %.1f s auf der echten Strasse, Spitze %.0f km/h" % [t80, spitze * 3.6])
	_check("strasse_spur", quer < 3.5, "weicht ohne Lenken %.1f m von der Linie ab" % quer)
	_check("strasse_kontakt", laengste * TAKT < 0.25 and neig < 12.0, "laengster Sprung %.2f s, groesste Neigung %.0f Grad" % [laengste * TAKT, neig])
	_check("strasse_halt", v0 > 15.0 and weg < soll * 1.35 + 2.0, "aus %.0f km/h %.1f m Bremsweg (Physik %.1f m)" % [v0 * 3.6, weg, soll])


## Steile Strasse (12 %): bergauf anfahren, am Hang ohne Gas stehen bleiben.
func _hang(a) -> void:
	# Steilste gerade Fahrspur aus daten/verkehr.json (rund 12 %).
	var p1 := Vector2(-342.9, -444.7)
	var p2 := Vector2(-368.5, -448.4)
	var b1 := _boden(p1.x, p1.y)
	if b1.y < -900:
		a.global_position = Vector3(p1.x, 100, p1.y)
		await _sek(3.0)
		b1 = _boden(p1.x, p1.y)
	var b2 := _boden(p2.x, p2.y)
	var unten := p1 if b1.y < b2.y else p2
	var oben := p2 if b1.y < b2.y else p1
	if not await _setze_strasse(a, unten, oben):
		_check("hang_boden", false, "Sektor ohne Boden")
		return
	var start: Vector3 = a.global_position
	Input.action_press("vorwaerts", 1.0)
	await _takte(150)
	_los()
	var hoch: float = a.global_position.y - start.y
	# Bei 12 % zieht die Schwerkraft 1,2 m/s² ab; ein Kleinwagen schafft dann noch gut 2 m/s²,
	# also rund 6 m Weg und 0,7 m Hoehe in 2,5 s. Wer zurueckrollt oder kaum vorankommt, faellt durch.
	_check("hang_bergauf", hoch > 0.6, "in 2,5 s %.1f m hoeher (Gefaelle %.0f %%)" % [hoch, absf(b2.y - b1.y) / p1.distance_to(p2) * 100.0])
	# Ohne Gas und ohne Bremse am Hang: der Wagen haelt (wie in GTA V), statt zurueckzurollen.
	Input.action_press("rueckwaerts", 1.0)
	var n := 0
	while _vor(a) > 0.3 and n < 240:
		await physics_frame
		n += 1
	_los()
	await _takte(10)
	var ort: Vector3 = a.global_position
	await _takte(180)
	var rollt: float = a.global_position.distance_to(ort)
	await _foto("hang")
	_check("hang_steht", rollt < 0.3, "rollt in 3 s %.2f m" % rollt)


## Verkehrsautos nahe der Linie ausblenden (an) oder zurueckholen (aus, mit der Liste von vorher).
func _verkehr_ruht(von: Vector2, nach: Vector2, an: bool, liste: Array = []) -> Array:
	if not an:
		for e in liste:
			var w = e[0]
			if is_instance_valid(w):
				w.process_mode = Node.PROCESS_MODE_INHERIT
				w.collision_layer = e[1]
				w.visible = true
		return []
	var raus := []
	var l := (nach - von)
	for w in welt.verkehr.autos:
		if not is_instance_valid(w):
			continue
		var p := Vector2(w.global_position.x, w.global_position.z) - von
		var t := clampf(p.dot(l) / l.length_squared(), 0.0, 1.0)
		if p.distance_to(l * t) < 40.0:
			raus.append([w, w.collision_layer])
			w.process_mode = Node.PROCESS_MODE_DISABLED
			w.collision_layer = 0
			w.visible = false
	return raus
