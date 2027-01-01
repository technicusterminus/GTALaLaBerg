extends "res://pruefung/b17.gd"
## Durchgangsverkehr Autobahnkreisel – Unterführung – Unterdießen. Teile lassen sich nebeneinander starten.
##   --headless -s res://pruefung/nordverkehr.gd -- --testkonto --kein-mausfang --spielbeginn=frei
##   --teil=linie [--von=0.0 --bis=1.0]   Fahrlinie liegt auf Asphalt und ist frei
##   --teil=begegnung --ort=x,z           beide Kurse halten an einer Stelle Abstand
##   --teil=ring                          Vorfahrt im Kreisel


func _wert(name_: String, sonst: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"+name_+"="):
			return arg.get_slice("=",1)
	return sonst


func _statik() -> void:
	while s._nordregelung==null:
		await physics_frame
	match _wert("teil","linie"):
		"linie":
			await _linie()
		"begegnung":
			await _begegnung()
		"ring":
			await _ring()


func _verkehr() -> void:
	pass


func _fahrt() -> void:
	pass


func _spurpunkt(r: RefCounted, i: int) -> Array:
	var n: int = r.route.size()
	var p: Vector3 = r.route[i%n]
	var vor: Vector3 = (r.route[(i+1)%n]-r.route[(i-1+n)%n]).slide(Vector3.UP).normalized()
	return [p+Vector3(-vor.z,0,vor.x)*s.B17.nordkurs().sp[i%n],vor]


## Größter Sprung zwischen zwei Tastpunkten auf den nächsten drei Stücken.
func _stufe(r: RefCounted, i: int, seite: float) -> Array:
	var groesste := [0.0]
	var vorher := NAN
	for k in 3:
		var a := _spurpunkt(r,i+k)
		var b := _spurpunkt(r,i+k+1)
		var von: Vector3 = a[0]+Vector3(-a[1].z,0,a[1].x)*seite
		var bis: Vector3 = b[0]+Vector3(-b[1].z,0,b[1].x)*seite
		var n := maxi(ceili(von.distance_to(bis)/0.25),1)
		for m in n:
			var p := von.lerp(bis,float(m)/n)
			var t := strahl(p,1.5)
			if t.is_empty():
				t = strahl(p+Vector3(0.03,0,0.02),1.5)
			if t.is_empty():
				return [99.0,p.round(),"kein Boden"]
			if is_finite(vorher) and absf(t.position.y-vorher)>groesste[0]:
				groesste = [absf(t.position.y-vorher),p,str(t.collider.get_path()).right(50)]
			vorher = t.position.y
	return groesste


func _linie() -> void:
	var r: RefCounted = s._nordregelung
	var n: int = r.route.size()
	var neben := []
	var hoehe := [0.0,Vector3.ZERO]
	var steht := {}
	var zahl := 0
	for i in range(int(n*float(_wert("von","0.0"))),int(n*float(_wert("bis","1.0"))),3):
		var hier := _spurpunkt(r,i)
		var p: Vector3 = hier[0]
		var vor: Vector3 = hier[1]
		if zahl%10==0:
			hin(p+Vector3(-vor.z,0,vor.x)*9.0+Vector3.UP*4.0,p+vor*40.0)
			await warte(30)
		zahl += 1
		var t := strahl(p,1.5)
		# Kacheln und Sektoren laden im Hintergrund: erst nach vergeblichem Warten gilt es als Fehler.
		if t.is_empty() or absf(t.position.y-p.y)>=0.2:
			var frist := Time.get_ticks_msec()+6000
			while Time.get_ticks_msec()<frist and (t.is_empty() or absf(t.position.y-p.y)>=0.2):
				await warte(20)
				t = strahl(p,1.5)
		# Alle Räder müssen auf Fahrbahn stehen: Straßennetz der Stadt oder die Streifen der Bundesstraße.
		if t.is_empty():
			neben.append([i,p.round(),"kein Boden"])
			continue
		var ab := absf(t.position.y-p.y)
		if ab>hoehe[0]:
			hoehe = [ab,p.round(),str(t.collider.get_path()).right(60)]
		# Beide Radspuren alle 25 cm abtasten: Bordsteine quer zur Fahrt sind nur 14 cm breit.
		for seite: float in [-0.9,0.9]:
			var stufe := [0.0]
			for versuch in 15:
				stufe = _stufe(r,i,seite)
				if stufe[0]<=0.06:
					break
				await warte(40)
			if stufe[0]>0.06:
				neben.append([i,seite]+stufe)
		var q := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.75,p+vor*12.5+Vector3.UP*(0.75+r.route[(i+3)%n].y-r.route[i%n].y),0xffffffff)
		var h := raum.intersect_ray(q)
		if not h.is_empty() and not h.collider is AnimatableBody3D and not h.collider is CharacterBody3D:
			steht[str(h.collider.get_path()).right(70)] = h.position.round()
	pruefe("Spur eben auf der Fahrbahn",neben.is_empty(),[zahl,neben.size(),neben.slice(0,5)])
	# Der Kurs kennt nur die Höhe der Achse. Die Querneigung gleichen die Wagen selbst am Boden aus.
	pruefe("Kurs auf Höhe der Fahrbahn",hoehe[0]<0.2,hoehe)
	pruefe("Spur frei von Hindernissen",steht.is_empty(),steht)


## 40 Sekunden an einer Stelle: kleinster Abstand zwischen Wagen verschiedener Kurse in gleicher Richtung.
func _begegnung() -> void:
	var o := _wert("ort","-1111,3052").split_floats(",")
	var ort := strahl(Vector3(o[0],60,o[1]),40.0)
	hin(Vector3(o[0]+12.0,ort.get("position",Vector3(0,40,0)).y+5.0,o[1]),Vector3(o[0],40,o[1]))
	await warte(60*4)
	var nah := [INF]
	var gesehen := {}
	for t in 40*6:
		await warte(10)
		for e: Array in s._regelung._reihe:
			for g: Array in s._nordregelung._reihe:
				var a = e[1]
				var b = g[1]
				if not is_instance_valid(a) or not is_instance_valid(b):
					continue
				var d: Vector3 = a.position_jetzt()-b.position_jetzt()
				if d.length()>200.0 or absf(d.y)>3.0:
					continue
				gesehen[a] = true
				gesehen[b] = true
				# Gegenverkehr darf nah vorbei, gleiche Spur nicht.
				if a.vorwaerts().dot(b.vorwaerts())>0.2 and d.length()<nah[0]:
					nah = [d.length(),a.position_jetzt().round(),a.modell,b.modell]
	pruefe("Kurse halten Abstand",nah[0]>7.5,nah)
	pruefe("Begegnungen gesehen",gesehen.size()>=2,gesehen.size())


func _ring() -> void:
	var r: RefCounted = s._nordregelung
	var mitte := Vector2(r._ring[0],r._ring[1])
	var ein := Vector2(r.route[r._einfahrt].x,r.route[r._einfahrt].z)-mitte
	var wo := func(vorher: float) -> Vector3:
		var w_ := mitte+ein.rotated(vorher/float(r._ring[2]))
		return Vector3(w_.x,r.route[r._einfahrt].y,w_.y)
	# 30 m vor der Einfahrt im Ring, mit 12 m/s: Einfahrende warten. Dahinter oder in der Ferne nicht.
	var tempo := Vector3(12,0,0)
	pruefe("Wagen kommt im Ring",r._kommt_im_ring(wo.call(30.0),tempo))
	pruefe("Wagen ist vorbei",not r._kommt_im_ring(wo.call(-20.0),tempo))
	pruefe("Wagen ist noch weit",not r._kommt_im_ring(wo.call(160.0),tempo))
	pruefe("Wagen unter der Brücke zählt nicht",not r._kommt_im_ring(wo.call(30.0)+Vector3.DOWN*7.0,tempo))
	# Die Figur steht 12 m vor der Einfahrt im Ring: Ein Wagen des Kurses muss vor der Linie halten.
	var a = r._reihe[0][1]
	var start: int = r._einfahrt-40
	var p: Vector3 = r.route[start]
	hin(wo.call(12.0),p)
	await warte(30)
	var vor: Vector3 = (r.route[start+1]-p).slide(Vector3.UP).normalized()
	a.setze_lage(p+Vector3(-vor.z,0,vor.x)*a.spurversatz[start+1],vor)
	a.weg.ort = p
	a.weg.index = start+1
	a.weg.richtung = 1
	a.weg.blick = vor
	a._seitversatz = a.spurversatz[start+1]
	for t in 20:
		await warte(60)
		w.spieler.global_position = wo.call(12.0)
	var bis: float = r._voraus(r.ort(a),r.meter[r._einfahrt])
	pruefe("Wagen wartet vor dem Ring",a.geschwindigkeit_ms().length()<0.5 and bis>12.0 and bis<30.0,[bis,a.geschwindigkeit_ms().length(),a.position_jetzt().round()])
	hin(wo.call(200.0)+Vector3.UP*2.0,p)
	await warte(60*10)
	bis = r._voraus(r.ort(a),r.meter[r._einfahrt])
	pruefe("Danach fährt er weiter",bis>r.lang*0.5,[bis,a.geschwindigkeit_ms().length()])
