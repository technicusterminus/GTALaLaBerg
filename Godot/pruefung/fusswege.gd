extends "res://pruefung/alltagstest.gd"
## Wege der Streife zu Fuß: Das Netz entsteht im Nebenfaden, führt um Häuserblöcke herum und nicht hindurch.
## Dieselben Strecken laufen Beamte einmal mit Netz und einmal wie früher nur tastend (--nur=netz lässt das weg).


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
	var f = polizei.fusswege
	var s = welt.spieler
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--ort="): continue
		var z := arg.trim_prefix("--ort=").split_floats(",")
		var ziel := Vector3(z[0],20.0,z[1])
		s.setze_auf_boden(ziel)
		var frist := Time.get_ticks_msec()+40000
		while Time.get_ticks_msec() < frist:
			var da := true
			for e in [Vector3.ZERO,Vector3(70,0,70),Vector3(-70,0,70),Vector3(70,0,-70),Vector3(-70,0,-70)]:
				var id: String = welt.stadt._eintraege.get(welt.stadt.sektor_an(ziel+e),{}).get("id","")
				da = da and (id == "" or welt.stadt.ist_geladen(id))
			if da: break
			await physics_frame
		s.setze_auf_boden(ziel)
	await _warte(200)
	print("FUSSWEGE Ort ",s.global_position)
	f.fokus = s
	polizei.fokus = s
	# 1. Backen, ohne dass ein Bild hängt.
	var laengstes := 0.0
	var beginn := Time.get_ticks_msec()
	var vorher := Time.get_ticks_usec()
	while f.gebacken == 0 and Time.get_ticks_msec()-beginn < 20000:
		f.bestelle()
		await process_frame
		laengstes = maxf(laengstes,(Time.get_ticks_usec()-vorher)*0.001)
		vorher = Time.get_ticks_usec()
	_pruefe("Gebacken",f.gebacken == 1 and f.polygone > 200,[f.polygone,"Nebenfaden ms",f.dauer_ms,"laengstes Bild ms",laengstes])
	# 2. Strecken suchen, deren Weg deutlich länger ist als die Luftlinie.
	var raum: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var strecken := []
	var wand := 0
	var wege := 0
	var ohne := {"boden":0,"weite":0,"weg":0}
	# Nur Punkte, die vom Spieler aus zu Fuß erreichbar sind: keine Dächer, keine Höfe ohne Zugang.
	var orte := []
	var suche := Time.get_ticks_usec()
	for i in 1200:
		var o := NavigationServer3D.map_get_random_point(f._karte,1,true)
		var hin: PackedVector3Array = f.weg(s.global_position,o)
		if not hin.is_empty() and hin[-1].distance_to(o) < 0.5: orte.append(o)
	var je_suche := (Time.get_ticks_usec()-suche)/1200000.0
	ohne.boden = 1200-orte.size()
	for i in 1500:
		if orte.size() < 2: break
		var a: Vector3 = orte[rng.randi() % orte.size()]
		var b: Vector3 = orte[rng.randi() % orte.size()]
		var luft := a.distance_to(b)
		if luft < 14.0 or luft > 60.0:
			ohne.weite += 1
			continue
		var p: PackedVector3Array = f.weg(a,b)
		if p.is_empty() or p[-1].distance_to(b) > 1.0:
			ohne.weg += 1
			continue
		wege += 1
		var lang := 0.0
		for k in range(1,p.size()):
			lang += p[k-1].distance_to(p[k])
			var q := PhysicsRayQueryParameters3D.create(p[k-1]+Vector3.UP*0.9,p[k]+Vector3.UP*0.9,1)
			var t := raum.intersect_ray(q)
			if not t.is_empty() and t.collider is StaticBody3D and not t.collider is AnimatableBody3D: wand += 1
		if lang < 120.0: strecken.append([a,b,lang,luft])
	# Die sechs Strecken mit dem größten Umweg, keine zwei mit demselben Ziel.
	strecken.sort_custom(func(x,y): return x[2]/x[3] > y[2]/y[3])
	var gewaehlt := []
	for e in strecken:
		if gewaehlt.size() < 6 and gewaehlt.all(func(g): return g[1].distance_to(e[1]) > 5.0): gewaehlt.append(e)
	strecken = gewaehlt
	_pruefe("Wege",wege > 20 and wand == 0 and strecken.size() == 6,["Wege",wege,"durch Wand",wand,"Umwege",strecken.size(),"ohne",ohne,"Hauptfaden ms",f.haupt_ms,"je Suche ms",je_suche])
	# 3. Dieselben Strecken laufen lassen.
	s.set_physics_process(false)
	var arten := ["netz"] if "--nur=netz" in OS.get_cmdline_user_args() else ["netz","tasten"]
	var da := {}
	for art: String in arten:
		f.aus = art == "tasten"
		var leute := []
		for e: Array in strecken:
			var p = load("res://scripts/polizist.gd").new()
			p.polizei = polizei
			p.zugriff = true
			welt.add_child(p)
			p.global_position = e[0]+Vector3.UP*0.1
			p.set_physics_process(false)
			leute.append([p,e,-1.0])
		await _warte(3)
		# Ohne Spielerbezug steuern: nur der Lauf zählt, nicht der Zugriff.
		for i in 60*26:
			await physics_frame
			for l: Array in leute:
				if l[2] >= 0.0 or not is_instance_valid(l[0]): continue
				var p = l[0]
				var flach: Vector3 = (l[1][1]-p.global_position).slide(Vector3.UP)
				if flach.length() < 1.2:
					l[2] = i/60.0
					continue
				var r: Vector3 = p._folge_pfad(l[1][1],flach.normalized(),1.0/60.0)*p.TEMPO
				p.velocity = Vector3(r.x,0.0 if p.is_on_floor() else p.velocity.y-9.8/60.0,r.z)
				p._umgehung.steige(p,r/60.0)
				p.move_and_slide()
			if leute.all(func(l): return l[2] >= 0.0): break
		da[art] = leute.map(func(l): return snappedf(l[2],0.1))
		for l: Array in leute:
			if not is_instance_valid(l[0]): continue
			if l[2] < 0.0:
				var p = l[0]
				print("FUSSWEGE haengt ",art," bei ",p.global_position," Ziel ",l[1][1]," Punkt ",p._punkt,"/",p._pfad.size())
			l[0].queue_free()
		await _warte(3)
	f.aus = false
	var soll := strecken.map(func(e): return snappedf(e[2]/5.5,0.1))
	_pruefe("Angekommen",da.netz.all(func(z): return z >= 0.0) and range(strecken.size()).all(func(i): return da.netz[i] < soll[i]*1.5+1.5),{"Soll_s":soll,"mit Netz":da.netz,"nur tastend":da.get("tasten",[])})
	# 4. Ohne Bestellung ruht das Netz, mit Bestellung wandert es mit.
	await _warte(60*6)
	var n: int = f.gebacken
	s.global_position += Vector3(40,0.5,0)
	await _warte(60*3)
	var ruhig: bool = f.gebacken == n
	beginn = Time.get_ticks_msec()
	while f.gebacken == n and Time.get_ticks_msec()-beginn < 15000:
		f.bestelle()
		await process_frame
	_pruefe("Bedarf",ruhig and f.gebacken == n+1 and f.mitte.distance_to(s.global_position) < 30.0,[n,f.gebacken])
	print("FUSSWEGE Ende Fehler=",fehler)
	quit(mini(fehler,1))
