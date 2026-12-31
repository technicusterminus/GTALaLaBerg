extends SceneTree
## Godot --path Godot -s res://pruefung/belebung.gd -- --testkonto [--ohne]
## Zählt an festen Straßen in vielen Vierteln Gehende und fahrende Wagen im Umkreis von 100 m.
## --ohne schaltet die Belebung ab (Vergleich). Niemand darf im Blick auftauchen, in der Luft
## gehen oder in Mauern stecken.
const ORTE := [[-213,378],[-207,-739],[-1259,-312],[-191,760],[-694,194],[-723,741],[-1295,285],[-807,-357],
	[-1400,700],[-1300,1200],[-700,1250],[-450,-1200]]


func _initialize() -> void:
	_los.call_deferred()


func _los() -> void:
	var ohne := "--ohne" in OS.get_cmdline_user_args()
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	welt.belebung.aktiv = not ohne
	var frist := Time.get_ticks_msec() + 150000
	while not welt.drehbuch.bereit and Time.get_ticks_msec() < frist:
		await process_frame
	print("STADT_BEREIT %s nach %.0f s" % [welt.drehbuch.bereit, Time.get_ticks_msec() / 1000.0])
	if not welt.drehbuch.bereit:   # langsamer Rechner: lieber abbrechen als eine leere Stadt messen
		quit(2)
		return
	var leute := []
	var wagen := []
	var schlecht := 0
	for o: Array in ORTE:
		var s: Node3D = welt.spieler
		welt.versetze_spieler(Vector3(o[0], 40, o[1])) if welt.has_method("versetze_spieler") else s.set_global_position(Vector3(o[0], 40, o[1]))
		s.velocity = Vector3.ZERO
		s.set_physics_process(false)
		await create_timer(4.0).timeout
		var raum := s.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(Vector3(o[0], 90, o[1]), Vector3(o[0], -40, o[1]), 1)
		var boden := raum.intersect_ray(q)
		if not boden.is_empty(): s.global_position = boden.position + Vector3.UP * 0.1
		await create_timer(1.5).timeout
		var hier := s.global_position
		var n := 0
		for p in welt.verkehr.passanten:
			if is_instance_valid(p) and p.global_position.distance_to(hier) < 100.0:
				n += 1
				var strahl := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 1.0, p.global_position - Vector3.UP * 0.6, 1, [p.get_rid()])
				if raum.intersect_ray(strahl).is_empty() and welt.belebung._belegt.has(p):
					schlecht += 1
					print("BELEBUNG ohne Boden ", p.global_position)
		var a := 0
		for w in welt.verkehr.autos:
			if is_instance_valid(w) and not w.ist_geparkt() and w.position_jetzt().distance_to(hier) < 100.0: a += 1
		leute.append(n)
		wagen.append(a)
	print("BELEBUNG Gehende je Ort ", leute, " fahrende Wagen ", wagen, " Pool ", welt.belebung._pool.size(), " umgezogen ", welt.belebung.umgezogen, " unbrauchbare Routen ", welt.belebung._hoehen.values().filter(func(r: PackedVector3Array) -> bool: return r.is_empty()).size(), " von ", welt.belebung._hoehen.size())
	var voll := leute.filter(func(z: int) -> bool: return z >= 5).size()
	var ok: bool = ohne or (schlecht == 0 and voll >= ORTE.size() - 2)
	print("BELEBUNG_TEST ok=%s belebt=%d/%d schlecht=%d" % [ok, voll, ORTE.size(), schlecht])
	quit(0 if ok else 1)
