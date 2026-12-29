extends SceneTree
## Godot --path Godot -s res://pruefung/besitz.gd -- --testkonto
## Kaufbare Häuser und Geschäfte: Kauf, Kasse, Spielstand, Aufträge, Schilder, Heimkehr.
## --bild=PFAD legt je Objekt ein Bild ab.

var ok := true


func _initialize() -> void:
	_los.call_deferred()


func _p(name: String, gut: bool, dazu: Variant = "") -> void:
	ok = ok and gut
	print("BESITZ_TEST %s ok=%s %s" % [name, gut, dazu])


func _los() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	var konto: Node = root.get_node("Konto")
	var b: Node = welt.besitz
	var bild := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			bild = a.trim_prefix("--bild=")
	if konto._pfad != "":
		_p("fluechtiges_konto", false)
		quit(1)
		return
	var frist := Time.get_ticks_msec() + 75000
	while not welt.drehbuch.bereit and Time.get_ticks_msec() < frist:
		await process_frame
	if not welt.drehbuch.bereit:
		_p("welt_bereit", false, "nach 75 s nicht geladen")
		quit(1)
		return
	_p("objekte", b.objekte.size() == 6)

	# Daten: Orte bekannt, Fristen zu schaffen (zu Fuß 4 m/s, im Wagen 9 m/s, Umweg 1,4).
	var knapp := []
	for o: Dictionary in b.objekte:
		for m: Dictionary in o.auftraege:
			var von: Vector3 = b.ort_von(o)
			var nach_jagd := false
			for s: Dictionary in m.stufen:
				if s.art == "stelle":
					nach_jagd = true
				if not s.has("ort"):
					continue
				if not welt.drehbuch._kenne_ort(s.ort):
					knapp.append([m.id, s.ort, "unbekannt"])
					continue
				var ziel: Vector3 = welt.drehbuch.ort_von(s.ort)
				var weit := 900.0 if nach_jagd else Vector2(ziel.x - von.x, ziel.z - von.z).length()
				nach_jagd = false
				var noetig := weit * 1.4 / (9.0 if s.art == "bring" else 4.0) + 15.0
				if s.zeit < noetig:
					knapp.append([m.id, s.ort, s.zeit, roundi(noetig)])
				von = ziel
	_p("auftraege_schaffbar", knapp.is_empty(), knapp)

	# Kauf und Kasse
	var eis: Dictionary = b.objekt("eis")
	konto._stand["geld"] = 2999
	welt.polizei.verwische()
	_p("zu_wenig_geld", not b.kaufe(eis) and konto.geld() == 2999 and b.angebot(b.ort_von(eis)).contains("fehlen 1 €"), b.angebot(b.ort_von(eis)))
	konto._stand["geld"] = 5000
	_p("angebot_kauf", b.angebot(b.ort_von(eis)).begins_with("E  ") and welt.innen.angebot(b.ort_von(eis)).contains("kaufen"))
	_p("kauf", b.kaufe(eis) and konto.geld() == 2000 and konto.hat_besitz("eis"))
	_p("kein_doppelkauf", not b.kaufe(eis) and konto.geld() == 2000)
	_p("ertrag_anfang", is_equal_approx(b.ertrag(eis), 15.0))
	b._wirtschafte(240.0)
	_p("einnahmen", absi(b.kassenstand(eis) - 60) <= 1, b.kassenstand(eis))
	b._wirtschafte(1e6)
	_p("kasse_begrenzt", b.kassenstand(eis) == 900)
	_p("kasse_leeren", b.leere_kasse(eis) == 900 and konto.geld() == 2900 and b.kassenstand(eis) == 0)
	konto.setze_kasse("roesterei", 500.0)
	_p("fremde_kasse", not konto.hat_besitz("roesterei"))

	# Spielstand
	konto.setze_kasse("eis", 12.75)
	var zurueck: Dictionary = konto._spielstand(JSON.parse_string(JSON.stringify(konto._stand)))
	_p("speichern_laden", is_equal_approx(float(zurueck.besitz.eis), 12.75))
	_p("alter_spielstand", konto._spielstand({"geld": 70, "version": 1}).besitz is Dictionary)
	konto.setze_kasse("eis", 0.0)

	# Aufträge: jeder Schritt im Drehbuch, danach voller Ertrag.
	_p("angebot_auftrag", b.angebot(b.ort_von(eis)).contains("Sahne"), b.angebot(b.ort_von(eis)))
	welt.drehbuch.test_modus = true
	for m: Dictionary in eis.auftraege:
		var vorher: int = konto.geld()
		var gestartet: bool = welt.drehbuch.starte_auftrag(m)
		var bis := Time.get_ticks_msec() + 6000
		while welt.drehbuch.laeuft() and Time.get_ticks_msec() < bis:
			await process_frame
		_p("auftrag_" + m.id, gestartet and konto.hat_mission(m.id) and konto.geld() == vorher + int(m.lohn))
	welt.drehbuch.test_modus = false
	_p("ertrag_voll", is_equal_approx(b.ertrag(eis), 60.0) and b.naechster_auftrag(eis).is_empty())
	welt.polizei.setze_sterne(1)
	_p("fahndung_sperrt", not b.angebot(b.ort_von(eis)).begins_with("E  "))
	welt.polizei.verwische()

	# Schilder: stehen auf dem Boden, nicht in der Wand, davor ist Platz für die Figur.
	var kamera := Camera3D.new()
	szene.add_child(kamera)
	kamera.make_current()
	welt.stadt.fokus = kamera
	var nur := ""   # --nur=paketdienst,eis prüft nur diese Schilder
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nur="):
			nur = a.trim_prefix("--nur=")
	for o: Dictionary in b.objekte:
		if nur != "" and not o.id in nur.split(","):
			continue
		var ort: Vector3 = b.ort_von(o)
		var blick := Vector3(o.blick[0], 0, o.blick[1]).normalized()
		kamera.position = ort + blick * 4.5 + blick.rotated(Vector3.UP, 0.9) * 1.5 + Vector3.UP * 1.7
		kamera.look_at(ort + Vector3.UP * 0.9)
		var bis := Time.get_ticks_msec() + 15000
		while not is_instance_valid(b.gestellt.get(o.id)) and Time.get_ticks_msec() < bis:
			await process_frame
		if not is_instance_valid(b.gestellt.get(o.id)):
			_p("schild_" + o.id, false, "fehlt")
			continue
		for i in 3:
			await physics_frame
		var schild: StaticBody3D = b.gestellt[o.id]
		var raum := szene.get_world_3d().direct_space_state
		var q := PhysicsShapeQueryParameters3D.new()
		var kasten := BoxShape3D.new()
		kasten.size = Vector3(0.6, 0.7, 0.45)
		q.shape = kasten
		q.transform = schild.global_transform.translated_local(Vector3.UP * 0.75)
		q.collision_mask = 25
		q.exclude = [schild.get_rid()]
		var im_weg := raum.intersect_shape(q, 4).map(func(t: Dictionary) -> String: return str(t.collider))
		var kapsel := CapsuleShape3D.new()
		kapsel.radius = 0.35
		kapsel.height = 1.7
		q.shape = kapsel
		var steh := raum.intersect_ray(PhysicsRayQueryParameters3D.create(ort + blick * 1.2 + Vector3.UP * 2, ort + blick * 1.2 + Vector3.DOWN * 2, 1))
		var stand: Vector3 = steh.get("position", Vector3.INF)
		q.collision_mask = 17
		q.transform = Transform3D(Basis.IDENTITY, stand + Vector3.UP * 1.1)
		var voll := raum.intersect_shape(q, 4).filter(func(t: Dictionary) -> bool: return t.collider is StaticBody3D)
		_p("schild_" + o.id, im_weg.is_empty() and stand.is_finite() and voll.is_empty()
				and absf(schild.global_position.y - ort.y) < 0.6 and not b.bei(stand).is_empty(),
				[schild.global_position, im_weg, voll.size()])
		if bild != "":
			for i in 40:
				await process_frame
			root.get_texture().get_image().save_png("%s_%s.png" % [bild, o.id])

	if nur != "":
		quit(0 if ok else 1)
		return
	# Heimkehr
	konto._stand["geld"] = 2500
	b.kaufe(b.objekt("wohnung"))
	await b.heimkehr(welt)
	for i in 60:
		await physics_frame
	var heim: Vector3 = b.ort_von(b.objekt("wohnung"))
	_p("heimkehr", welt.spieler.global_position.distance_to(heim) < 3.5, welt.spieler.global_position)
	_p("ausruhen_angebot", b.angebot(heim) == "E  Ausruhen und speichern")
	welt.spieler.leben = 20.0
	var uhr: float = welt.wetter.stunde
	welt.spieler.global_position = heim + Vector3.UP * 0.1
	_p("ausruhen", b.bediene(welt.spieler) and welt.spieler.leben == 100.0 and absf(fposmod(welt.wetter.stunde - uhr, 24.0) - 8.0) < 0.2)
	if bild != "":
		welt.kamera._kamera.make_current()
		for i in 40:
			await process_frame
		root.get_texture().get_image().save_png(bild + "_daheim.png")
		welt.karte.schalte_vollkarte(true)
		for i in 10:
			await process_frame
		root.get_texture().get_image().save_png(bild + "_karte.png")
		welt.karte.schalte_vollkarte(false)
	print("BESITZ_TEST gesamt ok=%s" % ok)
	quit(0 if ok else 1)
