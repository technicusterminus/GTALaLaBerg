extends "res://pruefung/alltagstest.gd"
## Ein Schuss in der Altstadt: Passanten fliehen um die nächste Ecke statt auf ihrer Route, laufen durch keine
## Wand, versinken nicht im Boden und gehen danach zurück auf ihre Route. --alt prüft dasselbe ohne Wegenetz.


func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	var polizei = welt.polizei
	polizei.set_physics_process(false)
	var s = welt.spieler
	s.setze_auf_boden(Vector3(12,20,-16))
	var frist := Time.get_ticks_msec()+40000
	while Time.get_ticks_msec() < frist:
		var da := true
		for e in [Vector3.ZERO,Vector3(70,0,70),Vector3(-70,0,70),Vector3(70,0,-70),Vector3(-70,0,-70)]:
			var id: String = welt.stadt._eintraege.get(welt.stadt.sektor_an(Vector3(12,0,-16)+e),{}).get("id","")
			da = da and (id == "" or welt.stadt.ist_geladen(id))
		if da: break
		await physics_frame
	s.setze_auf_boden(Vector3(12,20,-16))
	await _warte(200)
	s.set_physics_process(false)
	var f = polizei.fusswege
	f.fokus = s
	var beginn := Time.get_ticks_msec()
	while (f.polygone < 200 or not f.deckt(s.global_position)) and Time.get_ticks_msec()-beginn < 20000:
		f.bestelle()
		await process_frame
	await _warte(30)
	var knall: Vector3 = s.global_position
	var raum: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	var alt := "--alt" in OS.get_cmdline_user_args()
	# Zwölf Leute im Kreis, jeder mit einer kurzen Route, die am Knall vorbeiführt.
	var leute := []
	for i in 12:
		var r := Vector3(8+i%3*6,0,0).rotated(Vector3.UP,i*TAU/12.0)
		var a: PackedVector3Array = f.weg(knall,knall+r)
		var b: PackedVector3Array = f.weg(knall,knall-r*0.8)
		if a.is_empty() or b.is_empty(): continue
		var p = load("res://scripts/passant.gd").new()
		p.farbe = i
		p.tempo_ms = 1.35
		p.weg.setze(f.weg(a[-1],b[-1]),false)
		p.weg.ort = a[-1]
		welt.add_child(p)
		p._setze_lage(a[-1])
		leute.append(p)
	await _warte(20)
	if alt: load("res://scripts/passant.gd").wegenetz = null
	for p in leute: p.hoere_schuss(knall)
	var wand := 0
	var boden := 0.0
	var schritt := 0.0
	var vorher := leute.map(func(p): return p.global_position)
	var anfang := leute.map(func(p): return p.global_position.distance_to(knall))
	# --bild=ANFANG legt drei Aufnahmen von schräg oben ab (nur mit Bildausgabe).
	if bild != "":
		var k := Camera3D.new()
		welt.add_child(k)
		k.look_at_from_position(knall+Vector3(-9,9,15),knall+Vector3(4,0,-7))
		k.fov = 70
		k.make_current()
	var bogen := leute.map(func(_p): return 0.0)
	for i in 60*6:
		await physics_frame
		if bild != "" and i in [20,110,230]:
			await _foto(str(i)+"_Flucht")
		for k in leute.size():
			var p = leute[k]
			var hier: Vector3 = p.global_position
			schritt = maxf(schritt,hier.distance_to(vorher[k]))
			bogen[k] += hier.distance_to(vorher[k])
			if i%6 == 0:
				var q := PhysicsRayQueryParameters3D.create(hier+Vector3.UP*1.2,hier+Vector3.DOWN*1.5,1,[p.get_rid()])
				var t := raum.intersect_ray(q)
				if not t.is_empty() and t.collider is StaticBody3D: boden = maxf(boden,absf(t.position.y-hier.y)) if i > 20 else boden
				var w := PhysicsRayQueryParameters3D.create(vorher[k]+Vector3.UP*0.9,hier+Vector3.UP*0.9,1,[p.get_rid()])
				var g := raum.intersect_ray(w) if vorher[k].distance_to(hier) > 0.02 else {}
				if not g.is_empty() and g.collider is StaticBody3D and not g.collider is AnimatableBody3D: wand += 1
			vorher[k] = hier
	var ende := leute.map(func(p): return snappedf(p.global_position.distance_to(knall),0.1))
	var gedeckt := 0
	for p in leute:
		var t := raum.intersect_ray(PhysicsRayQueryParameters3D.create(knall+Vector3.UP*1.5,p.global_position+Vector3.UP*1.2,1,[p.get_rid(),s.get_rid()]))
		if not t.is_empty(): gedeckt += 1
	var weiter := range(leute.size()).filter(func(k): return ende[k] > 22.0 or ende[k] > anfang[k]+10.0).size()
	_pruefe("Flucht",leute.size() >= 10 and weiter >= leute.size()-1,{"weit weg":weiter,"von":leute.size(),"Abstand":ende,"außer Sicht":gedeckt,"gelaufen":bogen.map(func(x): return roundi(x))})
	_pruefe("Boden",boden < 0.3 and wand == 0 and schritt < 0.35,["größte Abweichung",boden,"durch Wand",wand,"größter Schritt",schritt])
	# Danach zurück auf die Route.
	for i in 60*80:
		await physics_frame
		if leute.all(func(p): return p._fluchtweg == null and not p.in_panik()): break
	var zurueck := leute.filter(func(p): return p._fluchtweg == null and p.global_position.distance_to(p.weg.ort) < 1.0).size()
	for p in leute:
		if p._fluchtweg != null or p.global_position.distance_to(p.weg.ort) >= 1.0:
			print("PANIK fehlt ",p.farbe," bei ",p.global_position," Route ",p.weg.ort," Flucht ",p._fluchtweg != null," heim ",p._flucht_heim," Panik ",p.in_panik()," bedroht ",p.ist_bedroht()," liegt ",p._figur != null and p._figur.liegt()," Takt ",p._fern_takt," Gespräch ",p.im_gespraech()," Punkt ",p._fluchtweg.index if p._fluchtweg else -1,"/",p._fluchtweg.route.size() if p._fluchtweg else -1)
	_pruefe("Rückweg",zurueck == leute.size() and load("res://scripts/verkehrsbremse.gd").laeufer.is_empty(),[zurueck,leute.size()])
	print("PANIK Ende Fehler=",fehler)
	quit(mini(fehler,1))
