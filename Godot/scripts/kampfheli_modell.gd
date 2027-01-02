extends RefCounted
## Eigenentwurf „Milan“. Meter, +X zur Nase, +Y nach oben, Räder auf Höhe null.
## Drei geteilte Netze. Für die Bewegung reichen die Drehpunkte aus Sonderfahrzeug.
const MUENDUNG := Vector3(3.28,0.49,0)
const NABE := Vector3(0.35,2.95,0)
const HECK := Vector3(-5.55,1.92,0.225)
const OLIV := Color("637058")
const SALBEI := Color("85907b")
const DUNKEL := Color("38453f")
const GUMMI := Color("242929")
const STAHL := Color("78817c")
const SILBER := Color("cbd1c5")
const OCKER := Color("ffb331")
const SCHACHT := Color("10181a")
const GLAS := Color("254554")
enum Stoff { LACK, METALL, SCHEIBE, LICHT }
static var _teile: Array[ArrayMesh] = []
var _gruppen := {}


func baue(rumpf: Node3D, rotor: Node3D, heck: Node3D, modelle: Array[Node3D]) -> void:
	if _teile.is_empty():
		_zelle()
		_kanzel()
		_leitwerk()
		_fahrwerk()
		_bug()
		for s: float in [-1.0,1.0]:
			_turbine(s)
			_traeger(s)
		_teile.append(_netz())
		_rotor()
		_teile.append(_netz())
		_heckrotor()
		_teile.append(_netz())
	rotor.position = NABE
	heck.position = HECK
	for i in 3:
		var teil := MeshInstance3D.new()
		teil.mesh = _teile[i]
		teil.name = ["Milan_Rumpf","Milan_Hauptrotor","Milan_Heckrotor"][i]
		var eltern: Node3D = [rumpf,rotor,heck][i]
		eltern.add_child(teil)
		modelle.append(teil)


func _netz() -> ArrayMesh:
	var netz := ArrayMesh.new()
	for stoff: int in _gruppen:
		var st: SurfaceTool = _gruppen[stoff]
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.62
		match stoff:
			Stoff.METALL:
				mat.metallic = 0.72
				mat.roughness = 0.32
			Stoff.SCHEIBE:
				mat.roughness = 0.075
				mat.metallic = 0.28
				mat.clearcoat_enabled = true
				mat.clearcoat = 0.8
			Stoff.LICHT:
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		st.set_material(mat)
		st.index()
		st.commit(netz)
	_gruppen.clear()
	return netz


func _st(ton: Color, stoff: int) -> SurfaceTool:
	if not _gruppen.has(stoff):
		var gruppe := SurfaceTool.new()
		gruppe.begin(Mesh.PRIMITIVE_TRIANGLES)
		_gruppen[stoff] = gruppe
	var st: SurfaceTool = _gruppen[stoff]
	st.set_color(ton.srgb_to_linear())
	return st


func _ecke(st: SurfaceTool, p: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.add_vertex(p)


func _dreieck(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, aussen: Vector3) -> void:
	var n := (b-a).cross(c-a).normalized()
	var drehen := n.dot(aussen)>0.0
	if not drehen: n = -n
	st.set_normal(n)
	st.add_vertex(a)
	st.add_vertex(c if drehen else b)
	st.add_vertex(b if drehen else c)


func _feld(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, aussen: Vector3) -> void:
	_dreieck(st,a,b,c,aussen)
	_dreieck(st,a,c,d,aussen)


## Geschlossenes Profil für Tragflächen, Leitwerk und Rotorblätter.
func _platte(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dicke: Vector3, ton: Color, stoff := Stoff.LACK) -> void:
	var st := _st(ton,stoff)
	var h := dicke*0.5
	var mitte := (a+b+c+d)*0.25
	_feld(st,a+h,b+h,c+h,d+h,h)
	_feld(st,a-h,b-h,c-h,d-h,-h)
	var ring := [a,b,c,d]
	for i in 4:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i+1)%4]
		_feld(st,p-h,q-h,q+h,p+h,(p+q)*0.5-mitte)


## Gedrehte Teile mit glatter Wand und scharf abgesetzten Stirnflächen.
func _rohr(a: Vector3, b: Vector3, r: float, ton: Color, stoff := Stoff.LACK, n := 10, ende := -1.0) -> void:
	var st := _st(ton,stoff)
	var achse := a.direction_to(b)
	var x := achse.cross(Vector3.UP if absf(achse.y)<0.95 else Vector3.RIGHT).normalized()
	var y := achse.cross(x)
	var r2 := r if ende<0 else ende
	var k := achse*((r-r2)/a.distance_to(b))
	var p := x
	for i in n:
		var w := TAU*(i+1)/n
		var q := x*cos(w)+y*sin(w)
		var np := (p+k).normalized()
		var nq := (q+k).normalized()
		_ecke(st,a+r*p,np)
		_ecke(st,b+r2*q,nq)
		_ecke(st,a+r*q,nq)
		_ecke(st,a+r*p,np)
		_ecke(st,b+r2*p,np)
		_ecke(st,b+r2*q,nq)
		_dreieck(st,a,a+r*p,a+r*q,-achse)
		_dreieck(st,b,b+r2*p,b+r2*q,achse)
		p = q


## Querschnitte mit eigener Höhe und Breite. Die Flanken tragen eine
## helle Schulter, die Unterseite ist gegen den Staub dunkel lackiert.
func _zelle() -> void:
	var schnitte: Array[Vector4] = [
		Vector4(-5.83,1.92,0.10,0.07), Vector4(-5.20,1.88,0.15,0.12),
		Vector4(-3.55,1.61,0.25,0.25), Vector4(-2.10,1.47,0.42,0.40),
		Vector4(-1.35,1.38,0.62,0.60), Vector4(-0.74,1.29,0.73,0.73),
		Vector4(0.18,1.23,0.77,0.73), Vector4(0.94,1.10,0.68,0.66),
		Vector4(1.90,1.04,0.56,0.59), Vector4(2.57,1.03,0.39,0.46),
		Vector4(2.99,1.00,0.235,0.27), Vector4(3.14,1.01,0.12,0.14)]
	var vorher := PackedVector3Array()
	for s in schnitte:
		var mitte := Vector3(s.x,s.y,0)
		var ring := PackedVector3Array()
		for i in 16:
			var w := TAU*i/16
			ring.append(mitte+Vector3(0,s.z*cos(w),s.w*sin(w)))
		for i in 16:
			var j := (i+1)%16
			if vorher.is_empty() or s==schnitte[-1]:
				_dreieck(_st(DUNKEL,Stoff.LACK),mitte,ring[i],ring[j],Vector3.LEFT if vorher.is_empty() else Vector3.RIGHT)
			if vorher.is_empty(): continue
			var seite := mini(i,15-i)
			var ton := DUNKEL if seite>=5 else (SALBEI if seite==2 else OLIV)
			_feld(_st(ton,Stoff.LACK),vorher[i],vorher[j],ring[j],ring[i],(ring[i]+ring[j])*0.5-mitte)
		vorher = ring
	# Getriebegehäuse, Rotormast und Taumelscheibe.
	_rohr(Vector3(0.03,1.71,0),Vector3(0.31,2.36,0),0.60,OLIV,Stoff.LACK,16,0.315)
	_rohr(Vector3(0.32,2.31,0),Vector3(0.35,2.58,0),0.32,DUNKEL,Stoff.LACK,16,0.22)
	_rohr(NABE-Vector3.UP*0.40,NABE,0.081,STAHL,Stoff.METALL)
	_rohr(NABE-Vector3.UP*0.33,NABE-Vector3.UP*0.25,0.215,STAHL,Stoff.METALL,16)
	for s: float in [-1.0,1.0]:
		_rohr(Vector3(-0.42,1.46,0.705*s),Vector3(1.77,1.30,0.56*s),0.038,DUNKEL)
		_rohr(Vector3(1.05,1.0,0.647*s),Vector3(1.39,0.98,0.63*s),0.026,STAHL,Stoff.METALL)
		_rohr(Vector3(0.99,0.73,0.57*s),Vector3(1.05,0.55,0.83*s),0.023,STAHL)
		_rohr(Vector3(1.05,0.55,0.83*s),Vector3(1.68,0.55,0.83*s),0.025,GUMMI)
		_rohr(Vector3(1.68,0.55,0.83*s),Vector3(1.66,0.78,0.53*s),0.023,STAHL)


func _kanzel() -> void:
	# Zwei gestufte, rundum gerahmte Hauben mit schmalem Dachsteg.
	var vorher := PackedVector3Array()
	for p: Vector4 in [Vector4(-0.42,1.47,2.11,0.56), Vector4(0.03,1.44,2.35,0.68),
			Vector4(0.73,1.37,2.32,0.65), Vector4(1.18,1.31,1.988,0.596),
			Vector4(1.91,1.26,1.943,0.54), Vector4(2.71,1.16,1.34,0.36)]:
		var strebe := PackedVector3Array()
		for s: float in [-1.0,-0.83,-0.55,0.55,0.83,1.0]:
			var h := 0.0 if absf(s)>0.95 else (0.82 if absf(s)>0.65 else 1.0)
			strebe.append(Vector3(p.x,lerpf(p.y,p.z,h),p.w*s))
		if vorher.is_empty() or p.x>2.6:
			var mitte := Vector3(p.x,(p.z+p.y)*0.5,0)
			var nach := Vector3.LEFT if vorher.is_empty() else Vector3.RIGHT
			for i in 6:
				_dreieck(_st(OLIV,Stoff.LACK),mitte,strebe[i],strebe[(i+1)%6],nach)
		for i in 5:
			_rohr(strebe[i],strebe[i+1],0.034,DUNKEL)
			if vorher.is_empty(): continue
			var rahmen := p.x<0.1 or (i==2 and (p.x<0.8 or (p.x>1.8 and p.x<2.0)))
			var st := _st(OLIV if rahmen else GLAS,Stoff.LACK if rahmen else Stoff.SCHEIBE)
			_feld(st,vorher[i],vorher[i+1],strebe[i+1],strebe[i],Vector3(0,1,i-2))
		if not vorher.is_empty():
			for i in [0,2,3,5]: _rohr(vorher[i],strebe[i],0.023,DUNKEL,Stoff.LACK,7)
		vorher = strebe


func _turbine(s: float) -> void:
	var a := Vector3(-1.61,1.85,s*0.57)
	var b := Vector3(0.13,1.91,s*0.58)
	_rohr(a,b,0.358,OLIV,Stoff.LACK,16,0.32)
	_rohr(b,b+Vector3.RIGHT*0.26,0.346,DUNKEL,Stoff.LACK,16,0.268)
	_rohr(b+Vector3.RIGHT*0.258,b+Vector3.RIGHT*0.266,0.226,SCHACHT,Stoff.LACK,16)
	_rohr(b+Vector3.RIGHT*0.263,b+Vector3.RIGHT*0.33,0.108,STAHL,Stoff.METALL,12,0.035)
	for i in 12:
		var w := i*TAU/12
		var steg := Vector3(0,cos(w),sin(w))
		_rohr(b+Vector3.RIGHT*0.27+steg*0.098,b+Vector3.RIGHT*0.27+steg*0.23,0.009,STAHL,Stoff.METALL,5)
	var aus := Vector3(-2.10,1.96,0.67*s)
	var richtung := a.direction_to(aus)
	_rohr(a,aus,0.329,STAHL,Stoff.METALL,16,0.242)
	_rohr(aus,aus+richtung*0.068,0.249,GUMMI,Stoff.LACK,16)
	_rohr(aus+richtung*0.068,aus+richtung*0.074,0.21,SCHACHT,Stoff.LACK,16)
	_rohr(aus+richtung*0.074,aus+richtung*0.116,0.075,STAHL,Stoff.METALL)
	for i in 7:
		var k := Vector3(-1.31+i*0.092,1.87,s*(0.924-i*0.0016))
		_rohr(k+Vector3(-0.035,-0.109,-0.006*s),k+Vector3(0.035,0.125,-0.016*s),0.025,GUMMI,Stoff.LACK,6)
	# Gelber Warnring auf der äußeren Triebwerksverkleidung.
	_rohr(a.lerp(b,0.81),a.lerp(b,0.857),0.332,OCKER,Stoff.LACK,16)


func _traeger(s: float) -> void:
	_platte(Vector3(0.38,1.41,s*0.57),Vector3(-0.89,1.41,s*0.57),
			Vector3(-0.86,1.33,s*1.98),Vector3(-0.29,1.33,s*1.98),Vector3.UP*0.12,OLIV)
	_platte(Vector3(-0.86,1.29,s*1.98),Vector3(-0.29,1.29,s*1.98),
			Vector3(-0.42,1.53,s*1.98),Vector3(-0.89,1.53,s*1.98),Vector3.BACK*0.041,DUNKEL)
	var lampe := Vector3(-0.59,1.448,s*1.98)
	_rohr(lampe,lampe+Vector3.BACK*s*0.038,0.056,Color("65ffa1") if s>0 else Color("ff5348"),Stoff.LICHT)
	# Geschlossene Gondel mit Aufhängung, Stirnplatte und sechs Vertiefungen.
	var vorn := Vector3(0.42,0.988,s*1.51)
	var hinten := Vector3(-1.23,0.988,s*1.51)
	for x: float in [-0.62,-0.25]:
		_rohr(Vector3(x,1.14,s*1.51),Vector3(x,1.34,s*1.51),0.079,GUMMI)
	_rohr(hinten,vorn,0.218,DUNKEL,Stoff.LACK,16)
	_rohr(hinten,hinten-Vector3.RIGHT*0.15,0.218,GUMMI,Stoff.LACK,16,0.156)
	_rohr(vorn-Vector3.RIGHT*0.14,vorn-Vector3.RIGHT*0.087,0.223,OCKER,Stoff.LACK,16)
	_rohr(vorn,vorn+Vector3.RIGHT*0.09,0.22,STAHL,Stoff.METALL,16,0.198)
	for i in 6:
		var w := TAU*i/6.0
		var punkt := vorn+Vector3(0.09,0.121*cos(w),0.121*sin(w))
		_rohr(punkt,punkt+Vector3.RIGHT*0.008,0.048,SCHACHT,Stoff.LACK,8)


func _leitwerk() -> void:
	_platte(Vector3(-5.96,1.01,0),Vector3(-5.26,1.67,0),
			Vector3(-5.69,3.19,0),Vector3(-6.14,3.21,0),Vector3.BACK*0.135,OLIV)
	_platte(Vector3(-6.145,2.95,0),Vector3(-5.61,2.95,0),
			Vector3(-5.658,3.10,0),Vector3(-6.149,3.10,0),Vector3.BACK*0.144,OCKER)
	_rohr(Vector3(-5.90,3.19,0),Vector3(-5.90,3.26,0),0.063,Color("ff4a39"),Stoff.LICHT)
	_rohr(Vector3(-5.65,1.92,-0.13),HECK,0.127,STAHL,Stoff.METALL)
	for s: float in [-1.0,1.0]:
		_platte(Vector3(-3.92,1.82,0),Vector3(-4.64,1.82,0),
				Vector3(-4.74,1.90,1.21*s),Vector3(-4.31,1.90,1.21*s),Vector3.UP*0.07,OLIV)
		_platte(Vector3(-4.31,1.75,1.21*s),Vector3(-4.72,1.75,1.21*s),
				Vector3(-4.85,2.13,1.21*s),Vector3(-4.48,2.13,1.21*s),Vector3.BACK*0.043,DUNKEL)
	for t: float in [0.26,0.38]:
		var a := Vector3(-3.55,1.61,0).lerp(Vector3(-5.20,1.88,0),t)
		_rohr(a,a+Vector3(-0.089,0.015,0),0.255-t*0.11,OCKER,Stoff.LACK,16)
	_rohr(Vector3(-2.74,1.76,0),Vector3(-3.06,2.36,0),0.029,DUNKEL,Stoff.LACK,7,0.011)


func _rad(mitte: Vector3, r: float) -> void:
	var z := Vector3.BACK*r
	_rohr(mitte-z*0.285,mitte+z*0.285,r,GUMMI,Stoff.LACK,18)
	for s: float in [-1.0,1.0]:
		_rohr(mitte+z*s*0.27,mitte+z*s*0.365,r*0.54,STAHL,Stoff.METALL,12)
		_rohr(mitte+z*s*0.35,mitte+z*s*0.45,r*0.23,DUNKEL)


func _fahrwerk() -> void:
	for s: float in [-1.0,1.0]:
		var achse := Vector3(0.36,0.246,1.03*s)
		_rad(achse,0.246)
		var feder := Vector3(0.41,0.68,s*0.799)
		_rohr(Vector3(0.49,1.01,s*0.581),feder,0.082,DUNKEL)
		_rohr(feder,achse,0.054,SILBER,Stoff.METALL)
		_rohr(Vector3(-0.54,0.77,s*0.441),achse,0.047,DUNKEL)
		_rohr(Vector3(-0.16,0.58,s*0.68),feder,0.025,STAHL,Stoff.METALL)
	var hinten := Vector3(-3.64,0.161,0)
	_rad(hinten,0.161)
	_rohr(Vector3(-2.58,1.18,0),hinten,0.059,DUNKEL)
	_rohr(Vector3(-3.24,1.41,0),hinten,0.042,STAHL,Stoff.METALL)


func _bug() -> void:
	# Beweglich wirkende Kinnlafette und getrennte, verspiegelte Optik.
	_rohr(Vector3(1.86,0.67,0),Vector3(1.86,0.43,0),0.21,DUNKEL,Stoff.LACK,14,0.14)
	_rohr(Vector3(1.92,0.49,0),MUENDUNG,0.044,STAHL,Stoff.METALL)
	_rohr(Vector3(1.99,0.49,0),Vector3(2.42,0.49,0),0.089,GUMMI)
	_rohr(MUENDUNG-Vector3.RIGHT*0.19,MUENDUNG,0.069,GUMMI)
	_rohr(MUENDUNG,MUENDUNG+Vector3.RIGHT*0.003,0.036,SCHACHT)
	_rohr(Vector3(2.85,0.93,0),Vector3(3.13,0.93,0),0.231,DUNKEL,Stoff.LACK,16,0.161)
	for s: float in [-1.0,1.0]:
		var linse := Vector3(3.12,0.93,0.077*s)
		_rohr(linse,linse+Vector3.RIGHT*0.032,0.069,GUMMI)
		_rohr(linse+Vector3.RIGHT*0.032,linse+Vector3.RIGHT*0.041,0.056,Color("305679") if s>0 else Color("83bcc0"),Stoff.SCHEIBE)
	_rohr(Vector3(2.51,0.852,0.255),Vector3(2.83,0.822,0.262),0.075,Color("ffeabb"),Stoff.LICHT)


func _rotor() -> void:
	_rohr(Vector3.DOWN*0.15,Vector3.UP*0.132,0.207,STAHL,Stoff.METALL,16)
	_rohr(Vector3.UP*0.13,Vector3.UP*0.215,0.179,DUNKEL,Stoff.LACK,16,0.098)
	for i in 4:
		var x := Vector3.RIGHT.rotated(Vector3.UP,PI*0.5*i)
		var z := x.cross(Vector3.UP)
		_rohr(x*0.15,x*0.55,0.074,STAHL,Stoff.METALL)
		_rohr(x*0.165-Vector3.UP*0.26,x*0.41+z*0.053,0.022,SILBER,Stoff.METALL,7)
		var alt := x*0.477
		var kante := z*0.082+Vector3.UP*0.028
		for p: Vector4 in [Vector4(0.8,0.152,0,0.022),Vector4(3.83,0.139,-0.03,0.013),
				Vector4(4.79,0.129,-0.06,0.009),Vector4(5.1,0.09,-0.16,0.006)]:
			var neu := x*p.x+z*p.z-Vector3.UP*(p.x*p.x*0.002)
			var rand := z*p.y+Vector3.UP*p.w
			_platte(alt+kante,neu+rand,neu-rand,alt-kante,Vector3.UP*0.023,OCKER if p.x>5.0 else GUMMI)
			alt = neu
			kante = rand


func _heckrotor() -> void:
	_rohr(Vector3.FORWARD*0.05,Vector3.BACK*0.087,0.102,STAHL,Stoff.METALL)
	for i in 4:
		var x := Vector3.RIGHT.rotated(Vector3.BACK,PI*0.5*i)
		var y := Vector3.BACK.cross(x)
		for p: Vector2 in [Vector2(0.084,0.58),Vector2(0.58,0.68),Vector2(0.68,0.735)]:
			var ton := GUMMI if p.y<0.6 else (SILBER if p.y<0.7 else OCKER)
			var kante := y*0.053+Vector3.BACK*0.022
			_platte(x*p.x+kante,x*p.y+kante,x*p.y-kante,x*p.x-kante,Vector3.BACK*0.022,ton)
