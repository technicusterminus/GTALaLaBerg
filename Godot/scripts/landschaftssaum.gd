extends RefCounted
## Reine Fernkulisse hinter der spielbaren Außenkontur. Die erste Reihe folgt
## den Originalpunkten, auch an den Anschlüssen von Fluss und Bahndamm.
const RAND := preload("res://scripts/kartenkante.gd").AUSSEN
const STAFFEL := preload("res://scripts/baumstaffel.gd")
const REIHEN := [0.0, 3.0, 9.0, 16.0, 27.0, 42.0, 62.0, 90.0, 130.0, 185.0,
	260.0, 360.0, 480.0, 630.0, 820.0, 1050.0, 1310.0, 1620.0, 1990.0, 2410.0, 2870.0, 3300.0]
var _auftrag := -1
var _netz := []
var _wald := {}
var _grund := {}
var _wiese := {}
var _wege := {}
var _fluss := {}
var _ufer := {}
var _flur := {}


func beginnen(stadt: Stadt, damm: Node3D) -> void:
	# Die Bahn hat eine eigene Kurven- und Höhenberechnung. Ihre Daten
	# vor dem Start des Hintergrundauftrags im Hauptthread lesen.
	for z in range(2180,7813,8):
		var ort := Vector3(-495,0,z)
		_grund[Vector2(ort.x,z)] = damm._grund(ort)
	for x in range(-1355,-494,10):
		_grund[Vector2(x,7812)] = damm._grund(Vector3(x,0,7812))
	var quellen := []
	for k: Vector2i in stadt._eintraege:
		if k.x in [-5,1] or k.y in [-3,4]:
			var e: Dictionary = stadt._eintraege[k]
			quellen.append([e.id,e.abschnitte])
	_auftrag = WorkerThreadPool.add_task(_bauen.bind(quellen),false,"Gelände am Kartenrand")


func beenden() -> void:
	if _auftrag >= 0:
		WorkerThreadPool.wait_for_task_completion(_auftrag)
		_auftrag = -1


func anzeigen(eltern: Node3D, stadt: Stadt) -> void:
	if _auftrag < 0 or not WorkerThreadPool.is_task_completed(_auftrag):
		return
	beenden()
	var stoff := ShaderMaterial.new()
	stoff.shader = preload("res://shader/kartenflur.gdshader")
	stoff.set_shader_parameter("stadtgruen",preload("res://strecke/stadtgruen.png"))
	stoff.set_shader_parameter("bodenfarbe",preload("res://texturen/foto_boden_farbe.jpg"))
	stoff.set_shader_parameter("bodenrelief",preload("res://texturen/foto_boden_relief.jpg"))
	stoff.set_shader_parameter("saum_wiese",preload("res://texturen/wiese.jpg"))
	stoff.set_shader_parameter("saum_korn",preload("res://texturen/putz.jpg"))
	var lech := stadt._material_stadt("Water",[0.0,0.0,0.0],true)
	for i in _netz.size():
		var feld: Array = _netz[i]
		var teil := MeshInstance3D.new()
		var netz := ArrayMesh.new()
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,feld[0])
		teil.mesh = netz
		teil.name = ("Lechlauf" if feld[1] else "Horizontfläche") + str(i)
		teil.material_override = lech if feld[1] else stoff
		teil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eltern.add_child(teil)
	for art: String in _wald:
		var modell := Moebel.modell(art)
		if modell != null:
			STAFFEL.stelle(eltern,art,modell,_wald[art],690.0)
	_netz.clear()
	_wald.clear()


func _stadt(quellen: Array) -> void:
	for quelle: Array in quellen:
		var datei := FileAccess.open("res://daten/sektoren/%s.msh" % quelle[0],FileAccess.READ)
		if not datei:
			continue
		for a: Dictionary in quelle[1]:
			var laenge := int(a.v)*12
			var ende := datei.get_position() + laenge + int(a.i)*4
			if a.get("uv",false):
				ende += int(a.v)*8
			if a.a in ["Ground","Water","Road"]:
				var punkte := datei.get_buffer(laenge).to_vector3_array()
				for p: Vector3 in punkte:
					if p.x == -2165.0 or p.x == 965.0 or p.z == -1160.0 or p.z == 2180.0:
						var ort := Vector2(p.x,p.z)
						match a.a:
							"Ground":
								_grund[ort] = p.y
								_wiese[ort] = 1.0 if a.c[1]>a.c[0] else (2.0 if a.c[0]==0.5 else 3.0)
							"Water": _fluss[ort] = p.y
							"Road": _wege[ort] = p.y
					elif a.a=="Water" and (p.z< -1155.0 or p.z>2175.0):
						# Beim Schneiden am Ufer liegen die vier gemeinsamen
						# Eckpunkte von Wiese und Fluss etwas weiter innen.
						var ufer := Vector2(p.x,-1160.0 if p.z<0.0 else 2180.0)
						_ufer[ufer] = p.z
						_fluss[ufer] = p.y
			datei.seek(ende)


func _feld(p: Vector2) -> float:
	var x := mini(-1755,floori((p.x+5355.0)/400.0)*400-5355)
	var z := mini(8580,floori((p.y-1780.0)/400.0)*400+1780)
	if z == 1780:
		x = mini(x,-2555)
	var k := Vector2i(x,z)
	if not _flur.has(k):
		var f := FileAccess.open("res://strecke/fuchstal/%d_%d.bin" % [x,z],FileAccess.READ)
		_flur[k] = f.get_buffer(2601*4).to_float32_array()
	var h: PackedFloat32Array = _flur[k]
	return h[roundi((p.y-z)/8.0)*51+roundi((p.x-x)/8.0)]


func _bauen(quellen: Array) -> void:
	_stadt(quellen)
	for i in RAND.size():
		var a: Vector2 = RAND[i]
		var b: Vector2 = RAND[(i+1)%RAND.size()]
		var t := (b-a).normalized()
		var n := t.orthogonal()
		var links := n + (a-RAND[i-1]).normalized().orthogonal()
		var rechts := n + (RAND[(i+2)%RAND.size()]-b).normalized().orthogonal()
		var profil := {}
		if i >= 5 and i <= 10:
			for j in range(0,roundi(a.distance_to(b)),8):
				var punkt := a+t*j
				profil[float(j)] = _feld(punkt)
			profil[a.distance_to(b)] = _grund[b] if _grund.has(b) else _feld(b)
		else:
			for quelle: Dictionary in [_grund,_fluss,_wege]:
				for p: Vector2 in quelle:
					if (p-a).dot(n) == 0.0 and (p-a).dot(p-b) <= 0.0:
						profil[(p-a).dot(t)] = quelle[p]
		var achse := profil.keys()
		achse.sort()
		if achse.size()<2:
			continue
		# Die Koordinate einer Straße kann wenige Rundungsstellen
		# vom projizierten Punkt abweichen. Mit der Achse vergleichen.
		var belag := {}
		var ufer := {}
		if i in [0,1,2,11]:
			for p: Vector2 in _wege:
				if (p-a).dot(n)==0.0:
					belag[(p-a).dot(t)] = true
			for p: Vector2 in _ufer:
				if (p-a).dot(n)==0.0:
					ufer[(p-a).dot(t)] = Vector2(p.x,_ufer[p])
		var wasser := false
		var start := 0
		for j in range(1,achse.size()):
			var fliesst := (ufer.has(achse[j]) or _fluss.has(a+t*float(achse[j]))) and (ufer.has(achse[j-1]) or _fluss.has(a+t*float(achse[j-1])))
			if wasser != fliesst:
				if j-1 > start:
					_band(a,b,links,rechts,profil,belag,ufer,achse.slice(start,j),wasser)
				wasser = fliesst
				start = j-1
		_band(a,b,links,rechts,profil,belag,ufer,achse.slice(start),wasser)
	_grund.clear()
	_wiese.clear()
	_wege.clear()
	_fluss.clear()
	_ufer.clear()
	_flur.clear()


func _band(a: Vector2, b: Vector2, links: Vector2, rechts: Vector2,
		profil: Dictionary, belag: Dictionary, ufer: Dictionary, achse: Array, wasser: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var anfang := 0
	var vorreihe := PackedInt32Array()
	var laenge := a.distance_to(b)
	var achsrichtung := (b-a).normalized()
	for d: float in REIHEN:
		var reihe := PackedInt32Array()
		var schritt := 1 if d<90 else (4 if d<360 else 12)
		for j in range(0,achse.size()+schritt-1,schritt):
			var k := mini(j,achse.size()-1)
			if not reihe.is_empty() and reihe[-1]==k:
				break
			reihe.append(k)
			var s: float = achse[k]
			var p := a+achsrichtung*s
			var m := links.lerp(rechts,s/laenge)
			var q := p+m*d
			var innen := smoothstep(0.0,170.0,minf(s,laenge-s))
			q -= achsrichtung*achsrichtung.dot(m)*innen*minf(72.0,d)
			# Ein gemeinsamer Versatz hält beide Böschungen und den Fluss zusammen.
			q += achsrichtung*sin(s/laenge*PI)*sin(d*0.010)*minf(43.0,d*0.12)
			var hoch: float = profil[s]
			var abstand := 1000.0
			if a.y==b.y and a.y in [-1160.0,2180.0]:
				abstand = absf(p.x-105.0)-30.0 if a.y<0 else absf(p.x+55.0)-230.0
			var pegel := 0.03 if p.y<0.0 else 9.7
			var huegel := 58.0+25.0*sin(q.x*0.005+cos(q.y*0.005))+19.0*cos(q.y*0.008-q.x*0.002)
			var welle := 1.8*sin(q.x*0.034+q.y*0.017)+1.4*cos(q.y*0.043-q.x*0.032)
			var y := lerpf(hoch,huegel,smoothstep(0.0,720.0,d)) + welle*smoothstep(0.0,49.0,d)
			if abstand < 120.0:
				var tal := pegel+maxf(abstand-7.0,0.0)*0.15
				y = lerpf(y,tal,smoothstep(0.0,30.0,d)*(1.0-smoothstep(0.0,120.0,abstand)))
			if wasser:
				y = lerpf(hoch,pegel,smoothstep(0.0,12.0,d))
			if d == 0.0 and ufer.has(s):
				q = ufer[s]
			var strasse := belag.has(s)
			# Mit zunehmender Entfernung den Weg im Gehölz auslaufen lassen.
			# Das Profil an der Naht behält die Wiesenart des Originaldreiecks.
			st.set_uv2(Vector2(_wiese.get(p,0.0),0.0))
			st.set_uv(Vector2(d,1.0 if strasse else 0.0))
			var ort := Vector3(q.x,y,q.y)
			st.add_vertex(ort)
			if d>=16 and d<=130 and not strasse and abstand>5.0 and not wasser and s>5.0 and s<laenge-5.0:
				_gehoelz(ort)
		# Zwischen den Reihen dünnen wir aus. Beim Verbinden bleiben auch
		# die einzelnen Zwischenpunkte der jeweils feineren Linie erhalten.
		if not vorreihe.is_empty():
			var u := 0
			var v := 0
			var alt := anfang-vorreihe.size()
			while u+1<vorreihe.size() or v+1<reihe.size():
				st.add_index(alt+u)
				st.add_index(anfang+v)
				if v+1>=reihe.size() or (u+1<vorreihe.size() and vorreihe[u+1]<=reihe[v+1]):
					u += 1
					st.add_index(alt+u)
				else:
					v += 1
					st.add_index(anfang+v)
		vorreihe = reihe
		anfang += reihe.size()
	# Die Fahrbahndecke kann bis zu 20 cm über der Grundfläche liegen.
	# Eine kurze, nach innen gekippte Böschung deckt deren Stirnseiten ab.
	if not wasser and not belag.is_empty():
		for j in achse.size():
			var s: float = achse[j]
			var p: Vector2 = ufer.get(s,a+achsrichtung*s)
			p -= achsrichtung.orthogonal()*0.16
			st.set_uv2(Vector2(_wiese.get(p,0.0),0.0))
			st.set_uv(Vector2(0,1 if belag.has(s) else 0))
			st.add_vertex(Vector3(p.x,float(profil[s])-0.32,p.y))
			if j>0:
				for idx: int in [anfang+j-1,j-1,anfang+j,anfang+j,j-1,j]:
					st.add_index(idx)
	st.generate_normals()
	_netz.append([st.commit_to_arrays(),wasser])


func _gehoelz(ort: Vector3) -> void:
	var muster := sin(ort.x*0.033+ort.z*0.024+1.6*sin(ort.z*0.061))
	muster += sin(ort.z*0.075-ort.x*0.016+1.9*cos(ort.x*0.043))
	var f := fposmod(sin(ort.x*12.98+ort.z*78.23)*43758.54,1.0)
	if muster<0.94 or f<0.31:
		return
	var art := "Baum_Ahorn" if muster<1.46 else "Baum_Fichte"
	if not _wald.has(art):
		_wald[art] = []
	var dreh := Basis(Vector3.UP,f*TAU).scaled(Vector3.ONE*(0.62+0.74*f))
	_wald[art].append(Transform3D(dreh,ort-Vector3.UP*0.16))
