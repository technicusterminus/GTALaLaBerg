extends RefCounted
## Daten der B 17 (Tools/baue_b17.py), einmal gelesen und von Gelände, Fahrbahn und Verkehr geteilt.
static var _plan := {}
static var _kurs := {}
static var _nordkurs := {}
static var _sued := 0


static func _lies(datei: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/"+datei))
	if d is Dictionary:
		return d
	push_error(datei+" fehlt. Bitte Tools/baue_bahnflur.py, baue_b17.py und baue_ortsnetz.py ausführen.")
	return {}


## Straßen von Unterdießen ab dem Ende der LL 18 (Tools/baue_ortsnetz.py), leer wenn sie fehlen.
static func ort() -> Dictionary:
	return _lies("ortsnetz.json")


static func plan() -> Dictionary:
	if _plan.is_empty():
		_plan = _lies("b17.json")
		_sued = _plan.get("zuege",[]).size()
		# Kreisel, A 96 und Anschlüsse im Nordwesten (Tools/baue_nordwest.py) hinten anhängen.
		var nord := _lies("nordwest/plan.json")
		_plan.zuege.append_array(nord.get("zuege",[]))
		for art: String in ["bruecken","planken","ohnekappe"]:
			for teil: Array in nord.get(art,[]):
				teil[0] = int(teil[0])+_sued
			_plan[art] = _plan.get(art,[])+nord.get(art,[])
		# Das Stück an der westlichen Stadtkante zuletzt, damit die Nummern davor gelten (Tools/baue_b17stadt.py).
		_plan.zuege.append_array(_lies("b17_stadt.json").get("zuege",[]))
	return _plan


## So viele Züge gehören zur Strecke nach Süden, danach folgt der Nordwesten.
static func sued() -> int:
	plan()
	return _sued


## Linie eines Zuges, um "rechts" Meter nach rechts versetzt, auf Wunsch gegen die Zugrichtung.
static func zuglinie(name: String, rechts := 0.0, zurueck := false) -> PackedVector3Array:
	var l := PackedVector3Array()
	for z: Dictionary in plan().get("zuege",[]):
		if z.name==name:
			for i in z.h.size():
				l.append(Vector3(z.p[i*2],(z.y[i*2]+z.y[i*2+1])*0.5,z.p[i*2+1])*0.01)
	if zurueck:
		l.reverse()
	var spur := PackedVector3Array()
	for i in l.size():
		var v := (l[mini(i+1,l.size()-1)]-l[maxi(i-1,0)]).slide(Vector3.UP).normalized()
		spur.append(l[i]+Vector3(-v.z,0,v.x)*rechts)
	return spur


## Fahrlinie über mehrere Züge: [Name, rechts, zurueck] oder ["Ring", von Zug, bis Zug] für das Stück
## auf der äußeren Spur des Kreisels. Übergänge und Spurwechsel werden zu weichen Bögen.
static func kette(teile: Array) -> PackedVector3Array:
	var l := PackedVector3Array()
	for t: Array in teile:
		var neu: PackedVector3Array = _ring(t[1],t[2]) if t[0]=="Ring" else zuglinie(t[0],t[1],t[2])
		if not l.is_empty():
			# Der nächste Zug kann schon auf dem letzten beginnen.
			var ab := l.size()-1
			for i in range(maxi(0,l.size()-14),l.size()):
				if l[i].distance_squared_to(neu[0])<l[ab].distance_squared_to(neu[0]):
					ab = i
			l.resize(ab+1)
		for p in neu:
			if not l.is_empty():
				var weit := l[-1].distance_to(p)
				if weit<1.4:
					continue
				for j in range(1,ceili(weit/4.5)):
					l.append(l[-1].move_toward(p,weit/ceili(weit/4.5)))
			l.append(p)
	for runde in 3:
		var alt := l.duplicate()
		for i in range(1,l.size()-1):
			l[i] = (alt[i-1]+alt[i]*2.0+alt[i+1])*0.25
	return l


static func _ring(a: String, b: String) -> PackedVector3Array:
	var r := zuglinie("Kreisel",2.6)
	r.resize(r.size()-1)
	var von := naechster(r,zuglinie(a)[-1])+6
	var bis := naechster(r,zuglinie(b)[0])-6
	var l := PackedVector3Array()
	for i in posmod(bis-von,r.size())+1:
		l.append(r[(von+i)%r.size()])
	return l


static func naechster(linie: PackedVector3Array, p: Vector3) -> int:
	var beste := 0
	for i in linie.size():
		if linie[i].distance_squared_to(p)<linie[beste].distance_squared_to(p):
			beste = i
	return beste


static func kurs() -> Dictionary:
	if _kurs.is_empty():
		_kurs = _lies("b17_kurs.json")
	return _kurs


## Der zweite Rundkurs: Autobahnkreisel, Unterführung, Unterdießen und zurück.
static func nordkurs() -> Dictionary:
	if _nordkurs.is_empty():
		_nordkurs = _lies("b17_nordkurs.json")
	return _nordkurs


## Fahrbahnbett in eine Flurkachel eintragen. Nachbarkacheln erhalten an der Kante gleiche Werte.
static func anschliessen(e: Vector2i, hoehen: PackedFloat32Array) -> void:
	var flur: Dictionary = plan().get("flur",{})
	var punkte: Array = flur.get("%d_%d" % [e.x,e.y],[])
	for i in range(0,punkte.size(),2):
		hoehen[int(punkte[i])] = punkte[i+1]*0.001


## Straßengraph südlich der Stadt für die Streifen: Punkte (Meter) und gerichtete Kanten.
## Der Punkt "stadt" schließt an das Ende des Stadtnetzes an.
static func netz(stadt: Vector3) -> Dictionary:
	var zuege: Array = plan().get("zuege",[]).slice(0,sued())
	var linien := []
	var fest := []
	for z: Dictionary in zuege:
		var l := PackedVector3Array()
		for i in z.h.size():
			l.append(Vector3(z.p[i*2],(z.y[i*2]+z.y[i*2+1])*0.5,z.p[i*2+1])*0.01)
		linien.append(l)
		fest.append({0:true,l.size()-1:true})
	# Wo ein Zug endet oder kreuzt, bekommt auch der andere einen Knoten.
	var paare := []
	for a in linien.size():
		for ende: int in [0,linien[a].size()-1]:
			for b in linien.size():
				var n := _nah(linien[b],linien[a][ende]) if a!=b else [0,INF]
				if n[1]<2.5:
					fest[b][n[0]] = true
					paare.append([a,ende,b,n[0]])
	if linien.size()>2:
		var beste := [0,INF]
		var i := 0
		for j in linien[2].size():
			var n := _nah(linien[0],linien[2][j])
			if n[1]<beste[1]:
				beste = n
				i = j
		if beste[1]<6.0:
			fest[0][beste[0]] = true
			fest[2][i] = true
			paare.append([0,beste[0],2,i])
	var p := PackedVector3Array()
	var e := PackedInt32Array()
	var nr := []
	for a in linien.size():
		var l: PackedVector3Array = linien[a]
		var nummern := {}
		var alt := -1
		var weg := 0.0
		for i in l.size():
			# Das Stadtnetz reicht schon ein Stück über den Stadtrand hinaus.
			if a==1 and l[i].z<=stadt.z+4.0 and not (i+1<l.size() and l[i+1].z>stadt.z+4.0):
				continue
			if alt>=0:
				weg += l[i].distance_to(l[i-1])
				var knick := 0.0
				if i+1<l.size():
					knick = (l[i]-l[alt]).slide(Vector3.UP).angle_to((l[i+1]-l[i]).slide(Vector3.UP))
				if weg<24.0 and knick<0.07 and not fest[a].has(i):
					continue
			nummern[i] = p.size()
			p.append(l[i])
			if alt>=0:
				var m: Array = zuege[a].m
				e.append_array([nummern[alt],nummern[i]])
				if not (int(m[alt])&8 and int(m[i])&8):
					e.append_array([nummern[i],nummern[alt]])
			alt = i
			weg = 0.0
		nr.append(nummern)
	# Anschlüsse sind ein gemeinsamer Knoten. Ein Verbindungsstück von einem Meter quer zur Fahrt
	# sähe für die Streife wie eine Haarnadelkurve aus.
	var statt := range(p.size())
	for q: Array in paare:
		if nr[q[0]].has(q[1]) and nr[q[2]].has(q[3]):
			var von := _vertreter(statt,nr[q[0]][q[1]])
			statt[von] = _vertreter(statt,nr[q[2]][q[3]])
	var neu := PackedVector3Array()
	var platz := {}
	for i in p.size():
		if statt[i]==i:
			platz[i] = neu.size()
			neu.append(p[i])
	var kanten := PackedInt32Array()
	for i in range(0,e.size(),2):
		var von: int = platz[_vertreter(statt,e[i])]
		var nach: int = platz[_vertreter(statt,e[i+1])]
		if von!=nach:
			kanten.append_array([von,nach])
	var stadtrand: int = platz[_vertreter(statt,nr[1].values()[0])] if nr.size()>1 and not nr[1].is_empty() else -1
	return {"p":neu,"e":kanten,"stadt":stadtrand}


static func _vertreter(statt: Array, i: int) -> int:
	while statt[i]!=i:
		i = statt[i]
	return i


static func _nah(l: PackedVector3Array, ort: Vector3) -> Array:
	var bester := 0
	var weit := INF
	for i in l.size():
		var d := Vector2(l[i].x-ort.x,l[i].z-ort.z).length_squared()
		if d<weit:
			weit = d
			bester = i
	return [bester,sqrt(weit)]
