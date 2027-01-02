extends RefCounted
## Reine Fernkulisse hinter der spielbaren Außenkontur. Die erste Reihe folgt
## den Originalpunkten, auch an den Anschlüssen von Fluss und Bahndamm.
const RAND := preload("res://scripts/kartenkante.gd").AUSSEN
const STAFFEL := preload("res://scripts/baumstaffel.gd")
const PANORAMA := preload("res://scripts/fernpanorama.gd")
const REIHEN := [0.0, 3.0, 9.0, 16.0, 27.0, 42.0, 62.0, 90.0, 130.0, 185.0,
	260.0, 360.0, 480.0, 630.0, 820.0, 1050.0, 1310.0, 1620.0, 1990.0, 2410.0, 2870.0, 3300.0]
## Hinter der Kante stehen im Norden, Osten und Süden weitere amtliche Hausmodelle. Dort folgt
## der Boden ihren Fundamenten (Tools/baue_randgelaende.py) und braucht ein dichteres Netz.
const GELAENDE := "res://strecke/randgelaende.bin"
const KARTE := "res://strecke/randkarte.bin"
const DICHT := 12.0
## So weit reichen die Häuser vor der jeweiligen Kante, Reihenfolge wie AUSSEN.
const TIEFE := {0:870.0, 1:640.0, 2:960.0, 3:1080.0, 13:480.0}
const FERNE := 58.0
const STADT_NORD := -1160.0
## Abstand vor der Nordkante und seitlicher Versatz der Flussmitte gegen x 105.
const LECHLAUF: Array[Vector2] = [Vector2(0,0), Vector2(40,-12), Vector2(120,-27), Vector2(160,-38),
	Vector2(200,-54), Vector2(240,-73), Vector2(280,-93), Vector2(320,-107), Vector2(380,-121),
	Vector2(460,-128), Vector2(620,-122), Vector2(880,-105)]
const RASTER := 10.0
const PIXEL := 3.0
var _raster := PackedByteArray()
var _raster_ab := Vector2.ZERO
var _raster_groesse := Vector2i.ZERO
var _karte: Image
var _auftrag := -1
var _netz := []
var _panorama := []
var _wald := {}
var _grund := {}
var _wiese := {}
var _wege := {}
var _fluss := {}
var _ufer := {}
var _flur := {}


func laden() -> void:
	var datei := FileAccess.open(GELAENDE,FileAccess.READ)
	_raster_ab = Vector2(datei.get_32() << 32 >> 32,datei.get_32() << 32 >> 32)
	_raster_groesse = Vector2i(datei.get_32(),datei.get_32())
	_raster = datei.get_buffer(_raster_groesse.x*_raster_groesse.y*2)
	_karte = Image.new()
	if _karte.load_png_from_buffer(FileAccess.get_file_as_bytes(KARTE)) != OK:
		push_error("Randkarte unlesbar")


func beginnen(stadt: Stadt, damm: Node3D) -> void:
	# Die Bahn hat eine eigene Kurven- und Höhenberechnung. Ihre Daten
	# vor dem Start des Hintergrundauftrags im Hauptthread lesen.
	for z in range(2180,7813,8):
		var ort := Vector3(-495,0,z)
		_grund[Vector2(ort.x,z)] = damm._grund(ort)
	for x in range(-1355,-494,10):
		_grund[Vector2(x,7812)] = damm._grund(Vector3(x,0,7812))
	laden()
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
	stoff.set_shader_parameter("randkarte",ImageTexture.create_from_image(_karte))
	stoff.set_shader_parameter("rand_ab",_raster_ab)
	stoff.set_shader_parameter("rand_groesse",Vector2(_karte.get_size())*PIXEL)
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
	_pfeiler(eltern)
	PANORAMA.anzeigen(eltern,_panorama)
	_panorama.clear()
	_netz.clear()
	_wald.clear()
	_raster.clear()
	_karte = null


## Die Lechbrücke der A 96 liegt in den amtlichen Daten ohne Untersicht und Stützen.
func _pfeiler(eltern: Node3D) -> void:
	var von := Vector3(-134,6.0,-1638)
	var bis := Vector3(120,15.8,-1463)
	var weg := bis-von
	var quer := weg.cross(Vector3.UP).normalized()
	var form := BoxMesh.new()
	form.size = Vector3(1.8,1,5.2)
	var beton := StandardMaterial3D.new()
	beton.albedo_color = Color(0.47,0.46,0.43)
	beton.roughness = 0.93
	form.material = beton
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = form
	mm.instance_count = 12
	for i in 12:
		var fuss := von+weg*((i>>1)+0.5)/6.0+quer*(5.6 if i&1 else -5.6)
		var hoch := fuss.y+3.0
		mm.set_instance_transform(i,Transform3D(Basis.looking_at(quer).scaled_local(Vector3(1,hoch,1)),
				Vector3(fuss.x,fuss.y-hoch*0.5,fuss.z)))
	var reihe := MultiMeshInstance3D.new()
	reihe.name = "Autobahnpfeiler"
	reihe.multimesh = mm
	eltern.add_child(reihe)
	var platte := BoxMesh.new()
	platte.size = Vector3(23.6,0.6,weg.length())
	platte.material = beton
	var sicht := MeshInstance3D.new()
	sicht.name = "Autobahnuntersicht"
	sicht.mesh = platte
	sicht.transform = Transform3D(Basis.looking_at(weg),(von+bis)*0.5)
	eltern.add_child(sicht)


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
	if z <= 1780:
		x = mini(x,-2555)
	var k := Vector2i(x,z)
	if not _flur.has(k):
		var f := FileAccess.open("res://strecke/%s/%d_%d.bin" % ["nordwest" if z<1780 else "fuchstal",x,z],FileAccess.READ)
		_flur[k] = f.get_buffer(2601*4).to_float32_array()
	var h: PackedFloat32Array = _flur[k]
	return h[roundi((p.y-z)/8.0)*51+roundi((p.x-x)/8.0)]


func _hoehe(p: Vector2) -> float:
	var f := (p-_raster_ab)/RASTER
	var i := Vector2i(f.floor())
	if i.x<0 or i.y<0 or i.x+1>=_raster_groesse.x or i.y+1>=_raster_groesse.y:
		return FERNE+25.0*sin(p.x*0.005+cos(p.y*0.005))+19.0*cos(p.y*0.008-p.x*0.002) \
				+1.8*sin(p.x*0.034+p.y*0.017)+1.4*cos(p.y*0.043-p.x*0.032)
	var n := (i.y*_raster_groesse.x+i.x)*2
	var m := n+_raster_groesse.x*2
	f -= Vector2(i)
	return lerpf(lerpf(_raster.decode_s16(n),_raster.decode_s16(n+2),f.x),
			lerpf(_raster.decode_s16(m),_raster.decode_s16(m+2),f.x),f.y)*0.01


## Farbe der Belagkarte. Rot 0..255 = 12 m innerhalb bis 12 m außerhalb einer Fahrbahn,
## Grün ebenso für Wege und Höfe, Blau Siedlung, 255 = Hausgrund.
func _belag(p: Vector2) -> Color:
	var i := Vector2i(((p-_raster_ab)/PIXEL).floor())
	if i.x<0 or i.y<0 or i.x>=_karte.get_width() or i.y>=_karte.get_height():
		return Color(1,1,0)
	return _karte.get_pixelv(i)


func _bauen(quellen: Array) -> void:
	_panorama = PANORAMA.baue()
	_stadt(quellen)
	for i in RAND.size():
		var a: Vector2 = RAND[i]
		var b: Vector2 = RAND[(i+1)%RAND.size()]
		var t := (b-a).normalized()
		var n := t.orthogonal()
		var links := n + (a-RAND[i-1]).normalized().orthogonal()
		var rechts := n + (RAND[(i+2)%RAND.size()]-b).normalized().orthogonal()
		var profil := {}
		if i >= 5 and i <= 12:
			for j in range(0,roundi(a.distance_to(b)),8):
				var punkt := a+t*j
				profil[float(j)] = _feld(punkt)
			profil[a.distance_to(b)] = _grund[b] if _grund.has(b) else _feld(b)
		else:
			for quelle: Dictionary in [_grund,_fluss,_wege]:
				for p: Vector2 in quelle:
					if (p-a).dot(n) == 0.0 and (p-a).dot(p-b) <= 0.0:
						profil[(p-a).dot(t)] = quelle[p]
			if i == 13 and not profil.has(0.0):
				profil[0.0] = _feld(a)
		var achse := profil.keys()
		achse.sort()
		if achse.size()<2:
			continue
		# Die Koordinate einer Straße kann wenige Rundungsstellen
		# vom projizierten Punkt abweichen. Mit der Achse vergleichen.
		var belag := {}
		var ufer := {}
		if i in [0,1,2,13]:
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
					_band(a,b,links,rechts,profil,belag,ufer,achse.slice(start,j),wasser,TIEFE.get(i,0.0))
				wasser = fliesst
				start = j-1
		_band(a,b,links,rechts,profil,belag,ufer,achse.slice(start),wasser,TIEFE.get(i,0.0))
	_grund.clear()
	_wiese.clear()
	_wege.clear()
	_fluss.clear()
	_ufer.clear()
	_flur.clear()


func _band(a: Vector2, b: Vector2, links: Vector2, rechts: Vector2,
		profil: Dictionary, belag: Dictionary, ufer: Dictionary, achse: Array, wasser: bool, tiefe: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var anfang := 0
	var vorreihe := PackedInt32Array()
	var laenge := a.distance_to(b)
	var achsrichtung := (b-a).normalized()
	# Fluss und Ufer brauchen dieselben Reihen, sonst klaffen zwischen ihnen Spalten.
	var reihen := REIHEN.duplicate()
	var weiter := 27.0+DICHT
	while weiter<tiefe:
		if not weiter in reihen:
			reihen.append(weiter)
		weiter += DICHT
	reihen.sort()
	for d: float in reihen:
		var reihe := PackedInt32Array()
		var schritt := 1 if d<90 else (4 if d<360 else 12)
		for k in achse.size():
			var s: float = achse[k]
			var knoten := k%schritt==0 or k==achse.size()-1
			if not knoten:
				if d>=tiefe or wasser:
					continue
				var probe := _lage(a,achsrichtung,links,rechts,laenge,s,d)
				if _belag(probe).b8==0:
					continue
			reihe.append(k)
			var p := a+achsrichtung*s
			var q := _lage(a,achsrichtung,links,rechts,laenge,s,d)
			var hoch: float = profil[s]
			var abstand := 1000.0
			if a.y==b.y and a.y in [-1160.0,2180.0]:
				abstand = absf(p.x-105.0)-30.0 if a.y<0 else absf(p.x+55.0)-230.0
			var ufernah := minf(s-float(achse[0]) if achse[0]>0.0 else 1000.0,
					float(achse[-1])-s if achse[-1]<laenge-0.01 else 1000.0)
			var pegel := 0.03 if p.y<0.0 else 9.7
			# An der Kante gilt das Stadtprofil. Der Unterschied zum Randgelände läuft umso
			# weiter aus, je größer er ist.
			var fehlt := hoch-_hoehe(p)
			var y := _hoehe(q)+fehlt*(1.0-smoothstep(0.0,clampf(absf(fehlt)*8.0,40.0,420.0),d))
			if abstand < 120.0:
				var tal := pegel+maxf(abstand-7.0,0.0)*0.15
				# Häuser am Hang behalten ihren Grund, die Uferlinie bleibt auf Pegelhöhe.
				tal = lerpf(tal,y,smoothstep(0.0,0.5,_belag(q).b)*smoothstep(3.0,38.0,ufernah))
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
			if d>=16 and d<=130 and knoten and d in REIHEN and not strasse and ufernah>9.0 and not wasser and s>5.0 and s<laenge-5.0:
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


## Punkt in der Entfernung d vor der Kante. Ein gemeinsamer Versatz hält beide Böschungen
## und den Fluss zusammen.
static func _lage(a: Vector2, achsrichtung: Vector2, links: Vector2, rechts: Vector2,
		laenge: float, s: float, d: float) -> Vector2:
	var m := links.lerp(rechts,s/laenge)
	var q := a+achsrichtung*s+m*d
	var innen := smoothstep(0.0,170.0,minf(s,laenge-s))
	q -= achsrichtung*achsrichtung.dot(m)*innen*minf(72.0,d)
	var bogen := sin(d*0.010)*minf(43.0,d*0.12)
	if a.y == STADT_NORD and achsrichtung.x>0.0:
		# Im Norden folgt der Lech der Rinne zwischen den kartierten Uferbäumen. Die
		# Auffächerung der Reihen wird dafür abgezogen.
		var fluss := (105.0-a.x)/laenge
		var faecher := links.lerp(rechts,fluss).dot(achsrichtung)*(clampf(d,72.0,1000.0)-72.0)
		var i := 1
		while i<LECHLAUF.size()-1 and LECHLAUF[i].x<d:
			i += 1
		var u := LECHLAUF[i-1]
		var v := LECHLAUF[i]
		var versatz := lerpf(u.y,v.y,clampf((d-u.x)/(v.x-u.x),0.0,1.0))
		bogen = (versatz-faecher)/sin(fluss*PI)
	return q+achsrichtung*sin(s/laenge*PI)*bogen


func _gehoelz(ort: Vector3) -> void:
	# Weder auf Straßen und Höfen noch zwischen den Häusern.
	var belag := _belag(Vector2(ort.x,ort.z))
	if belag.r8<180 or belag.g8<150 or belag.b8>120:
		return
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
