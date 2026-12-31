extends SceneTree
## Godot --path Godot -s res://pruefung/streife_klinik.gd -- --testkonto
## Vor dem Klinikum: Beamte, die 30 m entfernt aussteigen, müssen die Figur auch erreichen.
## Aus acht Richtungen läuft je ein Beamter los und muss in 20 s zugreifen können.

func _initialize() -> void:
	_los.call_deferred()


func _los() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec() + 70000
	while not (welt.drehbuch.bereit and welt.spieler.is_on_floor()) and Time.get_ticks_msec() < frist:
		await process_frame
	var pol: Node = welt.polizei
	var klinik := Vector3(-1672.1, 0, 145.3)
	welt.versetze_spieler(_boden(klinik))
	for i in 240:
		await physics_frame
	pol.einsatz_min_m = 5000.0
	pol.einsatz_max_m = 5001.0
	pol.setze_sterne(1)
	var beamte := []
	var klasse: GDScript = load("res://scripts/polizist.gd")
	var mitte: Vector3 = welt.spieler.global_position
	var orte := [Vector3(-1692.6, 0, 129.1), Vector3(-1693.6, 0, 124.4)]
	for i in 24:
		var o := mitte + Vector3(28, 0, 0).rotated(Vector3.UP, i * TAU / 24.0)
		if absf(_boden(o).y - mitte.y) < 1.2 and orte.size() < 10:   # keine Dächer
			orte.append(o)
	for o: Vector3 in orte:
		var p: Node3D = klasse.new()
		p.polizei = pol
		p.zugriff = true
		szene.add_child(p)
		p.global_position = _boden(o) + Vector3.UP * 0.3
		beamte.append(p)
	var nah := []
	nah.resize(beamte.size())
	nah.fill(INF)
	var start := Time.get_ticks_msec()
	var takt := 0
	while Time.get_ticks_msec() - start < 20000:
		pol.setze_sterne(1)
		for i in beamte.size():
			var p = beamte[i]
			if p != null and is_instance_valid(p):
				nah[i] = minf(nah[i], Vector2(p.global_position.x - mitte.x, p.global_position.z - mitte.z).length())
				if nah[i] < 2.2:
					p.queue_free()   # angekommen; ohne Zugriff, die übrigen laufen weiter
					beamte[i] = null
					continue
				if takt % 180 == 0:
					var an := ""
					for n in p.get_slide_collision_count():
						var k = p.get_slide_collision(n)
						if k.get_normal().y < 0.6:
							an += " %s@%s" % [k.get_collider().name if k.get_collider() else "?", k.get_position()]
					print("KLINIK %d %s leben=%d v=%s boden=%s seite=%s griff=%.2f%s" % [i, p.global_position, p.leben, p.velocity, p.is_on_floor(), p._umgehung._seite, p._griff, an])
		takt += 1
		await physics_frame
	var da := nah.filter(func(d): return d < 2.2).size()
	print("KLINIK ok=%s erreicht=%d/%d spieler=%s nah=%s" % [da == nah.size(), da, nah.size(), welt.spieler.global_position, nah])
	for p in beamte:
		if p != null and is_instance_valid(p):
			p.queue_free()
	# Echte Einsätze mit zwei Sternen: Wer stehen bleibt, wird jedes Mal festgenommen.
	pol.einsatz_min_m = 30.0
	pol.einsatz_max_m = 60.0
	var laeufe := 0
	var gefasst := 0
	while Time.get_ticks_msec() < 60000:
		welt.versetze_spieler(mitte)
		pol.setze_sterne(0)
		await create_timer(1.0).timeout
		var vorher: int = pol.festnahmen
		pol.setze_sterne(2)
		start = Time.get_ticks_msec()
		takt = 0
		while pol.festnahmen == vorher and Time.get_ticks_msec() - start < 30000:
			if takt % 240 == 0:
				var b := ""
				for p in get_nodes_in_group("fusspolizei"):
					b += " <%s zugriff=%s an=%s v=%s>" % [p.global_position, p.zugriff, p.get_slide_collision(p.get_slide_collision_count()-1).get_collider() if p.get_slide_collision_count() > 1 else "-", p.velocity.length()]
				print("KLINIK lauf %d %s%s" % [laeufe, pol.debug_streifen(), b])
				for w in pol._streifen:
					if is_instance_valid(w["auto"]) and w["im_einsatz"]:
						print("KLINIK   wagen %s blick=%s bremse=%.2f hindernis=%s" % [w["auto"].position_jetzt(), w["auto"].vorwaerts(), w["auto"]._bremse, load("res://scripts/verkehrsbremse.gd").hindernis_voraus(w["auto"])])
			takt += 1
			await physics_frame
		laeufe += 1
		if pol.festnahmen > vorher:
			gefasst += 1
		print("KLINIK lauf fertig gefasst=%s nach %.1f s" % [pol.festnahmen > vorher, (Time.get_ticks_msec() - start) / 1000.0])
	print("KLINIK einsaetze ok=%s %d/%d" % [gefasst == laeufe, gefasst, laeufe])
	quit(0 if da == nah.size() and gefasst == laeufe else 1)


func _boden(o: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(o.x, 40, o.z), Vector3(o.x, 0, o.z), 1)
	var t := root.get_world_3d().direct_space_state.intersect_ray(q)
	return t.position if not t.is_empty() else o
