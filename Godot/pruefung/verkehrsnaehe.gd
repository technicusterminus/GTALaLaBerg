extends SceneTree
## Godot --path Godot -s res://pruefung/verkehrsnaehe.gd -- --testkonto [--ohne-verkehrsnaehe]
## Zählt fahrende Wagen im Umkreis von 210 m an zwölf Straßen. Kein Wagen darf in einem anderen
## stecken, neben der Fahrbahn einfahren oder danach stehen bleiben.
const ORTE := [[-213,378],[-694,194],[-723,741],[-1295,285],[-807,-357],[-1259,-312],[-345,215],[-1672,145],
	[-1100,800],[-500,600],[-1500,-100],[-900,300]]
## --rand: Viertel ohne Rundkurs, dort fahren nur Durchfahrten.
const RAND := [[-860,-1192],[-397,1213],[-1833,1777],[-2074,1905],[-629,1734],[-725,-775],[47,-955],[15,-1114]]


func _initialize() -> void:
	_los.call_deferred()


func _los() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	var naehe: Node = welt.verkehrsnaehe
	var frist := Time.get_ticks_msec() + 150000
	while not welt.drehbuch.bereit and Time.get_ticks_msec() < frist:
		await process_frame
	print("STADT_BEREIT %s nach %.0f s" % [welt.drehbuch.bereit, Time.get_ticks_msec() / 1000.0])
	if not welt.drehbuch.bereit:   # langsamer Rechner: lieber abbrechen als eine leere Stadt messen
		quit(2)
		return
	var s: Node3D = welt.spieler
	s.set_physics_process(false)
	var orte := RAND if "--rand" in OS.get_cmdline_user_args() else ORTE
	var zahlen := []
	var ziele := []
	var ineinander := 0
	var stehend := 0
	var gesamt := 0
	var am_ende := 0
	var luft := 0
	var parker := 0
	for o: Array in orte:
		s.global_position = Vector3(o[0], 60, o[1])   # über den Dächern: niemand bremst für die Figur
		await create_timer(2.5).timeout
		var hier := s.global_position
		var nah := []
		for a in welt.verkehr.autos:
			if is_instance_valid(a) and not a.ist_geparkt() and a.weg.gueltig() \
					and Vector2(a.position_jetzt().x - hier.x, a.position_jetzt().z - hier.z).length() < 210.0:
				nah.append(a)
		var vorher := nah.map(func(a): return a.position_jetzt())
		await create_timer(3.0).timeout
		var raum := s.get_world_3d().direct_space_state
		for i in nah.size():
			var ort: Vector3 = nah[i].position_jetzt()
			gesamt += 1
			if nah[i].weg.am_ende:
				am_ende += 1
			elif ort.distance_to(vorher[i]) < 1.0:
				stehend += 1
			for f in welt.verkehr.parkfelder.get(Vector2i(floori(ort.x / 48.0), floori(ort.z / 48.0)), []):
				if not f.frei and f.lage.origin.distance_to(ort) < 1.6:
					parker += 1
					print("VERKEHRSNAEHE im Parker ", ort, " ", nah[i].modell)
			for j in i:
				# Umrisse statt Kreis: In schmalen Straßen begegnen sich Wagen mit 1,9 m Mittenabstand.
				var d: Vector3 = nah[j].position_jetzt() - ort
				var vor: Vector3 = nah[i].vorwaerts()
				if absf(d.y) < 2.0 and absf(d.dot(vor)) < 3.6 and absf(d.dot(Vector3(-vor.z, 0, vor.x))) < 1.5 \
						and absf(vor.dot(nah[j].vorwaerts())) > 0.7:
					ineinander += 1
					print("VERKEHRSNAEHE ineinander ", ort, " ", nah[i].modell, " ", nah[j].modell)
			if ort.distance_to(hier) < 120.0:
				var q := PhysicsRayQueryParameters3D.create(ort + Vector3.UP * 1.5, ort - Vector3.UP * 1.2, 1, [nah[i].get_rid()])
				if raum.intersect_ray(q).is_empty():
					luft += 1
					print("VERKEHRSNAEHE ohne Boden ", ort)
		zahlen.append(nah.size())
		ziele.append(naehe.ziel(naehe._stellen(hier)))
	print("VERKEHRSNAEHE Wagen ", zahlen, " Wunsch ", ziele, " umgezogen ", naehe.umgezogen, " Pool ", naehe._pool.size())
	var erfuellt := 0
	for i in zahlen.size():
		if zahlen[i] >= maxi(3, ziele[i] - 2):   # mindestens drei, auch wenn der Wunsch klein ist
			erfuellt += 1
	var ok: bool = erfuellt >= orte.size() - 1 and ineinander == 0 and luft == 0 and parker == 0 and stehend <= gesamt * 0.35
	print("VERKEHRSNAEHE_TEST ok=%s erfuellt=%d/%d ineinander=%d ohne_boden=%d im_parker=%d stehend=%d/%d am_ende=%d" % [ok, erfuellt, orte.size(), ineinander, luft, parker, stehend, gesamt, am_ende])
	quit(0 if ok else 1)
