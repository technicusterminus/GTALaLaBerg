extends Node3D
## Fuchstalbahn. Die einzige Streckenachse bestimmt Zug, Schienenköpfe und
## Schwellentakt. Die vorhandene nördliche Gleistextur liegt darunter.
const GRENZE := 2180.0
const RAND := -1355.0
const ABSCHNITT := 256.0
const ANFANG := GRENZE - 8.0*ABSCHNITT
const SCHRITT := 0.61
const KOPF := 0.7525
const UEBERGAENGE := [332.0, 691.94, 1535.56, 1683.63, 1701.12, 2356.2, 4365.98, 6516.22, 7612.32]
# S_N3_P4 und S_N2_P4, Y der Geländekante Z 2180 ab X -1355, Abstand 10 m.
const NORD := [38.51,37.64,36.81,35.98,35.30,34.62,34.13,33.65,33.33,33.02,
	32.81,32.60,32.46,32.33,32.25,32.17,32.13,32.10,32.07,32.05,
	32.02,31.99,31.99,31.98,32.15,32.32,33.02,33.72,35.13,36.54,
	38.27,39.99,41.49,42.99,43.85,44.70,44.74,44.78,44.29,43.79,
	43.19,42.59,42.22,41.85,41.72,41.60,41.24,40.88,39.86,38.83,
	37.25,35.66,33.91,32.17,30.84,29.52,29.08,28.65,28.93,29.20,
	29.66,30.19,30.43,30.73,30.83,30.93,31.06,31.18,31.42,31.67,
	31.95,32.24,32.55,32.87,33.23,33.59,34.0,34.4,34.82,35.24,
	35.65,36.06,36.44,36.83,37.15,37.47,37.66]
## Zwischen Z 911 und 983 läuft der Damm neben der Straße in Stützmauern. Darin liegt die
## Unterführung des Pater-Rupert-Mayer-Wegs (Tools/baue_bruecken.py, unterfuehrung).
const DURCHGANG := Vector2(944.2,951.0)
const MAUERFUSS := 6.2
const TRAEGER := 0.81
## Kreuzende Wege südlich der Stadt nach OpenStreetMap: Richtung nach Westen, nach Osten,
## Breite in Metern, Belag (6 Asphalt, 7 Kies).
const WEGE := {
	2356.2: [Vector2(-66,-13),Vector2(14,2),5.0,7.0],
	4365.98: [Vector2(-9,-4),Vector2(11,1),2.8,7.0],
	6516.22: [Vector2(-13.8,2.8),Vector2(15.7,-6.1),2.8,7.0],
	7612.32: [Vector2(-7,2),Vector2(63,-23),6.2,6.0],
}
var _flurland := preload("res://scripts/bahnflur.gd").new()
var _bewuchs := []
var _punkte := PackedVector3Array()
var _z := PackedFloat32Array()
var _meter := PackedFloat32Array()
var _aktiv := {}
var _raster := {}
var _takt := 0.0
var _holz := BoxMesh.new()
var _belag := ShaderMaterial.new()
var _bis := 0
var _null := 0.0


func baue(daten: Dictionary) -> void:
	if not _punkte.is_empty():
		return
	name = "FuchstalGleisbett"
	var s := 0.0
	for p: Array in daten.achse:
		var ort := Vector3(p[0],p[1],p[2])
		if not _punkte.is_empty():
			s += _punkte[-1].distance_to(ort)
		_punkte.append(ort)
		_z.append(ort.z)
		_meter.append(s)
	_null = 2110.5882 - _bei(2178.0).w
	_bis = floori((_z[-1]-ANFANG)/ABSCHNITT)
	_holz.size = Vector3(2.46,0.067,0.214)
	var holz := StandardMaterial3D.new()
	holz.roughness = 0.91
	holz.vertex_color_use_as_albedo = true
	_holz.material = holz
	_belag.shader = Shader.new()
	_belag.shader.code = OBERFLAECHE
	_belag.set_shader_parameter("kies",preload("res://texturen/putz.jpg"))
	_belag.set_shader_parameter("wiese",preload("res://texturen/wiese.jpg"))


func _bei(z: float) -> Vector4:
	var rechts := clampi(_z.bsearch(z),1,_z.size()-1)
	var links := rechts-1
	var t := clampf(inverse_lerp(_z[links],_z[rechts],z),0.0,1.0)
	var p := _punkte[links].lerp(_punkte[rechts],t)
	return Vector4(p.x,p.y,p.z,_null+lerpf(_meter[links],_meter[rechts],t))


func _process(dt: float) -> void:
	_takt -= dt
	if _takt > 0.0 or _punkte.is_empty():
		return
	_takt = 0.24
	if not _bewuchs.is_empty():
		var offen: Array = _bewuchs.pop_front()
		_flurland.bewuchs(offen[0],offen[1])
		_takt = 0.05
		return
	var kamera := get_viewport().get_camera_3d()
	if kamera == null:
		return
	var p := kamera.global_position
	if p.z < _z[0]-610.0 or p.z > _z[-1]+980.0:
		return
	var mitte := floori((p.z-ANFANG)/ABSCHNITT)
	for r in 6:
		for i: int in [mitte-r,mitte+r]:
			if i<0 or i>_bis or _aktiv.has(i):
				continue
			var h := _bei(ANFANG+(i+0.5)*ABSCHNITT)
			var dx := absf(h.x-p.x)
			if i>=8:
				dx = minf(dx,absf(p.x-clampf(p.x,RAND,-495.0)))
			var weite := 590.0 if i<8 else 1260.0
			if Vector2(dx,h.z-p.z).length() < weite:
				# Das Gelände rechnet im Hintergrund, bis dahin den nächsten Abschnitt ansehen.
				if i>=8 and i<30 and not _flurland.bereite(i-8):
					_takt = 0.05
					continue
				_segment(i)
				_takt = 0.0
				return


## Bei einem unmittelbaren Ortswechsel liegen die beiden Anschlusskanten
## schon vor dem ersten Physikbild unter der Figur.
func lade_bei(ort: Vector3) -> void:
	if _punkte.is_empty():
		return
	var mitte := floori((ort.z-ANFANG)/ABSCHNITT)
	for i in range(maxi(mitte-1,0),mini(mitte+2,_bis+1)):
		_segment(i)


func _flur(x: float, z: float) -> float:
	var e := Vector2i(mini(-1755,floori((x+5355.0)/400.0)*400-5355),floori((z-1780.0)/400.0)*400+1780)
	if not _raster.has(e):
		var datei := "res://strecke/fuchstal/%d_%d.bin" % [e.x,e.y]
		_raster[e] = FileAccess.get_file_as_bytes(datei).to_float32_array()
		preload("res://scripts/b17.gd").anschliessen(e,_raster[e])
	var a: PackedFloat32Array = _raster[e]
	var u := clampf((x-e.x)/8.0,0.0,50.0)
	var v := clampf((z-e.y)/8.0,0.0,50.0)
	var ix := mini(49,floori(u))
	var iz := mini(49,floori(v))
	var k := ix+iz*51
	u -= ix
	v -= iz
	if u+v<=1.0:
		return a[k]*(1.0-u-v)+a[k+1]*u+a[k+51]*v
	return a[k+52]*(u+v-1.0)+a[k+51]*(1.0-u)+a[k+1]*(1.0-v)


func _grund(p: Vector3) -> float:
	if p.z < GRENZE:
		# Die nördlichen Widerlager stehen auf dem Stadtboden. Ein Strahl
		# wäre hier vom asynchronen Laden der Stadtkacheln abhängig.
		return p.y - 0.64 - 2.45*smoothstep(785.0,843.0,p.z)*(1.0-smoothstep(990.0,1042.0,p.z)) - 1.56*smoothstep(1910.0,1990.0,p.z)
	if p.x <= RAND:
		return _flur(p.x,p.z)
	return _flurland.hoehe(p.x,p.z)


func _teil(g: Node3D, st: SurfaceTool, titel: String, weite: float, kollision := false) -> void:
	var netz := st.commit()
	var bild := MeshInstance3D.new()
	bild.name = titel
	bild.mesh = netz
	bild.material_override = _belag
	bild.visibility_range_end = weite
	bild.visibility_range_end_margin = 18.0
	bild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(bild)
	if kollision:
		_koerper(g,netz)


## Am Rand eines Abschnitts bleiben beim Zuschneiden Dreiecke ohne Fläche übrig. Sie tragen nichts.
func _koerper(g: Node3D, netz: Mesh) -> void:
	var alle := netz.get_faces()
	var ecken := PackedVector3Array()
	for i in range(0,alle.size(),3):
		if (alle[i+1]-alle[i]).cross(alle[i+2]-alle[i]).length_squared() > 1e-8:
			ecken.append_array([alle[i],alle[i+1],alle[i+2]])
	if ecken.is_empty(): return
	var traeger := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(ecken)
	shape.backface_collision = true
	form.shape = shape
	traeger.add_child(form)
	g.add_child(traeger)


func _rechteck(st: SurfaceTool, k: int, spalten: int) -> void:
	for i: int in [k-spalten-1,k-spalten,k-1,k-spalten,k,k-1]:
		st.add_index(i)


func _landschaft(g: Node3D, start: float) -> void:
	var nr := roundi((start-GRENZE)/ABSCHNITT)
	_flurland.boden(g,nr)
	_bewuchs.append([g,nr])
	# Den Höhenversatz des alten Randpunkts schließt eine Stirnfläche
	# auf den ersten acht Metern, statt ihn auf die neuen Felder zu ziehen.
	if nr==0:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ort: Vector3 in [Vector3(RAND,NORD[0],GRENZE),Vector3(RAND,_flur(RAND,GRENZE),GRENZE),
				Vector3(RAND,_flur(RAND,GRENZE+8.0),GRENZE+8.0)]:
			st.set_uv2(Vector2(5,0))
			st.add_vertex(ort)
		st.generate_normals()
		_teil(g,st,"Stirnflaeche",1580.0,true)


## Fahrbahn über das Gleis: beiderseits vom Schienenkopf auf den Weg im Gelände hinunter.
func _rampe(g: Node3D, z: float) -> void:
	var daten: Array = WEGE[z]
	var p := _bei(z)
	var mitte := Vector3(p.x,p.y-0.012,p.z)
	var vor := _bei(z+3.0)-_bei(z-3.0)
	var gleis := Vector3(vor.x,0,vor.z).normalized()
	var halb: float = daten[2]*0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for seite: int in 2:
		var hin: Vector2 = daten[seite]
		var weg := Vector3(hin.x,0,hin.y).normalized()
		var quer := Vector3(-weg.z,0,weg.x)
		# Die erste Reihe folgt der Schiene, auch wenn der Weg schräg kreuzt.
		var schraeg := quer.dot(gleis)
		var neigung := weg.dot(gleis)/schraeg
		var ab: float = 1.36/absf(schraeg)
		var ende := mitte+weg*12.0
		var lang := clampf(absf(_grund(ende)-mitte.y)*13.0,9.0,30.0)
		for j in 13:
			var s := lang*j/12.0
			for i in 6:
				var q: float = [-1.0,-1.0,-0.33,0.33,1.0,1.0][i]*halb
				var ort := mitte+weg*(ab+s+q*neigung*(1.0-j/12.0))+quer*q
				var grund := _grund(ort)
				var y := maxf(lerpf(mitte.y,grund+0.05,smoothstep(0.0,lang,s)),grund+0.05)
				if i==0 or i==5:
					ort += quer*signf(q)*(0.35+1.4*maxf(y-grund,0.0))
					y = _grund(ort)-0.12
				st.set_uv2(Vector2(daten[3],0))
				st.add_vertex(Vector3(ort.x,y,ort.z))
				if i>0 and j>0:
					_rechteck(st,seite*78+j*6+i,6)
	st.generate_normals()
	_teil(g,st,"Wegrampe",900.0,true)


func _exit_tree() -> void:
	_flurland.beenden()


func _segment(i: int) -> void:
	if _aktiv.has(i):
		return
	var g := Node3D.new()
	g.name = "Bahndamm_%02d" % i
	add_child(g)
	_aktiv[i] = g
	var start := maxf(_z[0], ANFANG+i*ABSCHNITT)
	var ende := minf(_z[-1], ANFANG+(i+1)*ABSCHNITT)
	if start >= GRENZE:
		_landschaft(g,start)
	var st := SurfaceTool.new()
	var boden := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	boden.begin(Mesh.PRIMITIVE_TRIANGLES)
	var schwellen: Array[Transform3D] = []
	var punkte := PackedVector4Array([_bei(start)])
	for n in range(_z.bsearch(start,false),_z.bsearch(ende)):
		var p := _punkte[n]
		punkte.append(Vector4(p.x,p.y,p.z,_meter[n]+_null))
	punkte.append(_bei(ende))
	# Die Laibungen brauchen je drei Querschnitte: Mauerfuß, Mauerkopf, Träger.
	var laibung := {}
	for seite: float in [DURCHGANG.x,DURCHGANG.y]:
		if seite<=start or seite>=ende:
			continue
		var nach := 1.0 if seite==DURCHGANG.x else -1.0
		var stelle := 0
		while punkte[stelle].z<seite:
			stelle += 1
		for n: int in ([0,1,2] if nach>0.0 else [2,1,0]):
			punkte.insert(stelle,_bei(seite+nach*0.01*(n-1)))
			laibung[stelle] = [n,nach]
			stelle += 1
	var s := ceilf(punkte[0].w/SCHRITT)*SCHRITT
	for j in punkte.size():
		var v := punkte[j]
		var ort := Vector3(v.x,v.y,v.z)
		var diff := _bei(v.z+1.6)-_bei(v.z-1.6)
		var quer := Vector3(diff.z,0,-diff.x).normalized()
		var bruecke := smoothstep(911.0,920.0,v.z)*(1.0-smoothstep(972.0,983.0,v.z))
		var teil: int = laibung[j][0] if laibung.has(j) else (2 if v.z>DURCHGANG.x and v.z<DURCHGANG.y else 0)
		var tiefe := MAUERFUSS if teil==0 else TRAEGER
		var links := _boeschung(ort,-quer,bruecke,tiefe)
		var rechts := _boeschung(ort,quer,bruecke,tiefe)
		var hoch := Vector3.UP
		# Ein Abschnitt besteht aus Damm, Stegen, Köpfen und Deckblech.
		# Je zwei aufeinanderfolgende Punkte bilden einen Längsstreifen.
		var l := ort-quer*1.36-hoch*0.154
		var r := ort+quer*1.36-hoch*0.154
		var lk := ort-quer*KOPF
		var rk := ort+quer*KOPF
		var schiene := quer*0.035
		var unten := hoch*0.109
		var reihe := PackedVector3Array([links,l, l,r, r,rechts,
			lk-schiene-unten,lk-schiene, lk-schiene,lk+schiene, lk+schiene,lk+schiene-unten,
			rk-schiene-unten,rk-schiene, rk-schiene,rk+schiene, rk+schiene,rk+schiene-unten,
			rechts,links])
		for k in reihe.size():
			# Untergurt nur an der Brücke sichtbar, sonst im Untergrund.
			var art := 0 if k<6 else (5 if teil==2 else 0) if k>=18 else 2 if (k%6 in [2,3]) else 1
			var normal := hoch
			if art==1:
				normal = -quer if k%6<2 else quer
			elif k<2 or k==4 or k==5:
				normal = (reihe[k | 1]-reihe[k & ~1]).cross(Vector3(0,0,-1)).normalized()
			elif art==5:
				normal = Vector3.DOWN
			if k>=18 and laibung.has(j) and teil<2:
				normal = Vector3(-quer.z,0,quer.x)*float(laibung[j][1])
				if normal.z*float(laibung[j][1])<0.0:
					normal = -normal
			st.set_normal(normal)
			st.set_uv(Vector2((reihe[k]-ort).dot(quer),v.w))
			# Negativ: Mauerwerk, positiv: Stahlträger.
			st.set_uv2(Vector2(art,bruecke if teil==2 else -bruecke))
			st.add_vertex(reihe[k])
			if j>0 and k%2==1:
				_rechteck(st,j*reihe.size()+k,reihe.size())
		# Die Kapsel läuft über eine durchgehende Platte. Die kleinen
		# Zwischenräume zwischen den Schwellen fangen kein Rad ein.
		var profil := PackedVector3Array([links, l, l+hoch*0.105, r+hoch*0.105, r,rechts, links])
		for k in profil.size():
			boden.add_vertex(profil[k])
			if j>0 and k>0:
				_rechteck(boden,j*profil.size()+k,profil.size())
		if j==0:
			continue
		var alt := punkte[j-1]
		var a := Vector3(alt.x,alt.y,alt.z)
		var vor := a.direction_to(ort)
		var x := Vector3(vor.z,0,-vor.x).normalized()
		var basis := Basis(x,vor.cross(x),vor)
		while s<v.w:
			var t := clampf((s-alt.w)/(v.w-alt.w),0.0,1.0)
			var p := a.lerp(ort,t)
			if not _uebergang(p.z):
				schwellen.append(Transform3D(basis,p-hoch*0.142))
			s += SCHRITT
	_teil(g,st,"Schienen",540.0 if i<8 else 1170.0)
	_koerper(g,boden.commit())
	if not schwellen.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _holz
		mm.instance_count = schwellen.size()
		for n in schwellen.size():
			mm.set_instance_transform(n,schwellen[n])
			mm.set_instance_color(n,Color(0.071,0.051,0.038)*lerpf(0.72,1.20,fposmod(n*0.783,1.0)))
		var holz := MultiMeshInstance3D.new()
		holz.name = "Schwellen"
		holz.multimesh = mm
		holz.visibility_range_end = 210.0
		holz.visibility_range_end_margin = 8.0
		holz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(holz)
	for z: float in UEBERGAENGE:
		if z>=start and z<ende:
			_platten(g,z)
			if WEGE.has(z):
				_rampe(g,z)


func _boeschung(ort: Vector3, quer: Vector3, bruecke: float, tiefe: float) -> Vector3:
	var h := maxf(0.30,ort.y-_grund(ort+quer*1.72))
	var weite := 1.72+minf(8.5,h*1.32)
	var fuss := ort+quer*weite
	fuss.y = minf(ort.y-0.25,_grund(fuss)-0.165)
	return fuss.lerp(ort+quer*(1.78 if tiefe<1.0 else 1.88)-Vector3.UP*tiefe,bruecke)


func _uebergang(z: float) -> bool:
	for wert: float in UEBERGAENGE:
		if absf(z-wert)<3.27:
			return true
	return false


func _platten(g: Node3D, z: float) -> void:
	var p := _bei(z)
	var d := _bei(z+3.45)-_bei(z-3.45)
	var vor := Vector3(d.x,d.y,d.z)
	var x := Vector3(vor.z,0,-vor.x).normalized()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("545551")
	material.roughness = 0.84
	for seite in [-1.0,0.0,1.0]:
		var form := BoxMesh.new()
		form.size = Vector3(1.34 if seite==0.0 else 0.55,0.146,vor.length())
		form.material = material
		var platte := MeshInstance3D.new()
		platte.mesh = form
		platte.position = Vector3(p.x,p.y-0.083,p.z)+x*float(seite)*1.092
		platte.basis = Basis(x,vor.normalized().cross(x),vor.normalized())
		platte.visibility_range_end = 320.0
		platte.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(platte)

const OBERFLAECHE := """
shader_type spatial;
render_mode cull_disabled;
global uniform float naesse;
uniform sampler2D kies : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wiese : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 ort;
varying vec3 NORMAL_WELT;
void vertex() { ort = VERTEX; NORMAL_WELT = NORMAL; }
float zufall(vec2 v) {
	vec3 q = fract(vec3(v.xyx) * vec3(0.1031,0.11369,0.13787));
	q += dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
void fragment() {
	vec2 xz = ort.xz;
	float fleck = texture(kies,xz*0.17).r;
	vec3 c = vec3(0.127,0.113,0.101);
	float rau = 0.88;
	float metall = 0.0;
	if (UV2.x > 5.5) {
		float korn = texture(kies,xz*0.62).r;
		c = UV2.x > 6.5 ? vec3(0.330,0.262,0.176)*(0.60+0.62*korn) : vec3(0.122,0.115,0.130)*(0.62+0.53*korn);
	} else if (UV2.x > 4.5) {
		c = vec3(0.071,0.091,0.099);
	} else if (UV2.x > 1.5) {
		c = vec3(0.318,0.308,0.292)+fleck*0.06;
		rau = 0.32;
		metall = 0.63;
	} else if (UV2.x > 0.5) {
		c = vec3(0.112,0.061,0.034)*(0.68+fleck);
		metall = 0.31;
	} else {
		float nah = 1.0-smoothstep(0.020,0.18,length(fwidth(UV)));
		float stein = zufall(floor(UV*vec2(23.0,17.0)));
		c *= (0.65+0.74*fleck)*(1.0+nah*(stein-0.5));
		float gras = texture(wiese,xz*0.38).g;
		c = mix(c,vec3(0.084,0.111,0.034)*(0.52+gras*2.08),smoothstep(1.61,3.54,abs(UV.x)));
		c = mix(c,vec3(0.074,0.093,0.103),smoothstep(1.36,1.43,abs(UV.x))*max(UV2.y,0.0));
		// Stützmauer: versetzte Quaderlagen mit Fugen, Ablauf unter der Deckplatte.
		float mauer = smoothstep(0.55,0.75,-UV2.y);
		if (mauer > 0.0 && (abs(UV.x) > 1.37 || abs(NORMAL_WELT.y) < 0.4)) {
			vec2 m = vec2(UV.y+UV.x,ort.y)/vec2(0.92,0.41);
			float lage = floor(m.y);
			m.x += 0.5*mod(lage,2.0)+0.17*zufall(vec2(lage,3.0));
			vec2 rand = min(fract(m),1.0-fract(m))*vec2(0.92,0.41);
			float fuge = 1.0-smoothstep(0.006,0.017,min(rand.x,rand.y));
			fuge *= 1.0-smoothstep(0.02,0.12,length(fwidth(m)));
			float quader = zufall(vec2(floor(m.x),lage));
			vec3 s = mix(vec3(0.275,0.252,0.208),vec3(0.375,0.352,0.302),quader);
			s *= 0.66+0.62*texture(kies,vec2(m.x,m.y)*0.31).r;
			s *= 1.0-0.30*texture(kies,vec2(UV.y*0.11,ort.y*0.012)).r;
			s = mix(s,vec3(0.17,0.162,0.146),fuge*0.75);
			c = mix(c,s,mauer);
			rau = 0.93;
		}
	}
	ALBEDO = c*(1.0-0.27*naesse);
	ROUGHNESS = rau-0.16*naesse;
	METALLIC = metall;
}
"""
