extends Brueckenmodell
## Durchfahrt im amtlichen LoD2-Turm 2460587. Der Datensatz enthält nur die
## geschlossene Außenhülle. Längsachse und Stirnflächen folgen dem Grundriss.
const MITTE := Vector3(376.35,55.82,111.04)
const ACHSE := Vector3(0.9892,0,-0.1466)
const QUER := Vector3(0.1466,0,0.9892)
const SCHMALZTURM := Vector3(49.74,12.73,-18.59)
const PLATZACHSE := Vector3(0.9265,0,0.3763)
const PLATZQUER := Vector3(-0.3763,0,0.9265)
const PROFIL := [Vector2(-2.13,0),Vector2(-2.13,2.49),Vector2(-1.96,3.10),
	Vector2(-1.57,3.69),Vector2(-0.86,4.29),Vector2(0,4.82),Vector2(0.86,4.29),
	Vector2(1.57,3.69),Vector2(1.96,3.10),Vector2(2.13,2.49),Vector2(2.13,0)]


static func _ort(x: float,z: float,h: float) -> Vector3:
	return MITTE+ACHSE*x+QUER*z+Vector3.UP*(h+0.035*x)


## Zwei übriggebliebene Dreiecke eines alten Ersatzdachs vor dem LoD2-Turm.
static func _alter_first(p: Vector3) -> bool:
	return p.distance_squared_to(Vector3(384.40,79.13,102.55))<0.0025


static func ohne_ersatzdach(punkte: PackedVector3Array,indizes: PackedInt32Array) -> PackedInt32Array:
	var frei := PackedInt32Array()
	for i in range(0,indizes.size(),3):
		if not (_alter_first(punkte[indizes[i]]) or _alter_first(punkte[indizes[i+1]]) or _alter_first(punkte[indizes[i+2]])):
			frei.append_array(indizes.slice(i,i+3))
	return frei


static func durchfahrt(flaechen: PackedVector3Array, am_platz := false) -> PackedVector3Array:
	# Reststücke angeschnittener Wanddreiecke bleiben als Pfeiler und Sturz
	# erhalten. Laufbelag und oberes Mauerwerk behalten ihre Originalkollision.
	var ort := SCHMALZTURM if am_platz else MITTE
	var achse := PLATZACHSE if am_platz else ACHSE
	var quer := PLATZQUER if am_platz else QUER
	var breite := 0.86 if am_platz else 1.0
	var hoehe := 0.90 if am_platz else 1.0
	var laenge := 5.0 if am_platz else 23.0
	var grenze := AABB(Vector3(43,5,-25),Vector3(14,13,13)) if am_platz else AABB(Vector3(370,30,105),Vector3(30,31.2,12))
	var ebenen: Array[Plane] = [Plane(achse,ort+achse*laenge),Plane(-achse,ort-achse*5),
		Plane(quer,ort+quer*2.13*breite),Plane(-quer,ort-quer*2.13*breite)]
	for j in range(1,PROFIL.size()-2):
		var a: Vector2 = PROFIL[j]
		var b: Vector2 = PROFIL[j+1]
		var steigung := (b.y-a.y)*hoehe/((b.x-a.x)*breite)
		var ebenennormale := (Vector3.UP-quer*steigung-achse*0.035).normalized()
		ebenen.append(Plane(ebenennormale,ort+quer*a.x*breite+Vector3.UP*a.y*hoehe))
	var ergebnis := PackedVector3Array()
	for j in range(0,flaechen.size(),3):
		var a:=flaechen[j]
		var b:=flaechen[j+1]
		var c:=flaechen[j+2]
		if not am_platz and (_alter_first(a) or _alter_first(b) or _alter_first(c)):
			continue
		var min_ecke := a.min(b).min(c)
		var max_ecke := a.max(b).max(c)
		if not grenze.intersects(AABB(min_ecke,max_ecke-min_ecke)):
			ergebnis.append(a)
			ergebnis.append(b)
			ergebnis.append(c)
			continue
		# Die geschlossene Sockelwand hat einen schmalen waagerechten
		# Deckel. Nach dem Öffnen der Wand blieb der wie eine unsichtbare
		# Schranke quer zum Fahrweg stehen. Nur diese Streifen mitschneiden.
		var normal := (b-a).cross(c-a)
		var mitte := (a+b+c)/3.0-ort
		var h := mitte.y-0.035*mitte.dot(achse)
		var deckel := max_ecke.y-min_ecke.y < 0.001 and h>0.12 and h<2.0 \
				and normal.length_squared()<2.25 and maxf(absf((a-b).dot(quer)),absf((a-c).dot(quer)))>1.8
		if not deckel and absf(normal.normalized().y)>0.52:
			ergebnis.append(a)
			ergebnis.append(b)
			ergebnis.append(c)
			continue
		var innen := PackedVector3Array([a,b,c])
		for ebene in ebenen:
			if innen.is_empty():
				break
			var draussen := Geometry3D.clip_polygon(innen,-ebene)
			for i in range(1,draussen.size()-1):
				ergebnis.append(draussen[0])
				ergebnis.append(draussen[i])
				ergebnis.append(draussen[i+1])
			innen = Geometry3D.clip_polygon(innen,ebene)
	return ergebnis


func baue(sektor: Node3D, am_platz := false) -> void:
	var stein := SurfaceTool.new()
	stein.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PROFIL.size()-1:
		var a: Vector2 = PROFIL[i]
		var b: Vector2 = PROFIL[i+1]
		var normal := (QUER*(b.y-a.y)-Vector3.UP*(b.x-a.x)).normalized()
		var farbe := Color("#c2ad90").darkened(0.04*(i%3))
		for x: float in [-4.35,4.42]:
			var vorn := x+signf(x)*0.20
			var aussen_a := a+Vector2(a.x,(a.y-2.49) if a.y>2.49 else 0.0).normalized()*0.38
			var aussen_b := b+Vector2(b.x,(b.y-2.49) if b.y>2.49 else 0.0).normalized()*0.38
			_steinfeld(stein,[_ort(vorn,a.x,a.y),_ort(vorn,b.x,b.y),_ort(vorn,aussen_b.x,aussen_b.y),_ort(vorn,aussen_a.x,aussen_a.y)],ACHSE*signf(x),farbe)
		_steinfeld(stein,[_ort(-4.57,a.x,a.y),_ort(4.64,a.x,a.y),_ort(4.64,b.x,b.y),_ort(-4.57,b.x,b.y)],normal,farbe.darkened(0.16))
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	stein.set_material(material)
	var netz := MeshInstance3D.new()
	netz.name = "SchmalzturmGewoelbe" if am_platz else "BayertorGewoelbe"
	netz.mesh = stein.commit()
	if am_platz:
		var quelle := Transform3D(Basis(ACHSE,Vector3.UP,QUER),MITTE)
		var ziel := Transform3D(Basis(PLATZACHSE*0.81,Vector3.UP*0.90,PLATZQUER*0.86),SCHMALZTURM)
		netz.transform=ziel*quelle.affine_inverse()
	sektor.add_child(netz)
	if not am_platz:
		_turmschmuck(sektor)


func _turmschmuck(sektor: Node3D) -> void:
	var achsen := Basis(ACHSE,Vector3.UP,QUER)
	var turm := Node3D.new()
	turm.transform = Transform3D(achsen,MITTE)
	sektor.add_child(turm)
	var kalk := _material("#ddcfac")
	var ziegel := _material("#975c48")
	var fenster := _material("#393929")
	# Der LoD2-Turm endet an einer ebenen Dachfläche bei y=87 m.
	# Die Zinnen und ihre Abdeckplatten zeichnen die Silhouette gegen den Himmel.
	for seite: float in [-1.0,1.0]:
		_quader(turm,Vector3(seite*4.40,31.18,0),Vector3(0.46,0.44,9.16),ziegel)
		_quader(turm,Vector3(0,31.18,seite*4.40),Vector3(8.72,0.44,0.46),ziegel)
		for j in 6:
			var abstand := -4.34+1.736*j
			_quader(turm,Vector3(seite*4.36,31.77,abstand),Vector3(0.57,0.91,0.93),kalk)
			_quader(turm,Vector3(seite*4.36,32.24,abstand),Vector3(0.67,0.11,1.02),ziegel)
			if j>0 and j<5:
				_quader(turm,Vector3(abstand,31.77,seite*4.36),Vector3(0.93,0.91,0.57),kalk)
				_quader(turm,Vector3(abstand,32.24,seite*4.36),Vector3(1.02,0.11,0.67),ziegel)
		if seite > 0.0:
			continue  # Ostwand mit fotografisch erfassten Öffnungen und Fassadenschmuck.
		for hoehe: float in [7.1,17.7,25.5]:
			var x := seite*4.53
			_quader(turm,Vector3(x,hoehe,0),Vector3(0.27,1.28,0.57),kalk)
			_quader(turm,Vector3(x+seite*0.16,hoehe+0.06,0),Vector3(0.07,0.91,0.22),fenster)
			_quader(turm,Vector3(x+seite*0.09,hoehe-0.63,0),Vector3(0.42,0.15,0.78),ziegel)
	_vortor(sektor,kalk)
	var patina := _material("#778777",0.65,0.28)
	var messing := _material("#b7995f",0.41,0.52)
	# Spitzen und Traufhöhe der beiden Vortürme aus dem LoD2-Dach.
	for ort: Vector2 in [Vector2(399.2,112.0),Vector2(398.2,104.3)]:
		var dach := CylinderMesh.new()
		dach.radial_segments=8
		dach.top_radius=0.015
		dach.bottom_radius=1.21
		dach.height=5.48
		_modell(sektor,dach,patina).position=Vector3(ort.x,65.06,ort.y)
		var kugel := SphereMesh.new()
		kugel.radius=0.14
		kugel.height=0.28
		_modell(sektor,kugel,messing).position=Vector3(ort.x,67.90,ort.y)


## Die Torblende sitzt zwischen den beiden vorhandenen Vortürmen. Innenkante wie
## im Durchfahrtstest, mit sichtbarer Tiefe am Sturz und bis zur oberen Abdeckung.
func _vortor(sektor: Node3D, putz: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const X := 21.70
	const OBEN := 6.65
	for i in range(1,PROFIL.size()-2):
		var a: Vector2 = PROFIL[i]
		var b: Vector2 = PROFIL[i+1]
		_viereck(st,_ort(X,a.x,a.y),_ort(X,b.x,b.y),_ort(X,b.x,OBEN),_ort(X,a.x,OBEN))
		_viereck(st,_ort(X-0.54,a.x,a.y),_ort(X-0.54,b.x,b.y),_ort(X,b.x,b.y),_ort(X,a.x,a.y))
	for seite: float in [-1.0,1.0]:
		var q := seite*2.13
		_viereck(st,_ort(X,q,0),_ort(X,seite*3.22,0),_ort(X,seite*3.22,OBEN),_ort(X,q,OBEN))
		_viereck(st,_ort(X-0.54,q,0),_ort(X,q,0),_ort(X,q,2.49),_ort(X-0.54,q,2.49))
	st.generate_normals()
	_modell(sektor,st.commit(),putz).name="OestlicherTorbogen"
	var wappen := StandardMaterial3D.new()
	wappen.cull_mode = BaseMaterial3D.CULL_DISABLED
	wappen.albedo_texture = preload("res://texturen/bayertor_ost.jpg")
	wappen.uv1_scale = Vector3(1,0.249,1)
	wappen.uv1_offset = Vector3(0,0.7505,0)
	wappen.roughness = 0.96
	# Die Kontur folgt Krone, Helmdecken und Schild; der fotografierte Putzrand
	# würde sich bei schräger Beleuchtung als helles Rechteck abzeichnen.
	var umriss := PackedVector2Array([Vector2(0.50,0.00),Vector2(0.54,0.078),Vector2(0.64,0.075),
		Vector2(0.69,0.15),Vector2(0.61,0.215),Vector2(0.78,0.31),Vector2(0.82,0.22),
		Vector2(0.90,0.22),Vector2(0.91,0.31),Vector2(0.87,0.36),Vector2(0.92,0.73),
		Vector2(0.89,0.73),Vector2(0.89,0.88),Vector2(0.71,0.97),Vector2(0.50,0.995),
		Vector2(0.24,0.96),Vector2(0.09,0.89),Vector2(0.10,0.75),Vector2(0.05,0.71),
		Vector2(0.11,0.36),Vector2(0.08,0.31),Vector2(0.095,0.25),Vector2(0.17,0.23),
		Vector2(0.20,0.31),Vector2(0.39,0.225),Vector2(0.30,0.15),Vector2(0.32,0.08),
		Vector2(0.46,0.08)])
	var schild := SurfaceTool.new()
	schild.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in Geometry2D.triangulate_polygon(umriss):
		var uv := umriss[index]
		schild.set_uv(uv)
		schild.set_normal(ACHSE)
		schild.add_vertex(_ort(X+0.026,(0.5-uv.x)*1.38,5.73+(0.5-uv.y)*1.38))
	_modell(sektor,schild.commit(),wappen).name="Stadtwappen"



func _steinfeld(st: SurfaceTool,ecken: Array,normal: Vector3,ton: Color) -> void:
	for i: int in [0,1,2,0,2,3]:
		st.set_normal(normal)
		st.set_color(ton.srgb_to_linear())
		st.add_vertex(ecken[i])
