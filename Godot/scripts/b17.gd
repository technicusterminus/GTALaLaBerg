extends RefCounted
## Daten der B 17 (Tools/baue_b17.py), einmal gelesen und von Gelände, Fahrbahn und Verkehr geteilt.
static var _plan := {}
static var _kurs := {}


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
	return _plan


static func kurs() -> Dictionary:
	if _kurs.is_empty():
		_kurs = _lies("b17_kurs.json")
	return _kurs


## Fahrbahnbett in eine Flurkachel eintragen. Nachbarkacheln erhalten an der Kante gleiche Werte.
static func anschliessen(e: Vector2i, hoehen: PackedFloat32Array) -> void:
	var flur: Dictionary = plan().get("flur",{})
	var punkte: Array = flur.get("%d_%d" % [e.x,e.y],[])
	for i in range(0,punkte.size(),2):
		hoehen[int(punkte[i])] = punkte[i+1]*0.001


## Straßengraph südlich der Stadt für die Streifen: Punkte (Meter) und gerichtete Kanten.
## Der Punkt "stadt" schließt an das Ende des Stadtnetzes an.
static func netz(stadt: Vector3) -> Dictionary:
	var zuege: Array = plan().get("zuege",[])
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
