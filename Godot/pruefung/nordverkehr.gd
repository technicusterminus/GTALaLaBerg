extends "res://pruefung/b17.gd"
## Durchgangsverkehr Autobahnkreisel – Unterführung – Unterdießen. Teile lassen sich nebeneinander starten.
##   --headless -s res://pruefung/nordverkehr.gd -- --testkonto --kein-mausfang --spielbeginn=frei
##   --teil=linie [--von=0.0 --bis=1.0]   Fahrlinie liegt auf Asphalt und ist frei
##   --teil=begegnung --ort=x,z           beide Kurse halten an einer Stelle Abstand
##   --teil=ring                          Vorfahrt im Kreisel
##   --teil=bruecke                       Erpftinger Straße: lichte Höhe, Böschung, Fugen, Verkehr oben und unten
##   --teil=fahrbahn [--zug=Name --von --bis]   volle Breite: nichts ragt durch den Asphalt, nichts steht darauf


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
		"bruecke":
			await _bruecke()
		"fahrbahn":
			await _fahrbahn()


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


## Die ganze Breite eines Zuges, ohne Angabe der Stadtstrecke. Der alte Belag, Gelände und Bordsteine müssen unter dem Asphalt bleiben.
func _fahrbahn() -> void:
	var zug := {}
	for z: Dictionary in s.B17.plan().zuege:
		if z.name==_wert("zug","B 17 Stadt"):
			zug = z
	pruefe("Zug vorhanden",not zug.is_empty(),_wert("zug","B 17 Stadt"))
	if zug.is_empty():
		return
	var n: int = zug.h.size()
	var durch := {}
	var drauf := {}
	var zahl := 0
	var k := int(n*float(_wert("von","0.0")))
	var ende := int(n*float(_wert("bis","1.0")))
	while k<ende:
		var bis := mini(k+12,ende)
		var achse := []
		for i in range(k,bis):
			var mitte: Vector2 = s._punkt(zug,i)
			var vor: Vector2 = s._richtung(zug,i)
			achse.append([mitte,Vector2(-vor.y,vor.x),vor,(zug.y[i*2]+zug.y[i*2+1])*0.005,(zug.y[i*2+1]-zug.y[i*2])*0.01/(zug.h[i]*0.02)])
		var hier: Array = achse[achse.size()/2]
		hin(Vector3(hier[0].x+hier[1].x*9.0,hier[3]+4.0,hier[0].y+hier[1].y*9.0),Vector3(hier[0].x,hier[3],hier[0].y))
		var frist := Time.get_ticks_msec()+9000
		await warte(60)
		while Time.get_ticks_msec()<frist and not w.stadt.umgebung_geladen():
			await warte(20)
		# Zwischen X −3355 und −2165 liegt kein Stadtsektor, dort trägt das Gelände des Nordwestens.
		if hier[0].x>-2165.0 and hier[0].y<2180.0 and not await _sektor_da(Vector3(hier[0].x,hier[3],hier[0].y)):
			return
		for a: Array in achse:
			for laengs: float in [0.0,2.0]:
				for j in range(-8,9):
					var q := j*0.52
					var o: Vector2 = a[0]+a[1]*q+a[2]*laengs
					var t := strahl(Vector3(o.x,a[3]+a[4]*q,o.y),3.6)      # unter der Waldwegbrücke bleiben gut 4 m
					zahl += 1
					if not t.is_empty() and "Bundesstrasse17" in str(t.collider.get_path()):
						continue
					# Genau auf der Kante zweier Dreiecke rechnet der Strahl manchmal vorbei. Ein Loch ist es nur,
					# wenn auch einen Zentimeter daneben nichts trägt.
					if not t.is_empty() and t.position.y<a[3]+a[4]*q and [a[2],-a[2],a[1],-a[1]].all(func(v: Vector2) -> bool:
							var u := strahl(Vector3(o.x+v.x*0.01,a[3]+a[4]*q,o.y+v.y*0.01),3.6)
							return not u.is_empty() and "Bundesstrasse17" in str(u.collider.get_path())):
						continue
					var pfad := "nichts" if t.is_empty() else str(t.collider.get_path()).right(60)
					if not durch.has(pfad):
						durch[pfad] = [0,Vector3(o.x,0,o.y).round(),0.0 if t.is_empty() else snappedf(t.position.y-a[3]-a[4]*q,0.01)]
					durch[pfad][0] += 1
		await warte(90)      # Gras und Saum wachsen schrittweise um die Kamera
		var feld := AABB(Vector3(achse[0][0].x,achse[0][3]-2.0,achse[0][0].y),Vector3(0,9,0))
		for a: Array in achse:
			feld = feld.expand(Vector3(a[0].x,a[3],a[0].y))
		feld = feld.grow(4.0)
		for m: MultiMeshInstance3D in w.find_children("*","MultiMeshInstance3D",true,false):
			if m.multimesh==null or m.multimesh.mesh==null or s.is_ancestor_of(m) or not m.is_visible_in_tree():
				continue
			if not feld.intersects(m.global_transform*m.multimesh.get_aabb()):
				continue
			var netz: AABB = m.multimesh.mesh.get_aabb()
			for i in m.multimesh.instance_count:
				var t: Transform3D = m.global_transform*m.multimesh.get_instance_transform(i)
				_auf_fahrbahn(achse,t.origin,(t*netz).end.y,m,drauf)
		for m: MeshInstance3D in w.find_children("*","MeshInstance3D",true,false):
			if m.mesh==null or s.is_ancestor_of(m) or not m.is_visible_in_tree() or m.get_aabb().size.length()>9.0 or w.verkehr.is_ancestor_of(m) or w.spieler.is_ancestor_of(m):
				continue
			var kiste: AABB = m.global_transform*m.get_aabb()
			_auf_fahrbahn(achse,Vector3(kiste.get_center().x,kiste.position.y,kiste.get_center().z),kiste.end.y,m,drauf)
		k = bis
	pruefe("Nichts ragt durch den Asphalt",durch.is_empty(),[zahl,durch])
	pruefe("Nichts steht auf der Fahrbahn",drauf.is_empty(),drauf)


## Was im alten Boden wurzelt, beginnt unter dem Asphalt. Entscheidend ist, ob es oben herausschaut.
func _auf_fahrbahn(achse: Array, p: Vector3, oben: float, m: Node, drauf: Dictionary) -> void:
	for a: Array in achse:
		var d: Vector2 = Vector2(p.x,p.z)-a[0]
		var q: float = d.dot(a[1])
		if absf(d.dot(a[2]))>2.1 or absf(q)>4.4:
			continue
		var hoch: float = p.y-a[3]-a[4]*q
		if hoch<-0.7 or hoch>4.5 or oben<a[3]+a[4]*q+0.015:
			return
		var pfad := str(m.get_path()).right(60)
		if not drauf.has(pfad):
			drauf[pfad] = [0,p.snapped(Vector3.ONE*0.1),snappedf(hoch,0.01)]
		drauf[pfad][0] += 1
		return


## Setzt einen Wagen auf den Kurs "route" vor die Stelle i, "vor" Meter zurück.
func _setze_vor(a, i: int, vor: float) -> void:
	var r: PackedVector3Array = a.weg.route
	var k := i
	var weit := 0.0
	while weit<vor:
		weit += r[k].distance_to(r[posmod(k-1,r.size())])
		k = posmod(k-1,r.size())
	k = posmod(k+1,r.size())
	var von: Vector3 = r[posmod(k-1,r.size())]
	var blick := (r[k]-von).slide(Vector3.UP).normalized()
	a.setze_lage(von,blick)
	a.weg.ort = von
	a.weg.index = k
	a.weg.richtung = 1
	a.weg.blick = blick


## Wartet, bis der Stadtsektor an diesem Ort samt Kollision steht.
func _sektor_da(ort_: Vector3) -> bool:
	var id: String = s._sektor(w.stadt,ort_)
	var frist := Time.get_ticks_msec()+40000
	while Time.get_ticks_msec()<frist and w.stadt.wurzel_von(id)==null:
		await warte(20)
	if w.stadt.wurzel_von(id)==null:
		pruefe("Sektor geladen",false,id)
		return false
	return true


## Strahl senkrecht von einer Höhe zur anderen, Fahrzeuge zählen nicht.
func _lot(x: float, z: float, von: float, bis: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x,von,z),Vector3(x,bis,z),1)
	var ohne: Array[RID] = [w.auto.get_rid()]
	for a in w.verkehr.autos:
		if is_instance_valid(a):
			ohne.append(a.get_rid())
	q.exclude = ohne
	return raum.intersect_ray(q)


## Die Erpftinger Straße und der Radweg führen über die B 17, beide Ebenen fahren ungebremst.
func _bruecke() -> void:
	var r: RefCounted = s._nordregelung
	var unten: Dictionary = {}
	var decks := []
	for z: Dictionary in s.B17.plan().zuege:
		if z.name=="B 17 Stadt":
			unten = z
		elif z.name.ends_with("Erpftinger Straße"):
			decks.append(z)
	pruefe("Zwei Überbauten im Plan",decks.size()==2,decks.size())
	if decks.size()!=2:
		return
	var Bau := preload("res://scripts/brueckenbau.gd")
	var mitte := Vector3(-1773.0,33.5,1739.3)
	hin(mitte+Vector3(14,6,10),mitte)
	if not await _sektor_da(mitte):
		return
	await warte(120)
	# Lichte Höhe: von der Fahrbahn der B 17 senkrecht nach oben.
	var niedrig := INF
	var gedeckt := 0
	for k in range(120,175):
		var q := Bau._schnitt(unten,k)
		for u in range(-16,17):
			var o: Vector3 = Bau._ort(q,u*0.265,0.25)
			var treffer := _lot(o.x,o.z,o.y,o.y+12.0)
			if not treffer.is_empty():
				gedeckt += 1
				niedrig = minf(niedrig,treffer.position.y-o.y+0.25)
	pruefe("Lichte Höhe mindestens 4,5 m",gedeckt>80 and niedrig>=4.5,[gedeckt,niedrig])
	# Oben: über beide Fugen hinweg ohne Stufe, auf Straße und Radweg.
	for z: Dictionary in decks:
		var n: int = z.h.size()
		var stufe := 0.0
		var ort_ := Vector3.ZERO
		var loecher := 0
		for spur: float in ([-2.8,-1.6,0.0,1.6,2.8] if z.h[0]>200 else [-0.8,-0.4,0.4,0.8]):
			var letzte := NAN
			var a := Bau._schnitt(z,0)
			var b := Bau._schnitt(z,n-1)
			var vor := ((Bau._schnitt(z,1)[0]-a[0]) as Vector2).normalized()
			var ende := ((b[0]-Bau._schnitt(z,n-2)[0]) as Vector2).normalized()
			var punkte := []
			for t in range(-24,0):
				punkte.append(a[0]+vor*t*0.25+a[1]*spur)
			for k in n-1:
				for t in 12:
					var c := Bau._schnitt(z,k)
					var d := Bau._schnitt(z,k+1)
					punkte.append((c[0]+c[1]*spur as Vector2).lerp(d[0]+d[1]*spur,t/12.0))
			for t in range(0,25):
				punkte.append(b[0]+ende*t*0.25+b[1]*spur)
			for p: Vector2 in punkte:
				var treffer := _lot(p.x,p.y,36.5,28.0)
				if treffer.is_empty() or treffer.position.y<30.5:
					loecher += 1
					continue
				if not is_nan(letzte) and absf(treffer.position.y-letzte)>stufe:
					stufe = absf(treffer.position.y-letzte)
					ort_ = treffer.position
				letzte = treffer.position.y
		pruefe(z.name+": Fugen eben",loecher==0 and stufe<0.07,[loecher,snappedf(stufe,0.001),ort_.snappedf(0.1)])
	# Zwei Wagen der Stadt fahren hinüber, zwei der Bundesstraße darunter durch.
	var oben := []
	for a in w.verkehr.autos:
		if not is_instance_valid(a) or a.geparkt or a.polizei or a.has_meta("b17") or a.has_meta("b17nord") or a.weg.route.size()<20:
			continue
		var i := -1
		for k in a.weg.route.size():
			if Vector2(a.weg.route[k].x-mitte.x,a.weg.route[k].z-mitte.z).length()<7.0:
				i = k
		if i>4 and oben.size()<2:
			_setze_vor(a,i,42.0+oben.size()*16.0)
			oben.append([a,i,0.0,false,INF])
	pruefe("Wagen der Stadt auf dem Weg zur Brücke",oben.size()>=1,oben.size())
	var eigene := []
	for a in w.verkehr.autos:
		if is_instance_valid(a) and a.has_meta("b17nord"):
			eigene.append(a)
	var halb: int = r.route.size()/2
	var stellen := [0,halb]
	for k in r.route.size():
		var j := 0 if k<halb else 1
		if r.route[k].distance_squared_to(mitte)<r.route[stellen[j]].distance_squared_to(mitte):
			stellen[j] = k
	for k in 2:
		_setze_vor(eigene[k],stellen[k],90.0+k*50.0)
		eigene[k].tempo_ms = r._v[stellen[k]]*0.95
	var langsam := INF
	var tiefer := 0.0
	for t in 60*5:
		await warte(6)
		for e: Array in oben:
			var p: Vector3 = e[0].position_jetzt()
			var weit := Vector2(p.x-mitte.x,p.z-mitte.z).length()
			if weit<30.0:
				e[4] = minf(e[4],p.y)
				if e[0].geschwindigkeit_ms().length()<0.4:
					e[2] += 0.1
			if weit>25.0 and e[0].weg.index>e[1]:
				e[3] = true
		for b in [eigene[0],eigene[1]]:
			if b.position_jetzt().distance_to(mitte)<40.0:
				langsam = minf(langsam,b.geschwindigkeit_ms().length())
				tiefer = maxf(tiefer,mitte.y-b.position_jetzt().y)
		if langsam<INF and oben.all(func(e: Array) -> bool: return e[3]):
			break
	var werte := oben.map(func(e: Array) -> Array: return [e[0].modell,snappedf(e[2],0.1),e[3],snappedf(e[4],0.1)])
	pruefe("Oben fährt der Stadtverkehr ohne Halt hinüber",oben.all(func(e: Array) -> bool: return e[3] and e[2]<0.5 and e[4]>31.5),werte)
	pruefe("Unten bremst die Bundesstraße nicht",langsam>17.0 and tiefer>4.5,[snappedf(langsam,0.1),snappedf(tiefer,0.1)])
	# Böschung: von der Sohle bis über die Kante hinaus trägt überall Boden, ohne Spalt und ohne Wand.
	var fehlt := []
	for k in range(52,230,4):
		var q := Bau._schnitt(unten,k)
		hin(Bau._ort(q,0.0,1.0),Bau._ort(q,1.0,1.0))
		if not await _sektor_da(Bau._ort(q,-22.0,0.0)) or not await _sektor_da(Bau._ort(q,22.0,0.0)):
			return
		await warte(6)
		for seite: float in [-1.0,1.0]:
			var letzte := NAN
			for u in range(0,68):
				var o: Vector3 = Bau._ort(q,seite*(5.6+u*0.25),0.0)
				var treffer := _lot(o.x,o.z,48.0,23.0)
				if treffer.is_empty():
					fehlt.append([k,seite,u,o.snappedf(0.01)])
				elif not "Bundesstrasse17" in str(treffer.collider.get_path()):
					if not is_nan(letzte) and absf(treffer.position.y-letzte)>0.45:
						fehlt.append([k,seite,o.snappedf(0.1),snappedf(treffer.position.y-letzte,0.01),treffer.collider.name])
					letzte = treffer.position.y
				else:
					letzte = NAN
	pruefe("Böschung geschlossen",fehlt.is_empty(),[fehlt.size(),fehlt.slice(0,6)])
