extends Node3D
## B 17 von der Schongauer Straße bis zum südlichen Kartenrand: Fahrbahn mit Bankett, Markierung,
## Leitpfosten und Wegweiser. Das Gelände darunter ist 15 cm tiefer eingebettet, sichtbare und
## befahrbare Fläche sind dieselben Dreiecke. Dazu die Regelung des Verkehrs auf dem Rundkurs.
const B17 := preload("res://scripts/b17.gd")
const Brueckenbau := preload("res://scripts/brueckenbau.gd")
const Unterfuehrung := preload("res://scripts/unterfuehrung.gd")
const ABSCHNITT := 64            ## Querschnitte zu 4 m je Baustück
const NAH := 1150.0
const FERN := 1400.0
const WAGEN := 14
const BANKETT := 1.1
# Ort auf der Achse, Seite (+1 rechts bei Fahrt nach Süden), Zeilen, Fahrtrichtung Süden
const SCHILDER := [
	[Vector2(-1068,2262),1.0,"Schongau\nUnterdießen",true],
	[Vector2(-1240,3630),1.0,"Schongau 22 km\nUnterdießen 4 km",true],
	[Vector2(-1716,7350),1.0,"Unterdießen\nAusfahrt 300 m",true],
	[Vector2(-1700,7235),-1.0,"Landsberg a. Lech\n5 km",false],
	[Vector2(-1112,3062),-1.0,"Landsberg\nZentrum",false],
]
var verkehr: Verkehr
var _stuecke := []               ## [Mitte, Zug, von, bis]
var _aktiv := {}
var _takt := 0.0
var _stoff: ShaderMaterial
var _regelung: RefCounted
var _nordregelung: RefCounted


func _ready() -> void:
	name = "Bundesstrasse17"
	var zuege: Array = B17.plan().get("zuege",[])
	for nr in zuege.size():
		var p: Array = zuege[nr].p
		var n := p.size()/2
		var a := 0
		while a<n-1:
			var b := mini(a+ABSCHNITT,n-1)
			# Kein winziges Reststück am Ende.
			if n-1-b<8:
				b = n-1
			var m := (a+b)/2
			_stuecke.append([Vector2(p[m*2],p[m*2+1])*0.01,nr,a,b])
			a = b
	_stoff = ShaderMaterial.new()
	_stoff.shader = Shader.new()
	_stoff.shader.code = OBERFLAECHE
	_stoff.set_shader_parameter("korn",preload("res://texturen/putz.jpg"))
	_stoff.set_shader_parameter("wiese",preload("res://texturen/wiese.jpg"))


func _process(dt: float) -> void:
	_takt -= dt
	if _takt>0.0:
		return
	_takt = 0.2
	var kamera := get_viewport().get_camera_3d()
	if kamera==null:
		return
	var orte := [kamera.global_position]
	if is_instance_valid(Verkehrsauto.fokus):
		orte.append(Verkehrsauto.fokus.global_position)
	var bestes := -1
	var nah := NAH
	for i in _stuecke.size():
		var weit := INF
		for ort: Vector3 in orte:
			weit = minf(weit,_stuecke[i][0].distance_to(Vector2(ort.x,ort.z)))
		if _aktiv.has(i):
			if weit>FERN:
				_aktiv[i].queue_free()
				_aktiv.erase(i)
		elif weit<nah:
			nah = weit
			bestes = i
	if bestes>=0:
		_baue(bestes)
		_takt = 0.0 if nah<420.0 else 0.04


## Im Stadtgebiet liegt die Fahrbahn auf Wiese. Sie gilt im Bodenraster der Sektoren als harte Fläche,
## damit weder Gras noch Saumpflanzen durch den Asphalt wachsen.
func raeume_bewuchs(id: String, stadt: Stadt) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel==null or not wurzel.has_meta(&"harte_bodenflaechen"):
		return
	var hart: Dictionary = wurzel.get_meta(&"harte_bodenflaechen")
	# Auf den Überbauten ebenso: Dort stehen weder Laternen noch Büsche.
	var plan := B17.plan()
	for nr in plan.zuege.size():
		var zug: Dictionary = plan.zuege[nr]
		if zug.name!="B 17 Stadt" and not zug.name.ends_with("Erpftinger Straße"):
			continue
		var rand := 0.1+Brueckenbau.kappe_an(plan,nr,0)
		var vorher := []
		for k in zug.h.size():
			var s := Brueckenbau._schnitt(zug,k)
			var hier := [Brueckenbau._ort(s,-s[2]-rand,0.0),Brueckenbau._ort(s,s[2]+rand,0.0)]
			if not vorher.is_empty() and id in [_sektor(stadt,hier[0]),_sektor(stadt,hier[1]),_sektor(stadt,vorher[0]),_sektor(stadt,vorher[1])]:
				Gras._eintragen(hart,vorher[0],vorher[1],hier[1],Vector3.ZERO,true)
				Gras._eintragen(hart,vorher[0],hier[1],hier[0],Vector3.ZERO,true)
			vorher = hier


static func _sektor(stadt: Stadt, p: Vector3) -> String:
	return stadt._eintraege.get(stadt.sektor_an(p),{}).get("id","")


## Bei einem Ortswechsel liegt die Fahrbahn schon vor dem ersten Physikbild unter dem Wagen.
func lade_bei(ort: Vector3) -> void:
	for i in _stuecke.size():
		if not _aktiv.has(i) and _stuecke[i][0].distance_to(Vector2(ort.x,ort.z))<220.0:
			_baue(i)


func _baue(i: int) -> void:
	var zug: Dictionary = B17.plan().zuege[_stuecke[i][1]]
	var a: int = _stuecke[i][2]
	var b: int = _stuecke[i][3]
	var n: int = zug.h.size()
	var g := Node3D.new()
	add_child(g)
	_aktiv[i] = g
	var orte := PackedVector3Array()
	var normalen := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ecken := PackedInt32Array()
	var pfosten: Array[Transform3D] = []
	var nord: bool = _stuecke[i][1]>=B17.sued()
	var spalten := 6 if nord else 4
	for k in range(a,b+1):
		# In engen Kurven liegen die Punkte zu weit auseinander. Dort runden Zwischenpunkte die Kanten und Linien.
		var teile := 1 if k==b else _feinheit(zug,k)
		var kappe := Brueckenbau.kappe_an(B17.plan(),_stuecke[i][1],k) if nord else 0.0
		for teil in teile:
			_querschnitt(zug,k,float(teil)/teile,nord,kappe,orte,normalen,uv,uv2)
			if k==a and teil==0:
				continue
			var hier := orte.size()-spalten
			for s in spalten-1:
				var h := hier+s
				for ecke: int in [h-spalten,h,h-spalten+1,h-spalten+1,h,h+1]:
					ecken.append(ecke)
		# Leitpfosten alle 48 m, nicht in Einmündungen.
		var art := int(zug.m[k])
		if k%12==6 and k<b and not art&192 and kappe==0.0:
			var p := Vector2(zug.p[k*2],zug.p[k*2+1])*0.01
			var vor := _richtung(zug,k)
			var quer := Vector2(-vor.y,vor.x)
			var halb: float = zug.h[k]*0.01
			for seite: float in [-1.0,1.0]:
				if art & (1 if seite<0.0 else 2) or (int(zug.h[k])<300 and seite<0.0):
					continue
				if _im_anderen(p+quer*seite*(halb+0.75),_stuecke[i][1]):
					continue
				var ort := p+quer*seite*(halb+0.75)
				var y: float = zug.y[k*2+(0 if seite<0.0 else 1)]*0.01-0.2
				# Das schwarze Band zeigt zur Fahrbahn und fällt nach außen ab.
				pfosten.append(Transform3D(Basis(Vector3(quer.x*seite,0,quer.y*seite),Vector3.UP,Vector3(-quer.y*seite,0,quer.x*seite)),
						Vector3(ort.x,y,ort.y)))
	var daten := []
	daten.resize(Mesh.ARRAY_MAX)
	daten[Mesh.ARRAY_VERTEX] = orte
	daten[Mesh.ARRAY_NORMAL] = normalen
	daten[Mesh.ARRAY_TEX_UV] = uv
	daten[Mesh.ARRAY_TEX_UV2] = uv2
	daten[Mesh.ARRAY_INDEX] = ecken
	var netz := ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten)
	var bild := MeshInstance3D.new()
	bild.name = "Fahrbahn"
	bild.mesh = netz
	bild.material_override = _stoff
	bild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(bild)
	var traeger := StaticBody3D.new()
	traeger.name = "B17"
	var form := CollisionShape3D.new()
	var shape := netz.create_trimesh_shape()
	shape.backface_collision = true
	form.shape = shape
	traeger.add_child(form)
	g.add_child(traeger)
	Brueckenbau.ausstatten(g,B17.plan(),_stuecke[i][1],a,b)
	var tunnel: Array = B17.plan().get("tunnel",[])
	if not tunnel.is_empty() and int(tunnel[0])==_stuecke[i][1] and int(tunnel[1])>=a and int(tunnel[1])<b:
		g.add_child(Unterfuehrung.new())
	if not pfosten.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _pfosten()
		mm.instance_count = pfosten.size()
		for k in pfosten.size():
			mm.set_instance_transform(k,pfosten[k])
		var reihe := MultiMeshInstance3D.new()
		reihe.name = "Leitpfosten"
		reihe.multimesh = mm
		reihe.visibility_range_end = 330.0
		reihe.visibility_range_end_margin = 15.0
		g.add_child(reihe)
	for schild: Array in SCHILDER:
		if zug.name in ["B 17","Schongauer Straße"]:
			_schild(g,zug,a,b,schild)


static func _punkt(zug: Dictionary, k: int) -> Vector2:
	var ende: int = zug.h.size()-1
	if k<0 or k>ende:
		# Der Kreisel schließt sich: Anfang und Ende sind derselbe Punkt.
		var rund: bool = zug.p[0]==zug.p[ende*2] and zug.p[1]==zug.p[ende*2+1]
		k = posmod(k,ende) if rund else clampi(k,0,ende)
	return Vector2(zug.p[k*2],zug.p[k*2+1])*0.01


static func _richtung(zug: Dictionary, k: int) -> Vector2:
	return (_punkt(zug,k+1)-_punkt(zug,k-1)).normalized()


## Zwischenpunkte von k bis k+1: je enger die Kurve, desto mehr.
static func _feinheit(zug: Dictionary, k: int) -> int:
	var knick := absf(_richtung(zug,k).angle_to(_richtung(zug,k+1)))
	return 1 if knick<0.022 else 2 if knick<0.05 else 4


## Eine Reihe quer über Fahrbahn, Bankett und Schürze am Punkt k+t.
static func _querschnitt(zug: Dictionary, k: int, t: float, nord: bool, kappe: float, orte: PackedVector3Array, normalen: PackedVector3Array,
		uv: PackedVector2Array, uv2: PackedVector2Array) -> void:
	var n: int = zug.h.size()
	var l := mini(k+1,n-1)
	var p := _punkt(zug,k)
	var vor := _richtung(zug,k)
	var halb: float = zug.h[k]*0.01
	var yl: float = zug.y[k*2]*0.01
	var yr: float = zug.y[k*2+1]*0.01
	if t>0.0:
		p = p.cubic_interpolate(_punkt(zug,l),_punkt(zug,k-1),_punkt(zug,k+2),t)
		vor = vor.lerp(_richtung(zug,l),t).normalized()
		halb = lerpf(halb,zug.h[l]*0.01,t)
		yl = lerpf(yl,zug.y[l*2]*0.01,t)
		yr = lerpf(yr,zug.y[l*2+1]*0.01,t)
	var quer := Vector2(-vor.y,vor.x)
	var c := maxi(k-1,0)
	var gefaelle: float = (zug.y[l*2]+zug.y[l*2+1]-zug.y[c*2]-zug.y[c*2+1])*0.005/maxf((l-c)*4.0,1.0)
	var quergefaelle := (yr-yl)/(2.0*halb)
	var normal := Vector3(-vor.x*gefaelle-quer.x*quergefaelle,1.0,-vor.y*gefaelle-quer.y*quergefaelle).normalized()
	var reihe := [-halb-BANKETT,-halb,halb,halb+BANKETT]
	if nord:
		# Böschungsschürze: Das 8-m-Gelände trifft die Dammkante nicht genau. Auf Brücken fehlt sie.
		# Unter einer schmalen Kappe ist auch für das Bankett kein Platz.
		var rand := halb+(BANKETT if kappe==0.0 or kappe>BANKETT else 0.1)
		var schuerze := rand+(0.01 if kappe>0.0 else 3.4)
		reihe = [-schuerze,-rand,-halb,halb,rand,schuerze]
	for q: float in reihe:
		var ort := p+quer*q
		var y := (yl+yr)*0.5+quergefaelle*q
		var schraeg := normal
		if absf(q)>halb+0.01:
			y -= 0.24
		if absf(q)>halb+BANKETT+0.02:
			y -= 2.0
			schraeg = (normal+Vector3(quer.x,0,quer.y)*signf(q)*0.6).normalized()
		orte.append(Vector3(ort.x,y,ort.y))
		normalen.append(schraeg)
		uv.append(Vector2(q,(k+t)*4.0))
		uv2.append(Vector2(halb,int(zug.m[k])))


func _im_anderen(ort: Vector2, eigener: int) -> bool:
	var zuege: Array = B17.plan().zuege
	for nr in zuege.size():
		if nr==eigener:
			continue
		var p: Array = zuege[nr].p
		for k in zuege[nr].h.size():
			if absf(p[k*2]*0.01-ort.x)<8.0 and Vector2(p[k*2],p[k*2+1]).distance_to(ort*100.0)<zuege[nr].h[k]+120.0:
				return true
	return false


static var _pfostennetz: ArrayMesh


static func _pfosten() -> ArrayMesh:
	if _pfostennetz!=null:
		return _pfostennetz
	var weiss := StandardMaterial3D.new()
	weiss.albedo_color = Color("d9dad4")
	weiss.roughness = 0.6
	var schwarz := StandardMaterial3D.new()
	schwarz.albedo_color = Color("16181a")
	var licht := StandardMaterial3D.new()
	licht.albedo_color = Color("e8ecec")
	licht.metallic = 0.6
	licht.roughness = 0.15
	licht.emission_enabled = true
	licht.emission = Color(0.12,0.12,0.11)
	_pfostennetz = ArrayMesh.new()
	for teil: Array in [[Vector3(0.12,1.02,0.1),Vector3(0,0.46,0),weiss],
			[Vector3(0.126,0.25,0.106),Vector3(0,0.74,0),schwarz],[Vector3(0.05,0.18,0.112),Vector3(0,0.74,0),licht]]:
		var box := BoxMesh.new()
		box.size = teil[0]
		var st := SurfaceTool.new()
		st.append_from(box,0,Transform3D(Basis.IDENTITY,teil[1]))
		st.set_material(teil[2])
		st.commit(_pfostennetz)
	return _pfostennetz


## Gelber Wegweiser auf zwei Rohren neben der rechten Fahrbahnkante.
func _schild(g: Node3D, zug: Dictionary, a: int, b: int, schild: Array) -> void:
	var bestes := -1
	var nah := 14.0
	for k in range(a,b):
		var d := (Vector2(zug.p[k*2],zug.p[k*2+1])*0.01).distance_to(schild[0])
		if d<nah:
			nah = d
			bestes = k
	if bestes<0:
		return
	var k := bestes
	var p := Vector2(zug.p[k*2],zug.p[k*2+1])*0.01
	var vor := (Vector2(zug.p[k*2+2],zug.p[k*2+3])*0.01-p).normalized()
	var quer := Vector2(-vor.y,vor.x)*float(schild[1])
	var ort: Vector2 = p+quer*(zug.h[k]*0.01+2.9)
	var t := Node3D.new()
	t.name = "Wegweiser"
	g.add_child(t)
	var blick := -vor if schild[3] else vor     # Vorderseite zum ankommenden Fahrer
	t.global_transform = Transform3D(Basis(Vector3(blick.y,0,-blick.x),Vector3.UP,Vector3(blick.x,0,blick.y)),
			Vector3(ort.x,zug.y[k*2]*0.01-0.25,ort.y))
	var rohr := StandardMaterial3D.new()
	rohr.albedo_color = Color("8d9294")
	rohr.metallic = 0.5
	rohr.roughness = 0.45
	for x: float in [-1.15,1.15]:
		var stab := CylinderMesh.new()
		stab.top_radius = 0.045
		stab.bottom_radius = 0.045
		stab.height = 3.5
		stab.radial_segments = 8
		_teil(t,stab,rohr,Vector3(x,1.6,-0.06))
	for tafel: Array in [[Vector3(3.3,1.5,0.03),Color("16181a"),0.0],[Vector3(3.22,1.42,0.034),Color("f2b600"),0.0]]:
		var box := BoxMesh.new()
		box.size = tafel[0]
		var farbe := StandardMaterial3D.new()
		farbe.albedo_color = tafel[1]
		farbe.roughness = 0.5
		# Rückstrahlende Folie bleibt auch im Gegenlicht lesbar.
		farbe.emission_enabled = true
		farbe.emission = tafel[1]
		farbe.emission_energy_multiplier = 0.32
		_teil(t,box,farbe,Vector3(0,2.62,0))
	var nummer := _text(t,"B 17" ,Vector3(-1.18,3.06,0.03),52)
	nummer.outline_size = 0
	var text := _text(t,schild[2],Vector3(0.12,2.52,0.03),58)
	text.line_spacing = 6
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size = Vector3(2.4,3.4,0.12)
	form.shape = kasten
	form.position = Vector3(0,1.7,-0.05)
	var traeger := StaticBody3D.new()
	traeger.add_child(form)
	t.add_child(traeger)


func _teil(t: Node3D, netz: Mesh, stoff: Material, ort: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = netz
	m.material_override = stoff
	m.position = ort
	m.visibility_range_end = 520.0
	t.add_child(m)


func _text(t: Node3D, zeile: String, ort: Vector3, groesse: int) -> Label3D:
	var l := Label3D.new()
	l.text = zeile
	l.font_size = groesse
	l.pixel_size = 0.0058
	l.modulate = Color("141414")
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.position = ort
	l.visibility_range_end = 260.0
	t.add_child(l)
	return l


# --- Verkehr ------------------------------------------------------------------------------------

## Eigene Wagen für den 14 km langen Rundkurs. Sie bleiben hier und ziehen nicht in die Stadt um.
static func stelle_wagen(v: Verkehr) -> void:
	_stelle_kurs(v,B17.kurs(),"b17")
	_stelle_kurs(v,B17.nordkurs(),"b17nord")


static func _stelle_kurs(v: Verkehr, d: Dictionary, marke: String) -> void:
	if d.is_empty():
		return
	var route := PackedVector3Array()
	for i in range(0,d.p.size(),3):
		route.append(Vector3(d.p[i],d.p[i+2],d.p[i+1])*0.01)
	var breiten := PackedFloat32Array(d.bp)
	var klassen := PackedInt32Array(d.kp)
	var spur := PackedFloat32Array(d.sp)
	var rand := PackedFloat32Array()
	for i in breiten.size():
		rand.append(maxf(spur[i],breiten[i]*0.5-Verkehrsauto.HALBE_WAGENBREITE))
	const ARTEN := ["kombi","lkw","limousine","city","transporter","kombi","limousine","bus","klein","kombi","lkw","city","limousine","transporter"]
	for nr in WAGEN:
		var a := Verkehrsauto.new()
		a.modell = ARTEN[nr] if Wagenmesh.hat_modell(ARTEN[nr]) else "kombi"
		if marke=="b17nord":
			a.modell = ARTEN[(nr*3+1)%ARTEN.size()] if Wagenmesh.hat_modell(ARTEN[(nr*3+1)%ARTEN.size()]) else "kombi"
		a.lack = Verkehr.LACKE[(nr*5+(2 if marke=="b17" else 7))%Verkehr.LACKE.size()]
		a.tempo_ms = 12.0
		a.breiten = breiten
		a.klassen = klassen
		a.klasse = 0
		a.kreuzungen = PackedInt32Array(d.kreuzungen)
		a.spurversatz = spur
		a.spurversatz_gegen = spur
		a.spurrand = rand
		a.spurrand_gegen = rand
		a.set_meta(marke,true)
		for k in a.kreuzungen:
			if not Verkehrsauto.kreuzung_autos.has(k):
				Verkehrsauto.kreuzung_autos[k] = []
			Verkehrsauto.kreuzung_autos[k].append(a)
		a.weg.setze(route,true)
		var i := (nr*route.size()/WAGEN+40)%route.size()
		a.weg.index = i
		a.weg.ort = route[i-1]
		v.autos.append(a)
		v.add_child(a)
		var blick := (route[i]-route[i-1]).slide(Vector3.UP).normalized()
		a.setze_lage(route[i-1]+Vector3(-blick.z,0,blick.x)*spur[i],blick)
		a.weg.ort = route[i-1]
		a._seitversatz = spur[i]


func _physics_process(dt: float) -> void:
	if verkehr==null:
		return
	if _regelung==null:
		if B17.kurs().is_empty():
			return
		_regelung = preload("res://scripts/b17_verkehr.gd").new()
		_regelung.beginne(verkehr,B17.kurs(),"b17")
		if not B17.nordkurs().is_empty():
			_nordregelung = preload("res://scripts/b17_verkehr.gd").new()
			_nordregelung.beginne(verkehr,B17.nordkurs(),"b17nord")
			_regelung.andere = [_nordregelung]
			_nordregelung.andere = [_regelung]
	_regelung.regle(dt,get_viewport().get_camera_3d())
	if _nordregelung!=null:
		_nordregelung.regle(dt,get_viewport().get_camera_3d())


const OBERFLAECHE := """
shader_type spatial;
global uniform float naesse;
uniform sampler2D korn : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wiese : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 xz;
varying flat int art;
void vertex() { xz = VERTEX.xz; art = int(UV2.y+0.5); }
float strich(float u, float mitte, float halb) {
	float w = fwidth(u);
	// Schmaler als ein Bildpunkt: Deckung statt Breite, sonst flimmert die Linie in der Ferne.
	return smoothstep(-0.5,0.5,(halb-abs(u-mitte))/max(w,0.0001))*min(1.0,2.0*halb/max(w,0.0001));
}
void fragment() {
	float u = UV.x;
	float s = UV.y;
	float halb = UV2.x;
	float k1 = texture(korn,xz*0.61).r;
	float k2 = texture(korn,xz*0.043).r;
	float k3 = texture(korn,vec2(u*0.31,s*0.012)).r;
	vec3 c = vec3(0.104,0.103,0.106)*(0.74+0.36*k1)*(0.80+0.34*k2)*(0.88+0.22*k3);
	// Radspuren glatt und dunkel, Mittelnaht zwischen den Fertigerbahnen.
	float spur = halb>3.0 ? abs(abs(u)-halb*0.48) : abs(u);
	c *= 1.0-0.13*exp(-pow((spur-0.78)/0.27,2.0));
	float rau = 0.90-0.10*k1;
	bool einspurig = (art & 72)>0;
	bool autobahn = (art & 32)>0;
	float farbe = 0.0;
	float takt = fract(s/12.0)*12.0;
	float dash = (art & 4)>0 ? 1.0 : smoothstep(0.0,0.05+fwidth(s),takt)*(1.0-smoothstep(4.0,4.05+fwidth(s),takt));
	if (!einspurig) farbe = strich(u,0.0,0.06)*dash;
	float kurz = step(fract(s/4.5)*4.5,3.0);
	// Richtungsfahrbahn mit zwei Spuren, auf der Autobahn rechts daneben der Standstreifen.
	float lang = step(fract(s/18.0)*18.0,6.0);
	if ((art & 16)>0) farbe = strich(u,0.0,0.06)*lang;
	if (autobahn) {
		farbe = max(strich(u,-halb+4.25,0.075)*lang,strich(u,-halb+8.0,0.15)*((art & 2)>0 ? kurz : 1.0));
		farbe = max(farbe,strich(u,-halb+0.45,0.15));
	} else if ((art & 1024)>0) {
		farbe = 0.0;            // Stadtstraße ohne Markierung auf der Brücke
	} else if ((art & 64)==0) {
		farbe = max(farbe,strich(u,-halb+0.27,0.07)*((art & 1)>0 ? kurz : 1.0));
		farbe = max(farbe,strich(u,halb-0.27,0.07)*((art & 2)>0 ? kurz : 1.0));
	}
	farbe *= 0.72+0.38*k1;
	c = mix(c,vec3(0.63,0.63,0.60),clamp(farbe,0.0,1.0));
	// An Einmündungen der Stadt läuft der Asphalt bis auf die Nebenstraße hinunter.
	bool muendung = (art & 256)>0 && (art & (u<0.0 ? 1 : 2))>0;
	// Bankett: Schotterrasen, der nach außen in die Wiese übergeht.
	float aussen = abs(u)-halb;
	float rand = muendung ? 0.0 : smoothstep(-0.04,0.05,aussen+0.10*(k1-0.5));
	float gras = texture(wiese,xz*0.38).g;
	vec3 b = mix(vec3(0.205,0.182,0.142)*(0.62+0.62*k1),vec3(0.092,0.116,0.040)*(0.52+gras*1.95),
			smoothstep(0.05,0.62,aussen+0.45*(k2-0.5)));
	// Außen derselbe Grasrain wie in fuchstal.gdshader, damit am Dammfuß kein Streifen absetzt.
	float boden = clamp(0.70+texture(wiese,xz*0.0039).g*0.82+texture(korn,xz.yx*0.0058).r*0.26
			+texture(wiese,xz*0.021+textureLod(wiese,xz*0.0039,6.0).g*0.22).r*0.84,0.65,1.35);
	// Die Wiesen im Stadtgebiet sind dunkler als die Flur, dort bleibt es beim Schotterrasen.
	if ((art & 512)==0) b = mix(b,vec3(0.216,0.296,0.084)*(boden*0.86+texture(wiese,xz*0.37).g*0.46)*0.78,smoothstep(0.35,1.15,aussen+0.5*(k2-0.5)));
	c = mix(c,b,rand);
	ALBEDO = c*(1.0-0.30*naesse);
	ROUGHNESS = mix(rau,0.94,rand)-naesse*mix(0.52,0.14,rand);
	SPECULAR = 0.35;
}
"""
