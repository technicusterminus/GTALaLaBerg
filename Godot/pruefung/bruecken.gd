extends "res://pruefung/alltagstest.gd"
## Nachgereichte Brücken (Tools/baue_bruecken.py): Belag ohne Loch und Kante, Stege betretbar,
## Überfahrt mit dem echten Wagen in beide Richtungen, Geländer und Treppen.
## Mit --nur=Name[,Name] nur einzelne Brücken, mit --bild=<Präfix> je Brücke ein Bild.
const PLAN := preload("res://strecke/bruecken.json")
const STUFE_FAHRBAHN := 0.06
const STUFE_STEG := 0.28
var s
var kamera: Camera3D
var _koerper := ""


func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null:
		await physics_frame
	s = welt.spieler
	welt.polizei.set_physics_process(false)
	welt.wetter.stunde = 13.5
	welt.wetter.minuten_je_sekunde = 0.0
	kamera = Camera3D.new()
	welt.add_child(kamera)
	var nur := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nur="):
			nur = a.trim_prefix("--nur=").split(",")
	for id: String in PLAN.data.sektoren:
		for b: Dictionary in PLAN.data.sektoren[id].bruecken:
			if nur.is_empty() or b.name in nur:
				await _bruecke(id, b)
	_pruefe("Maus_frei", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, Input.mouse_mode)
	print("BRUECKEN Ende fehler=", fehler)
	quit(0 if fehler == 0 else 1)


func _ort(station: Array, quer := 0.0) -> Vector3:
	return Vector3(station[0] + station[3] * quer, station[1], station[2] + station[4] * quer)


func _bruecke(id: String, b: Dictionary) -> void:
	var st: Array = b.stationen
	if st.is_empty():
		await _durchgang(id, b)
		return
	var mitte := _ort(st[st.size() / 2])
	s.global_position = mitte + Vector3.UP * 1.2
	s.velocity = Vector3.ZERO
	s.set_physics_process(false)
	kamera.position = mitte + Vector3(9, 6, 9)
	kamera.look_at(mitte)
	welt.stadt._aktualisiere()
	var frist := Time.get_ticks_msec() + 45000
	while not (welt.stadt.ist_geladen(id) and _nachbarn(st)) and Time.get_ticks_msec() < frist:
		await process_frame
	await _warte(6)
	var strasse: bool = b.bauart in ["verbund", "kanalstrasse", "bahnstrasse"]
	# Räder beider Spuren; an der engen Kolpingbrücke ist die Fahrbahn nur 3,7 m breit.
	var rad := 1.6 if b.name == "AdolphKolpingStrasse" else 2.4
	var spuren := [-0.8, 0.8, -rad, rad, -(st[0][5] - 0.95), st[0][6] - 0.95] if strasse else [0.0]
	for q: float in spuren:
		var auto := absf(q) < 2.5 and strasse
		_profil(b.name, st, q, STUFE_FAHRBAHN if auto else STUFE_STEG, 4.0 if auto else 1.2)
	await _gelaender(b, st)
	for t: Dictionary in b.get("treppen", []):
		await _treppe(b.name, t)
	if strasse:
		await _ueberfahrt(b.name, st, false)
		await _ueberfahrt(b.name, st, true)
		await _ki(b.name, st)
	s.set_physics_process(true)


func _nachbarn(st: Array) -> bool:
	var aus := (_ort(st[-1]) - _ort(st[0])).normalized() * 9.0
	for ort: Vector3 in [_ort(st[0]) - aus, _ort(st[-1]) + aus]:
		var e: Dictionary = welt.stadt.eintrag_fuer(ort)
		if not e.is_empty() and not welt.stadt.ist_geladen(e.id):
			return false
	return true


## Trittfläche unter einem Punkt. Fahrzeuge und Figuren zählen nicht.
func _boden(p: Vector3, hoch := 1.4, tief := 1.4) -> float:
	var frage := PhysicsRayQueryParameters3D.create(p + Vector3.UP * hoch, p + Vector3.DOWN * tief, 1)
	for i in 6:
		var t: Dictionary = welt.get_world_3d().direct_space_state.intersect_ray(frage)
		if t.is_empty():
			return NAN
		if t.collider is StaticBody3D and not t.collider is AnimatableBody3D:
			_koerper = t.collider.name
			return t.position.y
		frage.exclude = frage.exclude + [t.rid]
	return NAN


## Verlängert die Achse an beiden Enden und tastet sie im Abstand von 25 cm ab.
func _profil(name: String, st: Array, quer: float, stufe: float, vorlauf: float) -> void:
	var linie := PackedVector3Array()
	var a := _ort(st[0], quer)
	var z := _ort(st[-1], quer)
	var hin := (_ort(st[1], quer) - a) * Vector3(1, 0, 1)
	var weg := (z - _ort(st[-2], quer)) * Vector3(1, 0, 1)
	linie.append(a - hin.normalized() * vorlauf)
	for station: Array in st:
		linie.append(_ort(station, quer))
	linie.append(z + weg.normalized() * vorlauf)
	var loch := 0
	var sprung := 0.0
	var stelle := 0.0
	var wo := ""
	var letzte := NAN
	var steigung := 0.0
	var s_weg := -vorlauf
	for i in range(1, linie.size()):
		var n := maxi(1, ceili(linie[i - 1].distance_to(linie[i]) / 0.25))
		for j in n:
			var p := linie[i - 1].lerp(linie[i], j / float(n))
			if is_finite(letzte):
				p.y = letzte
			var y := _boden(p)
			if not is_finite(y):
				loch += 1
				continue
			# Kante ist, was von der bisherigen Steigung abweicht.
			var kante := y - letzte - steigung
			if is_finite(letzte) and absf(kante) > absf(sprung):
				sprung = kante
				stelle = s_weg + Vector2(p.x - linie[i - 1].x, p.z - linie[i - 1].z).length()
				wo = "%.2f nach %.2f auf %s bei %s" % [letzte, y, _koerper, p]
			steigung = clampf(y - letzte, -0.04, 0.04) if is_finite(letzte) else 0.0
			letzte = y
		s_weg += linie[i - 1].distance_to(linie[i])
	_pruefe("%s_Profil_%.1f" % [name, quer], loch == 0 and absf(sprung) <= stufe,
			"Löcher %d, größte Stufe %.3f m bei %.1f m, %s" % [loch, sprung, stelle, wo])


## Die Figur läuft in der Mitte beider Seiten gegen das Geländer.
func _gelaender(b: Dictionary, st: Array) -> void:
	var m: Array = st[st.size() * 2 / 3 if b.has("treppen") else st.size() / 2]
	for seite: int in [-1, 1]:
		var rand: float = m[5] if seite < 0 else m[6]
		var start := _ort(m, seite * (rand - 0.65))
		s.set_physics_process(true)
		s.setze_auf_boden(start + Vector3.UP * 0.6)
		await _warte(6)
		var hinaus := Vector3(m[3], 0, m[4]) * seite
		welt.kamera.yaw = atan2(-hinaus.x, -hinaus.z)
		welt.kamera.folge_yaw = NAN
		Input.action_press("vorwaerts")
		await _warte(70)
		Input.action_release("vorwaerts")
		var quer: float = (s.global_position - _ort(m)).dot(hinaus)
		# Mit Lücke im Plan muss der Weg frei sein: Der Hangwegsteg liegt auf der Neuen Bergstraße.
		if b.get("luecken", []).any(func(l: Array) -> bool: return int(l[0]) == seite and m[7] > l[1] and m[7] < l[2]):
			_pruefe("%s_frei_%d" % [b.name, seite], quer > rand + 1.0 and absf(s.global_position.y - start.y) < 0.6,
					"Abstand %.2f von %.2f m, Höhe %+.2f" % [quer, rand, s.global_position.y - start.y])
			await _warte(4)
			continue
		_pruefe("%s_Gelaender_%d" % [b.name, seite], quer < rand + 0.1 and quer > rand - 0.9 and s.global_position.y > start.y - 0.4,
				"Abstand %.2f von %.2f m, Höhe %+.2f" % [quer, rand, s.global_position.y - start.y])
		await _warte(4)
	s.set_physics_process(false)


func _treppe(name: String, t: Dictionary) -> void:
	var weg := Vector3(t.dx, 0, t.dz)
	var oben := Vector3(t.x, t.oben, t.z)
	var lauf: float = ceilf((t.oben - t.unten) / 0.17) * 0.30
	s.set_physics_process(true)
	s.setze_auf_boden(Vector3(t.x, t.unten + 0.5, t.z) + weg * (lauf + 0.9))
	await _warte(10)
	welt.kamera.yaw = atan2(weg.x, weg.z)
	welt.kamera.folge_yaw = NAN
	Input.action_press("vorwaerts")
	var erreicht := false
	for i in 200:
		await physics_frame
		if (s.global_position - oben).dot(weg) < -0.3:
			erreicht = true
			break
	Input.action_release("vorwaerts")
	_pruefe("%s_Treppe_%.0f" % [name, t.x], erreicht and absf(s.global_position.y - t.oben) < 0.35, s.global_position - oben)
	s.set_physics_process(false)


## Unterführung ohne Brückendeck: in beide Richtungen durchgehen, Kopffreiheit messen.
func _durchgang(id: String, b: Dictionary) -> void:
	var gang: Array[Vector3] = []
	for p: Array in b.gang:
		gang.append(Vector3(p[0], p[1], p[2]))
	s.global_position = gang[0] + Vector3.UP * 1.5
	s.velocity = Vector3.ZERO
	s.set_physics_process(false)
	var frist := Time.get_ticks_msec() + 45000
	welt.stadt._aktualisiere()
	while not welt.stadt.ist_geladen(id) and Time.get_ticks_msec() < frist:
		await process_frame
	await _warte(60)
	# Der Bahndamm entsteht erst in der Nähe. Ohne ihn wäre die Kopffreiheit nicht gemessen.
	while welt.find_child("Bahndamm_*", true, false) == null and Time.get_ticks_msec() < frist:
		await process_frame
	await _warte(6)
	var frei := INF
	var decke_an := ""
	var stufe := 0.0
	var wo := gang[0]
	var alt := NAN
	for i in range(1, gang.size()):
		var schritte := ceili(gang[i - 1].distance_to(gang[i]) / 0.25)
		for k in schritte:
			var p := gang[i - 1].lerp(gang[i], k / float(schritte))
			var y := _boden(p, 1.0, 2.5)
			if not is_finite(y):
				stufe = INF
				wo = p
				continue
			if is_finite(alt) and absf(y - alt) > stufe:
				stufe = absf(y - alt)
				wo = p
			alt = y
			var decke := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 0.3, p.z), Vector3(p.x, y + 6.0, p.z), 1)
			decke.exclude = [s.get_rid()]
			var t: Dictionary = welt.get_world_3d().direct_space_state.intersect_ray(decke)
			if not t.is_empty() and t.position.y - y < frei:
				frei = t.position.y - y
				decke_an = "%s bei %s" % [t.collider.get_path().get_concatenated_names().right(70), t.position]
	_pruefe(b.name + "_Profil", stufe <= STUFE_STEG, "größte Stufe %.2f m bei %s" % [stufe, wo])
	_pruefe(b.name + "_Kopffreiheit", is_finite(frei) and frei > 2.1, "%.2f m unter %s" % [frei, decke_an])
	for t: Dictionary in b.treppen:
		await _treppe(b.name, t)
	for zurueck in [false, true]:
		var weg := gang.duplicate()
		if zurueck:
			weg.reverse()
		s.set_physics_process(true)
		s.setze_auf_boden(weg[0] + Vector3.UP * 0.6)
		await _warte(10)
		welt.kamera.folge_yaw = NAN
		Input.action_press("vorwaerts")
		var ziel := 1
		for i in 1500:
			var hin: Vector3 = weg[ziel] - s.global_position
			welt.kamera.yaw = atan2(-hin.x, -hin.z)
			await physics_frame
			if Vector2(hin.x, hin.z).length() < 0.7:
				ziel += 1
				if ziel == weg.size():
					break
		Input.action_release("vorwaerts")
		_pruefe("%s_%s" % [b.name, "zurueck" if zurueck else "hin"], ziel == weg.size(), "Punkt %d von %d, %s" % [ziel, weg.size(), s.global_position])
		if ziel < weg.size():
			var vor: Vector3 = (weg[ziel] - s.global_position) * Vector3(1, 0, 1)
			var stoss := KinematicCollision3D.new()
			if s.test_move(s.global_transform.translated(Vector3.UP * 0.12), vor, stoss):
				print("   Kontakt %s bei %s Normale %s" % [str(stoss.get_collider().get_path()).right(60), stoss.get_position(), stoss.get_normal()])
			for h: float in [0.15, 0.5, 1.0, 1.5]:
				var von: Vector3 = s.global_position + Vector3.UP * h
				var strahl := PhysicsRayQueryParameters3D.create(von, von + (weg[ziel] - s.global_position).normalized() * 1.5)
				strahl.exclude = [s.get_rid()]
				var t: Dictionary = welt.get_world_3d().direct_space_state.intersect_ray(strahl)
				if not t.is_empty():
					print("   Hindernis %.2f m hoch: %s %s" % [h, t.collider.get_path().get_concatenated_names().right(70), t.position])
	s.set_physics_process(true)


## Verkehr auf seiner wirklichen Route und eine Streife über das Straßennetz: Beide müssen
## auf dem Deck fahren, nicht darin und nicht darüber.
func _ki(name: String, st: Array) -> void:
	var mitte := _ort(st[st.size() / 2])
	var lang := _ort(st[0]).distance_to(_ort(st[-1]))
	s.global_position = mitte + Vector3.UP * 25.0
	kamera.make_current()
	var gefunden := false
	for auto in welt.verkehr.autos:
		if not is_instance_valid(auto) or auto.breiten.is_empty():
			continue
		var r: PackedVector3Array = auto.weg.route
		var nah := -1
		for i in r.size():
			if Vector2(r[i].x - mitte.x, r[i].z - mitte.z).length() < 5.5:
				nah = i
				break
		var vor := ceili((lang * 0.5 + 12.0) / 9.0)
		if nah < vor or nah + vor >= r.size():
			continue
		gefunden = true
		_raeume(mitte, auto)
		auto.set_physics_process(true)
		auto.weg.ort = r[nah - vor]
		auto.weg.index = nah - vor + 1
		auto.weg.richtung = 1
		await _messe(name + "_Verkehr", auto, r[nah + vor])
		break
	if not gefunden:
		print("ALLTAG ", name, "_Verkehr keine Route führt hierüber")
	var polizei = welt.polizei
	var aus := (_ort(st[-1]) - _ort(st[0])).normalized()
	var a: int = polizei._naechster_knoten(_ort(st[0]) - aus * 12.0, aus)
	var z: int = polizei._naechster_knoten(_ort(st[-1]) + aus * 12.0, aus)
	var weg := PackedVector3Array()
	for k: int in polizei._pfad(a, z):
		weg.append(polizei._knoten[k])
	if weg.size() < 2:
		_pruefe(name + "_Streife", false, "kein Weg im Netz")
		return
	_raeume(mitte, null)
	var streife = load("res://scripts/verkehrsauto.gd").new()
	streife.modell = "kombi"
	welt.add_child(streife)
	streife.setze_lage(weg[0], weg[1] - weg[0])
	streife.folge_weg(preload("res://scripts/brueckenplan.gd").verdichtet(weg), 40.0)
	await _messe(name + "_Streife", streife, weg[-1])
	streife.queue_free()


## Fremde Wagen im Umkreis abstellen, sonst misst der Test einen Stau statt der Brücke.
func _raeume(mitte: Vector3, ausser) -> void:
	for auto in welt.verkehr.autos:
		if is_instance_valid(auto) and auto != ausser and auto.position_jetzt().distance_to(mitte) < 130.0:
			auto.parke()


func _messe(name: String, auto, ziel: Vector3) -> void:
	var tief := 0.0
	var hoch := 0.0
	var proben := 0
	var wo := Vector3.ZERO
	var da := false
	var start: Vector3 = auto.position_jetzt()
	var naechst := INF
	for i in 25 * Engine.physics_ticks_per_second:
		await physics_frame
		var p: Vector3 = auto.position_jetzt()
		# Erst nach der Umsetzung messen, die ersten Schritte liegen noch am alten Ort.
		if i > 30 and i % 6 == 0:
			var y := _boden(p, 2.0, 2.0)
			if is_finite(y):
				proben += 1
				if absf(p.y - y) > maxf(hoch, -tief):
					wo = p
				hoch = maxf(hoch, p.y - y)
				tief = minf(tief, p.y - y)
		naechst = minf(naechst, Vector2(p.x - ziel.x, p.z - ziel.z).length())
		# Spurversatz und Überholen führen bis gut 6 m am Routenpunkt vorbei.
		if naechst < 9.0:
			da = true
			break
	_pruefe(name, da and proben > 5 and hoch < 0.12 and tief > -0.12, "Höhe gegen Belag %.2f bis %+.2f m, %d Proben, Ende %.0f m vor Ziel (nächste %.1f), Start %s, Ziel %s, größte bei %s" % [
			tief, hoch, proben, auto.position_jetzt().distance_to(ziel), naechst, start, ziel, wo])


func _abstand(linie: PackedVector3Array, p: Vector3) -> float:
	var ort := Vector2(p.x, p.z)
	var d := INF
	for k in range(1, linie.size()):
		var a := Vector2(linie[k - 1].x, linie[k - 1].z)
		d = minf(d, ort.distance_to(Geometry2D.get_closest_point_to_segment(ort, a, Vector2(linie[k].x, linie[k].z))))
	return d


func _ueberfahrt(name: String, st: Array, zurueck: bool) -> void:
	var linie := PackedVector3Array()
	for station: Array in st:
		linie.append(_ort(station, 1.6))
	if zurueck:
		linie.clear()
		for i in range(st.size() - 1, -1, -1):
			linie.append(_ort(st[i], -1.6))
	var hin := ((linie[1] - linie[0]) * Vector3(1, 0, 1)).normalized()
	var fort := ((linie[-1] - linie[-2]) * Vector3(1, 0, 1)).normalized()
	var start := linie[0] - hin * 3.0
	linie.append(linie[-1] + fort * 6.0)
	linie.insert(0, start)
	var y := _boden(start)
	if not is_finite(y):
		_pruefe(name + "_Anfahrt", false, start)
		return
	# Vorhandener Verkehr hält die Messfahrt nicht auf.
	welt.verkehr.set_physics_process(false)
	for auto in welt.verkehr.autos:
		if is_instance_valid(auto) and auto.position_jetzt().distance_to(start) < 160.0:
			auto.global_position += Vector3.DOWN * 400.0
			auto.set_physics_process(false)
	var alt = welt.auto
	welt.auto = alt.get_script().new()
	alt.queue_free()
	var wagen = welt.auto
	wagen.freeze = true
	wagen.position = Vector3(start.x, y + 0.9, start.z)
	wagen.rotation.y = atan2(-hin.x, -hin.z)
	welt.add_child(wagen)
	welt._steige_ein(wagen)
	await _warte(4)
	wagen.freeze = false
	await _warte(50)
	Input.action_press("vorwaerts")
	var ziel := linie[-1]
	var abseits := 0.0
	var schlag := 0.0
	var vy: float = wagen.linear_velocity.y
	var fertig := false
	for i in 20 * Engine.physics_ticks_per_second:
		await physics_frame
		var p: Vector3 = wagen.global_position
		var nah := 0
		for k in linie.size():
			if Vector2(linie[k].x - p.x, linie[k].z - p.z).length() < Vector2(linie[nah].x - p.x, linie[nah].z - p.z).length():
				nah = k
		if i > 20:
			abseits = maxf(abseits, _abstand(linie, p))
			schlag = maxf(schlag, absf(wagen.linear_velocity.y - vy))
		vy = wagen.linear_velocity.y
		if Vector2(ziel.x - p.x, ziel.z - p.z).length() < 4.5:
			fertig = true
			break
		var voraus := ziel
		for k in range(nah, linie.size()):
			if Vector2(linie[k].x - p.x, linie[k].z - p.z).length() > 6.0:
				voraus = linie[k]
				break
		var nase := Vector2(-wagen.global_basis.z.x, -wagen.global_basis.z.z).normalized()
		var lenkung := clampf(nase.angle_to(Vector2(voraus.x - p.x, voraus.z - p.z)) * 2.4, -1.0, 1.0)
		Input.action_release("links")
		Input.action_release("rechts")
		if absf(lenkung) > 0.01:
			Input.action_press("rechts" if lenkung > 0.0 else "links", absf(lenkung))
		if wagen.linear_velocity.length() > 11.0:
			Input.action_release("vorwaerts")
		else:
			Input.action_press("vorwaerts")
	for a: String in ["vorwaerts", "links", "rechts"]:
		Input.action_release(a)
	_pruefe("%s_Fahrt_%s" % [name, "zurueck" if zurueck else "hin"], fertig and abseits < 1.9 and schlag < 1.6,
			"am Ziel %s, abseits %.2f m, härtester Schlag %.2f m/s, Ort %s" % [fertig, abseits, schlag, wagen.global_position])
	if not zurueck:
		await _foto(name)
	wagen.linear_velocity = Vector3.ZERO
	wagen.freeze = true
	welt._aussteigen()
	welt.verkehr.set_physics_process(true)
	await _warte(4)
