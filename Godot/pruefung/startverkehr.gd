extends "res://pruefung/alltagstest.gd"
## Echte Welt und echter Verkehrsstart. Keine Fahrzeuge per Test versetzen.


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--testkonto" in args or not "--spielbeginn=frei" in args:
		print("STARTVERKEHR benötigt --testkonto und --spielbeginn=frei")
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	# Die schwarze Titelblende der ersten Mission verdeckt sonst die beiden Vergleichsbilder.
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec() + 100000
	while welt.auto == null and Time.get_ticks_msec() < frist:
		await process_frame
	if welt.auto == null:
		_pruefe("Welt", false, "Start abgelaufen")
		quit(1)
		return
	var v = welt.verkehr
	# Die Abhängigkeiten der Fahrzeugskripte benötigen das geladene Konto.
	var anfahrt = load("res://scripts/startverkehr.gd")
	var daten = JSON.parse_string(FileAccess.get_file_as_string("res://daten/verkehr.json"))
	var sonder := get_nodes_in_group("besorgungen").size()
	var fern: int = v.autos.filter(func(a): return a.has_meta("b17") or a.has_meta("b17nord") or a.has_meta("dorf")).size()
	_pruefe("Anzahl", v.autos.size() == daten.autos.size() + sonder + fern and sonder > 0 and fern > 0, [v.autos.size(), sonder, fern])
	var start: Vector2 = anfahrt._eben(welt.spieler.global_position)
	var wagen: Vector2 = anfahrt._eben(welt.auto.global_position)
	var geprueft := 0
	for ort: String in anfahrt.ORTE:
		for e: Dictionary in v.startverkehr.get(ort, []):
			var a = v.autos[e.nr]
			var id := "%s Linie %d" % [ort, e.nr]
			var p: Vector2 = anfahrt._eben(e.ort)
			var abstand: float = p.distance_to(anfahrt.ORTE[ort])
			var frei := minf(p.distance_to(start), p.distance_to(wagen))
			_pruefe(id + " Reichweite", abstand <= 65.0 and frei >= 13.0, [p, abstand, frei])
			_pruefe(id + " Rundkurs", a.weg.rund and v._route(daten.autos[e.nr].p, load("res://scripts/brueckenplan.gd").NETZHOEHE) == a.weg.route, a.weg.route.size())
			var soll: Vector3 = e.mitte + Vector3(-e.blick.z, 0, e.blick.x) * e.spur
			_pruefe(id + " Spur", e.spur >= 0.8 and e.ort.is_equal_approx(soll), [a.modell, e.blick, e.spur])
			var blockiert: bool = not anfahrt._frei(v, a.position_jetzt(), start, wagen)
			_pruefe(id + " besetzter Punkt abgewiesen", blockiert, e.ort)
			geprueft += 1
	_pruefe("Alle Linien", geprueft == 9, geprueft)
	# Die Spielfigur bleibt am Spawn. Das zweite Bild schaut über die Fahrbahn.
	await _warte(10)
	await _foto("_start")
	welt.kamera.yaw = 1.12
	welt.kamera.pitch = -0.14
	await _warte(65)
	await _foto("_klinik")
	await _warte(60)
	await _foto("_klinik_spaeter")
	var bericht: Dictionary = anfahrt.pruefe(v)
	_pruefe("Rollende Fahrzeuge", bericht.ok, bericht)
	for ort: String in anfahrt.ORTE:
		for e: Dictionary in v.startverkehr.get(ort, []):
			var a = v.autos[e.nr]
			var weg: float = e.mitte.distance_to(a.weg.ort)
			var knoten: float = e.ort.distance_to(a.global_position)
			_pruefe("%s Linie %d bewegt" % [ort, e.nr], minf(weg, knoten) > 1.0, [weg, knoten])
	print("STARTVERKEHR_ENDE fehler=", fehler)
	quit(0 if fehler == 0 else 1)
