extends "res://pruefung/b17.gd"
## Autobahnkreisel und Anschlüsse im Nordwesten: freie Fahrspuren, Brückenhöhen, Nähte zur Stadt und zum
## Fuchstal, Fahrten mit dem eigenen Wagen.
##   --headless -s res://pruefung/kreisel.gd -- --testkonto --kein-mausfang --spielbeginn=frei
##     --teil=netz [--zuege=von,bis] | naht | randfahrt | fahrt [--weg=0..6]
var B


func _initialize() -> void:
	nur = "dauer"
	super()


func _arg(name: String, vorgabe: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"+name+"="):
			return arg.trim_prefix("--"+name+"=")
	return vorgabe


func _dauer() -> void:
	B = load("res://scripts/b17.gd")
	for a in w.verkehr.autos:
		if is_instance_valid(a):
			a.set_physics_process(false)
			a.setze_lage(Vector3(-900,-300,3000+randf()*900),Vector3.FORWARD)
	match _arg("teil","netz"):
		"netz":
			await _netz()
			await _stoesse()
		"randfahrt":
			await _randfahrt()
		"naht":
			await _naht()
		"fahrt":
			await _strecke(int(_arg("weg","0")))


func _unter(o: Vector3, hoch: float) -> Dictionary:
	var f := PhysicsRayQueryParameters3D.create(o+Vector3.UP*hoch,o+Vector3.DOWN*3.0,1)
	f.exclude = [w.spieler.get_rid()]
	return raum.intersect_ray(f)


func _netz() -> void:
	var zuege: Array = B.plan().zuege
	var t := _arg("zuege","0,99").split_floats(",")
	var licht := INF
	var woran := ""
	for nr in range(B.sued()+int(t[0]),mini(B.sued()+int(t[1])+1,zuege.size())):
		var z: Dictionary = zuege[nr]
		var l: PackedVector3Array = B.zuglinie(z.name)
		var falsch := []
		var proben := 0
		for i in range(1,l.size()-1,2):
			if i%40==1:
				hin(l[i]+Vector3.UP*2.0,l[mini(i+6,l.size()-1)]+Vector3.UP*2.0)
				await warte(25)
			var v := (l[i+1]-l[i-1]).slide(Vector3.UP).normalized()
			for q: float in [-0.9,-0.45,0.0,0.45,0.9]:
				var o: Vector3 = l[i]+Vector3(-v.z,0,v.x)*q*z.h[i]*0.01
				o.y = lerpf(z.y[i*2],z.y[i*2+1],q*0.5+0.5)*0.01
				proben += 1
				var d := _unter(o,1.6)
				if d.is_empty() or absf(d.position.y-o.y)>0.1:
					# Ein Strahl genau auf einer Dreieckskante geht hindurch, ein Rad nicht.
					d = _unter(o+Vector3(0.031,0,0.047),1.6)
				if d.is_empty() or absf(d.position.y-o.y)>0.1:
					falsch.append([i,q,"%.2f" % (d.position.y-o.y) if d else "leer",str(d.collider.name) if d else ""])
				var f := PhysicsRayQueryParameters3D.create(o+Vector3.UP*0.3,o+Vector3.UP*9.0,1)
				f.exclude = [w.spieler.get_rid()]
				d = raum.intersect_ray(f)
				if d and d.position.y-o.y<licht:
					licht = d.position.y-o.y
					woran = "%s %d %.2f %s" % [z.name,i,q,d.collider.name]
		pruefe("Fahrbahn frei: "+z.name,falsch.is_empty(),[proben,falsch.size(),falsch.slice(0,6)])
	pruefe("Lichte Höhe mindestens 4,4 m",licht>=4.4,[licht,woran])


## Der Stadtsektor lädt im Hintergrund. Vorher gibt es dort keinen Boden.
func _stadt_da(o: Vector3) -> void:
	for n in 120:
		await warte(20)
		if not raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(o.x,70,o.z),Vector3(o.x,0,o.z),1)).is_empty():
			break
	await warte(60)


## Wo zwei Züge zusammenlaufen, darf zwischen ihnen keine Lücke klaffen: alle 50 cm über jede Verbindung.
func _stoesse() -> void:
	var wege := [["Ausfahrt St 2054","St 2054",1.75],["Ausfahrt B 17","B 17 Süd",1.75],["!St 2054","Einfahrt St 2054",0.0],["!B 17 Süd","Einfahrt B 17",0.0]]
	for e: Array in wege:
		var zurueck: bool = e[0].begins_with("!")
		var a: PackedVector3Array = B.zuglinie(e[0].trim_prefix("!"),1.75 if zurueck else 0.0,zurueck)
		var b: PackedVector3Array = B.zuglinie(e[1],e[2])
		var l := a.slice(-7)
		l.append_array(b.slice(0,7))
		hin(a[-1]+Vector3.UP*2.0,b[3]+Vector3.UP*2.0)
		await warte(90)
		var tief := 0.0
		var wo := ""
		for i in range(1,l.size()):
			var v := (l[i]-l[i-1]).slide(Vector3.UP).normalized()
			for n in 10:
				var o := l[i-1].lerp(l[i],n*0.1)
				for q: float in [-0.85,0.0,0.85]:
					var r := o+Vector3(-v.z,0,v.x)*q
					var d := _unter(r+Vector3(0.013,0,0.017),1.5)
					var ab: float = absf(d.position.y-o.y) if d else 9.0
					if ab>tief:
						tief = ab
						wo = "%d.%d quer %.2f %s" % [i,n,q,r.snapped(Vector3.ONE*0.1)]
		pruefe("Übergang ohne Lücke: "+e[0]+" / "+e[1],tief<0.12,[tief,wo])


func _naht() -> void:
	# Rad für Rad über die Kanten: Stadtrand an St 2054 und B 17, Flurkante bei Z 1780.
	var wege := [["St 2054",Vector3(-2190,0,0),Vector3(-2140,0,0)],["B 17 Süd",Vector3(-2190,0,0),Vector3(-2140,0,0)]]
	for e: Array in wege:
		var l: PackedVector3Array = B.zuglinie(e[0])
		var letzt := l[-1]
		var v := (l[-1]-l[-3]).slide(Vector3.UP).normalized()
		hin(letzt+Vector3.UP*2.0,letzt+v*20.0)
		await _stadt_da(letzt+v*18.0)
		var stufe := 0.0
		var wo := ""
		for q: float in [-2.4,-1.2,0.0,1.2,2.4]:
			var alt := NAN
			for n in range(-60,61):
				var o := letzt+v*n*0.25+Vector3(-v.z,0,v.x)*q
				var d := _unter(o,2.5)
				var y: float = d.position.y if d else -99.0
				if is_finite(alt) and absf(y-alt)>stufe:
					stufe = absf(y-alt)
					wo = "%.1f quer %.1f" % [n*0.25,q]
				alt = y
		pruefe("Naht ohne Stufe: "+e[0],stufe<0.08,[stufe,wo])
	# Gelände an der Stadtkante und an der Flurkante: kein Loch, keine Klippe.
	for kante: Array in [["Stadtkante",Vector2(-2165,-200),Vector2(-2165,1770),Vector2(1,0)],["Flurkante",Vector2(-3340,1780),Vector2(-2180,1780),Vector2(0,1)]]:
		var hoch := 0.0
		var wo := Vector2.ZERO
		var loch := []
		var lang: float = kante[1].distance_to(kante[2])
		for n in int(lang/3.0):
			var p: Vector2 = kante[1].lerp(kante[2],n*3.0/lang)
			if n%60==0:
				hin(Vector3(p.x,48,p.y),Vector3(p.x+kante[3].x*20,45,p.y+kante[3].y*20))
				await warte(40)
				await _stadt_da(Vector3(p.x+kante[3].x*25,0,p.y+kante[3].y*25))
			var h := []
			for s_: float in [-0.6,0.6]:
				var o: Vector2 = p+kante[3]*s_
				var d := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(o.x,60,o.y),Vector3(o.x,5,o.y),1))
				if d.is_empty():
					loch.append(o)
				else:
					h.append(d.position.y)
			if h.size()==2 and absf(h[0]-h[1])>hoch:
				hoch = absf(h[0]-h[1])
				wo = p
		pruefe(kante[0]+" ohne Loch",loch.is_empty(),[loch.size(),loch.slice(0,4)])
		pruefe(kante[0]+" ohne Klippe",hoch<0.6,[hoch,wo])


## Abstand zum Fahrbahnrand eines Zuges, negativ auf der Fahrbahn.
func _neben(l: PackedVector3Array, h: Array, p: Vector3) -> float:
	var nah := 1e9
	var bei := 0
	for i in l.size():
		if absf(l[i].y-p.y)<3.0 and Vector2(l[i].x-p.x,l[i].z-p.z).length_squared()<nah:
			nah = Vector2(l[i].x-p.x,l[i].z-p.z).length_squared()
			bei = i
	if nah>900.0:
		return INF
	var d := INF
	for i: int in [bei-1,bei]:
		if i>=0 and i+1<l.size():
			var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x,p.z),Vector2(l[i].x,l[i].z),Vector2(l[i+1].x,l[i+1].z))
			d = minf(d,q.distance_to(Vector2(p.x,p.z)))
	return d-h[bei]*0.01


## Der Wagen der Randfahrt fährt über die St 2054 hinaus, einmal um den Ring und zurück in die Stadt.
func _randfahrt() -> void:
	var wagen = null
	for a in w.verkehr.autos:
		if is_instance_valid(a) and a.is_in_group("besorgungen") and str(a.station[0])=="West":
			wagen = a
	if wagen==null or wagen.draussen==0:
		pruefe("Randfahrt West ist da",false,wagen)
		return
	var r: PackedVector3Array = wagen.weg.route
	wagen.phase = wagen.Phase.RUNDE
	wagen.erste_tour = false
	wagen.am_strassenrand = false
	wagen._seitversatz = 0.0
	wagen.weg.index = wagen.draussen+1
	wagen.weg.ort = r[wagen.draussen]
	wagen.setze_lage(r[wagen.draussen],(r[wagen.draussen+1]-r[wagen.draussen]).normalized())
	wagen.set_physics_process(true)
	var belag := []
	for z: Dictionary in B.plan().zuege.slice(B.sued()):
		belag.append([B.zuglinie(z.name),z.h])
	var rand := -INF
	var wo := Vector3.ZERO
	var top := 0.0
	var steht := 0.0
	var quer := 0.0
	var wo_dreh := Vector3.ZERO
	var fertig := false
	var alt: Vector3 = wagen.vorwaerts()
	var dt := Engine.time_scale/Engine.physics_ticks_per_second
	var zeit := 0.0
	for bild_nr in roundi(260.0/dt):
		await physics_frame
		zeit += dt
		var p: Vector3 = wagen.position_jetzt()
		var vor: Vector3 = wagen.vorwaerts()
		w.spieler.global_position = p+Vector3(0,40,0)
		k.look_at_from_position(p-vor*14.0+Vector3.UP*6.0,p+Vector3.UP)
		var v: float = wagen.geschwindigkeit_ms().length()
		top = maxf(top,v)
		steht = steht+dt if v<0.5 else 0.0
		if bild_nr>30 and vor.angle_to(alt)/dt>quer:
			quer = vor.angle_to(alt)/dt
			wo_dreh = p
		alt = vor
		if p.x<-2170.0 and bild_nr%3==0:
			var ab := INF
			for z in belag:
				ab = minf(ab,_neben(z[0],z[1],p))
			if ab>rand:
				rand = ab
				wo = p
		if steht>12.0:
			break
		if wagen.weg.index<20:
			fertig = true
			break
	pruefe("Randfahrt um den Kreisel",fertig and zeit<230.0 and top>15.0,["%.0f s" % zeit,"top %.1f" % top,"steht %.0f" % steht,wagen.position_jetzt().round()])
	pruefe("Randfahrt bleibt auf dem Asphalt",rand<-0.8 and quer<2.0,["Rand %.2f" % rand,wo.round(),"Drehung %.2f rad/s" % quer,wo_dreh.round()])


func _strecke(nr: int) -> void:
	var wege := [
		["Breslauer Straße zur B 17 Süd",[["St 2054",1.75,true],["Einfahrt St 2054",0.0,false],["Ring","Einfahrt St 2054","Ausfahrt B 17"],["Ausfahrt B 17",0.0,false],["B 17 Süd",1.75,false]],19.0],
		["B 17 Süd zur Breslauer Straße",[["B 17 Süd",1.75,true],["Einfahrt B 17",0.0,false],["Ring","Einfahrt B 17","Ausfahrt St 2054"],["Ausfahrt St 2054",0.0,false],["St 2054",1.75,false]],19.0],
		["Autobahn von München zum Kreisel und weiter nach Lindau",[["Ausfahrt Kreisel Ost",0.0,false],["Ring","Ausfahrt Kreisel Ost","Auffahrt Lindau"],["Auffahrt Lindau",0.0,false]],17.0],
		["Autobahn von Lindau zum Kreisel und weiter nach München",[["Ausfahrt Kreisel West",0.0,false],["Ring","Ausfahrt Kreisel West","Auffahrt München"],["Auffahrt München",0.0,false]],17.0],
		["Autobahn Richtung Lindau",[["A 96 Lindau",2.0,false]],32.0],
		["Autobahn Richtung München",[["A 96 München",2.0,false]],32.0],
		["LL 9 hinauf und über die Brücke",[["LL 9",1.6,false]],19.0],
	]
	var weg: Array = wege[nr]
	var l: PackedVector3Array = B.kette(weg[1])
	hin(l[1]+Vector3.UP*2.0,l[6])
	await warte(150)
	if w.auto!=null:
		w.spieler.set_physics_process(false)
		w.auto.queue_free()
	w.auto = load("res://scripts/auto.gd").new()
	var auto = w.auto
	auto.freeze = true
	auto.position = l[1]+Vector3.UP
	w.add_child(auto)
	w._steige_ein(auto)
	var blick := (l[3]-l[1]).slide(Vector3.UP).normalized()
	auto.global_transform = Transform3D(Basis(Vector3.UP,atan2(-blick.x,-blick.z)),l[1]+Vector3.UP)
	auto.reset_physics_interpolation()
	k.current = true
	await warte(3)
	auto.linear_velocity = Vector3.ZERO
	auto.angular_velocity = Vector3.ZERO
	auto.freeze = false
	await warte(60)
	# Tempo: 3 m/s² quer in der Kurve, davor mit 2,2 m/s² hinunter.
	var profil := PackedFloat32Array()
	profil.resize(l.size())
	profil.fill(weg[2])
	for j in range(l.size()-3,1,-1):
		var bogen := (l[j+2]-l[j]).slide(Vector3.UP).angle_to((l[j]-l[j-2]).slide(Vector3.UP))/maxf(_flach(l[j+2]-l[j-2])*0.5,0.5)
		profil[j] = minf(minf(weg[2],sqrt(3.0/maxf(bogen,0.001))),sqrt(profil[j+1]*profil[j+1]+4.4*_flach(l[j+1]-l[j])))
	var i := 1
	var luft := 0.0
	var quer := -INF
	var belag := []
	for z: Dictionary in B.plan().zuege.slice(B.sued()):
		belag.append([B.zuglinie(z.name),z.h])
	var wo_quer := Vector3.ZERO
	var wo_luft := Vector3.ZERO
	var top := 0.0
	var stoss := 0.0
	var wo_stoss := Vector3.ZERO
	var alt := 0.0
	var stand := 0
	var dt := Engine.time_scale/Engine.physics_ticks_per_second
	for bild_nr in roundi(240.0/dt):
		await physics_frame
		var p: Vector3 = auto.global_position
		while i<l.size()-4 and _flach(l[i+1]-p)<_flach(l[i]-p):
			i += 1
		if i>=l.size()-4:
			break
		var vor := (l[i+1]-l[i-1]).slide(Vector3.UP).normalized()
		var rechts := Vector3(-vor.z,0,vor.x)
		var tempo: float = auto.linear_velocity.length()
		top = maxf(top,tempo)
		# Die letzten Meter vor der Kartenkante bremst das Spiel selbst.
		if tempo-alt<-stoss and load("res://scripts/kartenkante.gd").enthaelt(Vector2(p.x,p.z)+Vector2(vor.x,vor.z)*95.0):
			stoss = alt-tempo
			wo_stoss = p
		alt = tempo
		stand = stand+1 if tempo<0.5 else 0
		if stand>roundi(6.0/dt):
			break
		var soll: float = profil[mini(i+1+roundi(tempo*0.1),l.size()-1)]
		var ziel := l[mini(i+1+roundi(tempo*0.13),l.size()-1)]
		var nase: Vector3 = (-auto.global_basis.z).slide(Vector3.UP).normalized()
		_achse("vorwaerts","rueckwaerts",(soll-tempo)*0.5)
		_achse("links","rechts",nase.signed_angle_to((ziel-p).slide(Vector3.UP).normalized(),Vector3.UP)*(2.2+tempo*0.16))
		k.look_at_from_position(p+Vector3(0,2.2,0)-vor*7.0,p+vor*10.0+Vector3.UP)
		# Abstand der Wagenmitte zum nächsten Fahrbahnrand, negativ heißt auf dem Asphalt.
		var ab := INF
		for z in belag:
			ab = minf(ab,_neben(z[0],z[1],p))
		if ab>quer:
			quer = ab
			wo_quer = p
		var t := strahl(p,1.0)
		var h: float = p.y-t.position.y if t else 9.0
		if h>luft:
			luft = h
			wo_luft = p
	_achse("vorwaerts","rueckwaerts",0.0)
	_achse("links","rechts",0.0)
	pruefe("Fahrt "+weg[0],i>=l.size()-4,[i,l.size(),auto.global_position.round()])
	pruefe("Auf dem Asphalt, am Boden, ohne Anstoß",quer<-0.9 and luft<1.3 and stoss<1.2 and top>14.0,["Rand %.2f" % quer,wo_quer.round(),"luft %.2f" % luft,wo_luft.round(),"stoss %.2f" % stoss,wo_stoss.round(),"top %.1f" % top])
