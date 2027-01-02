extends "res://pruefung/alltagstest.gd"
## Geräusche: Alles, was Skripte abspielen, ist da. Fassungen wechseln, der Untergrund stimmt, ferne Explosionen
## kommen verzögert, ein Unfall kracht, und nach dem Ausklingen bleibt kein Abspieler liegen. Stumm, ohne Bild.
var klaenge


func _laeuft(art: String) -> Array:
	var liste := []
	var spuren := range(klaenge.anzahl(art)).map(func(i): return klaenge._spuren["%s.%d" % [art,i]])
	for p in welt.find_children("*","AudioStreamPlayer3D",true,false):
		if p.stream in spuren: liste.append(p)
	return liste


func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	klaenge = load("res://scripts/klaenge.gd")
	welt.polizei.set_physics_process(false)
	# 1. Jeder im Quelltext genannte Klang ist vorhanden.
	var ton = load("res://scripts/ton.gd")
	var fehlt := []
	var zahl := 0
	var eigen := RegEx.create_from_string("(?:Klaenge|klaenge\\.gd\"\\))\\.(?:spiele|schleife)\\((?:[^\"\\n]*,)?\"([A-Z][A-Za-z_]+)\"")
	var alt := RegEx.create_from_string("\"(SFX_[A-Za-z_]+[a-z])\"")
	for datei in DirAccess.get_files_at("res://scripts"):
		if not datei.ends_with(".gd") or datei in ["welt_rauchtest.gd","radio.gd"]: continue
		var text := FileAccess.get_file_as_string("res://scripts/"+datei)
		for t in alt.search_all(text):
			zahl += 1
			if ton.strom(t.get_string(1)) == null and ton.strom(t.get_string(1),true) == null: fehlt.append(datei+" "+t.get_string(1))
		if text.contains("klaenge.gd"):
			for t in eigen.search_all(text):
				zahl += 1
				if klaenge.anzahl(t.get_string(1)) == 0: fehlt.append(datei+" "+t.get_string(1))
	for art in ["Gras","Kies","Asphalt"]:
		if klaenge.anzahl("Schritt_"+art) < 4: fehlt.append("Schritt_"+art)
	_pruefe("Alle_da",fehlt.is_empty() and zahl > 25,[zahl,fehlt])
	# 2. Kein Klang zweimal hintereinander.
	var doppelt := 0
	var davor = null
	for i in 60:
		var s = klaenge.hole("Schritt_Asphalt")
		if s == davor: doppelt += 1
		davor = s
	_pruefe("Abwechslung",doppelt == 0,doppelt)
	# 3. Untergrund: Wiese in den Feldern, Fahrbahn am Start.
	var kamera := Camera3D.new()
	welt.add_child(kamera)
	kamera.make_current()
	var straße: Vector3 = welt.auto.global_position
	var unten: String = load("res://scripts/untergrund.gd").an(self,straße-Vector3.UP*0.2)
	# Stichprobe am Start: Fahrspuren und Gehwege klingen hart, Grashalme stehen auf weichem Boden.
	var boden = load("res://scripts/untergrund.gd")
	kamera.global_position = welt.spieler.global_position+Vector3(0,3,0)
	await _warte(240)
	var proben := {"Fahrbahn":[],"Gehweg":[]}
	for w in welt.verkehr.autos:
		for p: Vector3 in w.weg.route: proben.Fahrbahn.append(p)
	for w in welt.verkehr.passanten:
		for p: Vector3 in w.weg.route if "weg" in w and w.weg != null and "route" in w.weg else []: proben.Gehweg.append(p)
	var ergebnis := {}
	for art: String in proben:
		var gefunden := {}
		for p: Vector3 in proben[art]:
			if Vector2(p.x-welt.spieler.global_position.x,p.z-welt.spieler.global_position.z).length() > 260.0: continue
			var q := PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.0,p+Vector3.DOWN*3.0,1)
			var t: Dictionary = welt.get_world_3d().direct_space_state.intersect_ray(q)
			if t.is_empty() or not t.collider is StaticBody3D or t.collider is AnimatableBody3D: continue
			var g: String = boden.art(welt,t.position,t.collider)
			if g == "Gras":
				# Nur was der Bewuchs selbst als Wiese führt, ist auch im Bild grün.
				var e = t.collider.get_parent()
				var f := Vector2(t.position.x,t.position.z)
				if welt.gras._wiese.has(e) and welt.gras._hoehe(welt.gras._wiese[e].get(Vector2i((f/12.0).floor()),[]),f) == null: g = "Gelaende"
			gefunden[g] = int(gefunden.get(g,0))+1
		ergebnis[art] = gefunden
	var fahr: Dictionary = ergebnis.Fahrbahn
	_pruefe("Stichprobe",fahr.get("Asphalt",0) > 300 and fahr.get("Asphalt",0) > 50*(fahr.get("Gras",0)+fahr.get("Gelaende",0)) and ergebnis.Gehweg.get("Gelaende",0) < 0.05*ergebnis.Gehweg.get("Asphalt",0),ergebnis)
	var feld := Vector3(-2140,28.06,200)
	kamera.global_position = feld+Vector3(0,2,6)
	welt.stadt.fokus = kamera
	var frist := Time.get_ticks_msec()+50000
	while not welt.stadt.ist_geladen("S_N5_P0") and Time.get_ticks_msec() < frist: await process_frame
	welt.spieler.setze_auf_boden(feld+Vector3(0,0,5))
	await _warte(30)
	_pruefe("Untergrund",unten == "Asphalt" and load("res://scripts/untergrund.gd").an(self,welt.spieler.global_position) == "Gras",[unten,load("res://scripts/untergrund.gd").an(self,welt.spieler.global_position)])
	# 4. Schritte des Spielers.
	Input.action_press("vorwaerts")
	var gesehen := {}
	for i in 150:
		await physics_frame
		for p in _laeuft("Schritt_Gras"): gesehen[p.get_instance_id()] = true
	Input.action_release("vorwaerts")
	_pruefe("Schritte",gesehen.size() >= 3,gesehen.size())
	# 5. Explosion in 170 m: erst das Bild, nach rund einer halben Sekunde der Knall, fern dumpfer.
	await _warte(60)
	var t0 := Time.get_ticks_msec()
	klaenge.explosion(self,kamera.global_position+Vector3(170,0,0),1.0)
	var beide: Array = _laeuft("Explosion")+_laeuft("Explosion_Fern")
	var frueh := beide.any(func(p): return p.playing)
	while not beide.any(func(p): return p.playing) and Time.get_ticks_msec()-t0 < 3000: await process_frame
	var verzug := (Time.get_ticks_msec()-t0)*0.001
	_pruefe("Schallweg",beide.size() == 2 and not frueh and verzug > 0.4 and verzug < 0.75,[beide.size(),frueh,verzug])
	# 6. Gegen eine Mauer fahren: schwerer Anprall, einmal.
	var a = welt.auto
	a.global_position = welt.spieler.global_position+Vector3(-12,0.9,0)
	a.global_basis = Basis.IDENTITY
	a.linear_velocity = Vector3.ZERO
	await _warte(60)
	var mauer := StaticBody3D.new()
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	form.shape.size = Vector3(12,6,1)
	mauer.add_child(form)
	welt.add_child(mauer)
	var vorn: Vector3 = -a.global_basis.z
	mauer.look_at_from_position(a.global_position+vorn*9.0,a.global_position)
	a.linear_velocity = vorn*15.0
	var krach := 0
	for i in 90:
		await physics_frame
		krach = maxi(krach,_laeuft("Aufprall_Schwer").size())
	_pruefe("Unfall",krach >= 1 and krach <= 2 and a.leben < 100.0,[krach,a.leben])
	# 7. Viele gleichzeitig: gedeckelt. Danach ist alles wieder frei.
	for i in 40: klaenge.spiele(self,"Treffer_Blech",kamera.global_position+Vector3(0,0,-3),0.0,7.0,110.0,0.09,5)
	var viele := _laeuft("Treffer_Blech").size()
	await _warte(420)
	var rest := 0
	for art in ["Explosion","Explosion_Fern","Aufprall_Schwer","Aufprall","Treffer_Blech"]: rest += _laeuft(art).size()
	_pruefe("Aufgeraeumt",viele == 5 and rest == 0 and int(klaenge._gleichzeitig.get("Treffer_Blech",0)) == 0,[viele,rest])
	print("KLANG Ende Fehler=",fehler)
	quit(mini(fehler,1))
