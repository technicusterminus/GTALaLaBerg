extends Node3D
## Riedl 26. Alle Maße beziehen sich auf die Mitte zwischen den Achsen.
## Die Bleche und Zierteile werden nach Material in einem Netz zusammengefasst.

const FARBEN := {
	"lack":"235568", "kante":"2e6071", "schweller":"1a3945",
	"glas":"183141", "gummi":"151a20", "tief":"0c1015", "reifen":"212327",
	"alu":"bbc3c2", "stahl":"63727b", "felge":"a5aaab", "dunkel":"323b43",
	"rot":"8e0b17", "licht":"cc1d24", "bremse":"b51a25", "orange":"d87824",
	"rueck":"c5c6b6", "weiss":"f1efe0", "blau":"214984", "vorn":"ffe4ad"
}

var _stoffe := {}
var _netz := {}
var _radnetz: ArrayMesh
var _stop := false
var _zurueck := false

func _materialien() -> void:
	if not _stoffe.is_empty(): return
	for name_farbe in FARBEN:
		var stoff := StandardMaterial3D.new()
		stoff.albedo_color = Color(FARBEN[name_farbe])
		stoff.roughness = 0.58
		match name_farbe:
			"lack", "kante", "schweller":
				stoff.metallic = 0.36
				stoff.roughness = 0.24
			"glas":
				stoff.roughness = 0.13
				stoff.metallic = 0.58
			"alu", "stahl", "felge":
				stoff.metallic = 0.63
				stoff.roughness = 0.31
			"licht", "bremse", "rueck", "vorn", "rot", "orange":
				stoff.roughness = 0.21
				stoff.emission_enabled = true
				stoff.emission = stoff.albedo_color
				stoff.emission_energy_multiplier = 0.16
		_stoffe[name_farbe] = stoff
	_stoffe["licht"].emission_energy_multiplier = 1.65
	_stoffe["vorn"].emission_energy_multiplier = 1.42
	_stoffe["bremse"].emission = Color("ff2422")
	_stoffe["rueck"].emission = Color("fff3d4")

func licht(bremse: bool, rueckwaerts: bool) -> void:
	_materialien()
	if _stop != bremse:
		_stop = bremse
		_stoffe["bremse"].emission_energy_multiplier = 4.5 if _stop else 0.16
	if _zurueck != rueckwaerts:
		_zurueck = rueckwaerts
		_stoffe["rueck"].emission_energy_multiplier = 3.0 if _zurueck else 0.16

func _bereit(f: String) -> SurfaceTool:
	if not _netz.has(f):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(_stoffe[f])
		_netz[f] = st
	return _netz[f]

func _fertig() -> ArrayMesh:
	var m := ArrayMesh.new()
	for st: SurfaceTool in _netz.values():
		st.generate_normals()
		st.index()
		st.commit(m)
	_netz.clear()
	return m

func _viereck(f: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, weich: bool = false) -> void:
	var st := _bereit(f)
	var normal := (c-a).cross(d-b)
	if normal.dot(n) < 0:
		normal = -normal
		var tmp := b
		b = d
		d = tmp
	if normal.length_squared() < 0.000000000001: return
	st.set_normal(normal.normalized())
	st.set_smooth_group(0 if weich else -1)
	# Der Ausschnitt über dem Rad lässt einzelne Blechstreifen in einer Spitze enden.
	if (d-a).cross(c-a).length_squared() > 0.00000000000001:
		st.add_vertex(a)
		st.add_vertex(d)
		st.add_vertex(c)
	if (c-a).cross(b-a).length_squared() > 0.00000000000001:
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)

func _quader(f: String, ort: Vector3, mass: Vector3, basis := Basis.IDENTITY) -> void:
	var h := mass * 0.5
	for i in 3:
		var u: Vector3 = basis[(i+1)%3] * h[(i+1)%3]
		var v: Vector3 = basis[(i+2)%3] * h[(i+2)%3]
		for s: float in [-1,1]:
			var n: Vector3 = basis[i] * s
			var p := ort + n * h[i]
			_viereck(f,p-u-v,p+u-v,p+u+v,p-u+v,n)

func _stab(f: String, a: Vector3, b: Vector3, dicke: float, tiefe := 0.0) -> void:
	var e := (b-a).normalized()
	var y := (Vector3.UP if absf(e.y)<0.95 else Vector3.RIGHT).cross(e).normalized()
	_quader(f,(a+b)*0.5,Vector3(dicke,tiefe if tiefe>0.0 else dicke,a.distance_to(b)),Basis(y.cross(e),y,e))

func _schrift(text: String, p: Vector3, hoehe: float, vorn := false, farbe := Color("111923")) -> void:
	var s := Label3D.new()
	s.text = text
	s.font_size = 100
	s.pixel_size = hoehe / 100.0
	s.outline_size = 0
	s.modulate = farbe
	s.position = p
	s.rotation.y = PI if vorn else 0.0
	s.double_sided = false
	s.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	add_child(s)

func _breite(z: float) -> float:
	var a := clampf((absf(z)-2.08)/0.26,0,1)
	return 0.921 - 0.012 * pow(z/2.34,2) - 0.094*a*a

func _deck(z: float) -> float:
	return 0.625 + z*0.017 - 0.075 * smoothstep(1.35,2.4,-z) - 0.024 * smoothstep(2.15,2.38,z)

func _bogen(z: float) -> float:
	var d := absf(absf(z)-1.405)
	if d>=0.438: return -0.162
	if d>=0.428: return -0.162*(d-0.428)/0.01
	return sqrt(maxf(0,0.428*0.428-d*d))

func _schnitt(z: float, s: float) -> Array[Vector3]:
	var b := _breite(z)
	var y := _bogen(z)
	var h := _deck(z)
	var punkte: Array[Vector3] = []
	for v: Vector2 in [Vector2(-0.049,-0.162),Vector2(-0.026,-0.114),Vector2(-0.006,0.05),Vector2(0,0.286),Vector2(-0.017,0.318),Vector2(-0.004,0.357),Vector2(-0.007,h-0.111),Vector2(-0.025,h-0.060),Vector2(-0.067,h-0.017),Vector2(-0.135,h)]:
		var einzug := v.x
		if y > v.y:
			einzug = -0.006
		punkte.append(Vector3(s*(b+einzug),maxf(y,v.y),z))
	punkte.append(Vector3(0.55*s,h+0.013,z))
	punkte.append(Vector3(0,h+0.025,z))
	return punkte

func _bleche() -> void:
	var reihen: Array[float] = [-2.34,-2.31,-2.26,-2.18,-2.08,-1.98,-0.86,-0.5,0.0,0.62,0.86,1.98,2.08,2.18,2.26,2.31,2.34]
	for achse: float in [-1.405,1.405]:
		reihen.append(achse-0.438)
		reihen.append(achse+0.438)
		for j in 29: reihen.append(achse-0.428*cos(PI*j/28))
	reihen.sort()
	for s: float in [-1,1]:
		var a := _schnitt(reihen[0],s)
		var seite := Vector3.RIGHT*s
		for i in range(1,reihen.size()):
			var b := _schnitt(reihen[i],s)
			for k in range(a.size()-1):
				var normal := seite if k<6 else Vector3.UP
				if a[k].y==a[k+1].y and b[k].y==b[k+1].y: continue
				_viereck("schweller" if k==0 else "lack", a[k],a[k+1],b[k+1],b[k],normal,true)
			var hinten := Vector3(s*0.55,a[0].y,a[0].z)
			var vorne := Vector3(s*0.55,b[0].y,b[0].z)
			_viereck("tief",a[0],hinten,vorne,b[0],Vector3.DOWN)
			if a[0].y > -0.16 or b[0].y > -0.16:
				_viereck("tief",hinten,vorne,Vector3(vorne.x,-0.17,vorne.z),Vector3(hinten.x,-0.17,hinten.z),seite)
			a=b
		for achse: float in [-1.405,1.405]:
			for i in 28:
				var p := Vector3(0.922*s,0,achse)
				var u := Vector3(0,sin(PI*i/28),cos(PI*i/28))
				var v := Vector3(0,sin(PI*(i+1)/28),cos(PI*(i+1)/28))
				_viereck("kante",p+u*0.428,p+u*0.454,p+v*0.454,p+v*0.428,seite)
				_viereck("gummi",p+u*0.428,p+v*0.428,p+v*0.428-seite*0.06,p+u*0.428-seite*0.06,-u)
		# Die Fugen der Kofferraumklappe und der Motorhaube folgen der Blechwölbung.
		for ende: float in [-1,1]:
			var anfang := -1.32 if ende < 0 else 1.46
			var zuletzt := Vector3.ZERO
			for i in 14:
				var station := lerpf(anfang,2.34*ende,i/13.0)
				var profil := _schnitt(station,s)
				var punkt := profil[9].lerp(profil[10],0.27)+Vector3.UP*0.002
				if i>0: _stab("schweller",zuletzt,punkt,0.008)
				zuletzt = punkt
		for z: float in [-2.34,2.34]:
			var rand := _schnitt(z,s)
			for k in range(rand.size()-1):
				var p := rand[k]
				var q := rand[k+1]
				_viereck("lack",p,q,Vector3(0,q.y,z),Vector3(0,p.y,z),Vector3.BACK*z)
	_quader("tief",Vector3(0,-0.105,0),Vector3(1.11,0.12,4.52))

func _scheibe(s: float, u: float, t: float) -> Vector3:
	var z := lerpf(s*1.35+0.072,s*0.68+0.12,t)
	return Vector3(u*lerpf(0.806,0.666,t),lerpf(_deck(z)+0.01,1.016,t)+0.037*(1-u*u), z+s*(0.059*(1-u*u)+0.036*sin(PI*t)))

func _kabine() -> void:
	for s: float in [-1,1]:
		var n := Vector3.BACK*s
		for i in 16:
			var u := i/8.0-1.0
			var v := u+0.125
			for j in 6:
				var t := j/6.0
				var t2 := (j+1)/6.0
				_viereck("glas",_scheibe(s,u,t),_scheibe(s,v,t),_scheibe(s,v,t2),_scheibe(s,u,t2),n,true)
			_stab("gummi",_scheibe(s,u,0),_scheibe(s,v,0),0.032)
			_stab("lack",_scheibe(s,u,1),_scheibe(s,v,1),0.044)
			for j in 8:
				var a := j/8.0
				var b := a+0.125
				var p := _scheibe(s,u,1)
				var q := _scheibe(s,v,1)
				var r := Vector3(p.x,p.y+0.035,0.12)
				var h := Vector3(q.x,q.y+0.035,0.12)
				_viereck("lack",p.lerp(r,a),q.lerp(h,a),q.lerp(h,b),p.lerp(r,b),Vector3.UP,true)
		var a := _scheibe(-1,s,0)
		var b := _scheibe(1,s,0)
		var c := _scheibe(1,s,1)
		var d := _scheibe(-1,s,1)
		_viereck("glas",a,b,c,d,Vector3.RIGHT*s)
		_stab("lack",a,d,0.064)
		_stab("gummi",a,b,0.047)
		_stab("alu",a+Vector3.RIGHT*s*0.026,b+Vector3.RIGHT*s*0.026,0.012)
		_stab("lack",d,d.lerp(c,0.5)+Vector3.UP*0.035,0.066)
		_stab("lack",d.lerp(c,0.5)+Vector3.UP*0.035,c,0.066)
		_stab("dunkel",a.lerp(b,0.51),d.lerp(c,0.48),0.092,0.072)
		_viereck("lack",b+Vector3.RIGHT*s*0.01,b.lerp(a,0.113)+Vector3.RIGHT*s*0.01,c.lerp(d,0.072)+Vector3.RIGHT*s*0.01,c+Vector3.RIGHT*s*0.01,Vector3.RIGHT*s)
		_stab("lack",c,b,0.087)
		_stab("gummi",a.lerp(b,0.814),d.lerp(c,0.878),0.031)
		_stab("gummi",a.lerp(b,0.14),Vector3(s*0.984,0.726,-0.88),0.062)
		_quader("lack",Vector3(s*1.002,0.751,-0.89),Vector3(0.209,0.112,0.146),Basis(Vector3.UP,s*0.20))
		_quader("stahl",Vector3(s*1.01,0.751,-0.813),Vector3(0.176,0.082,0.013),Basis(Vector3.UP,s*0.20))
		_quader("gummi",Vector3(s*0.921,0.244,0),Vector3(0.028,0.066,1.994))
		_quader("stahl",Vector3(s*0.937,0.264,0),Vector3(0.006,0.009,1.994))
		for z: float in [-0.937,0.07,0.959]:
			_stab("dunkel",Vector3(s*0.922,-0.036,z),Vector3(s*0.923,0.50,z),0.007)
			_stab("dunkel",Vector3(s*0.923,0.50,z),Vector3(s*0.814,_deck(z),z),0.008)
		for z: float in [-0.108,0.79]:
			_quader("gummi",Vector3(s*0.918,0.463,z),Vector3(0.022,0.049,0.162))
			_quader("alu",Vector3(s*0.933,0.477,z),Vector3(0.017,0.016,0.15))
	_stab("gummi",_scheibe(-1,-0.68,0.07),_scheibe(-1,0.034,0.12),0.019)
	_stab("gummi",_scheibe(-1,0.08,0.075),_scheibe(-1,0.762,0.12),0.019)
	for i in 8:
		var t := 0.18+i*0.083
		for j in 8:
			var u := (j-4)*0.22
			_stab("stahl",_scheibe(1,u,t)+Vector3.BACK*0.006,_scheibe(1,u+0.22,t)+Vector3.BACK*0.006,0.0025)
	_quader("bremse",Vector3(0,0.751,1.413),Vector3(0.366,0.039,0.045))

func _enden() -> void:
	for s: float in [-1,1]:
		var p := Vector3(0,0.0,2.34*s)
		_quader("gummi",p+Vector3(0,0.098,0),Vector3(1.717,0.148,0.097))
		_quader("lack",p+Vector3(0,-0.051,0),Vector3(1.679,0.140,0.062))
		_quader("stahl",p+Vector3(0,0.151,s*0.049),Vector3(1.656,0.013,0.003))
		for t: float in [-1,1]:
			var e := Vector3(t*0.893,0.098,2.216*s)
			_quader("gummi",e,Vector3(0.101,0.143,0.31),Basis(Vector3.UP,-s*t*0.343))
			_quader("lack",e+Vector3.DOWN*0.134,Vector3(0.084,0.14,0.313),Basis(Vector3.UP,-s*t*0.343))
		var tafel := p+Vector3(0,0.276,s*0.029)
		_quader("gummi",tafel,Vector3(0.576,0.156,0.04))
		_quader("weiss",tafel+Vector3.BACK*s*0.025,Vector3(0.536,0.123,0.012))
		_quader("blau",tafel+Vector3(-s*0.244,0,s*0.033),Vector3(0.043,0.121,0.006))
		_schrift("LL · R 26",tafel+Vector3(s*0.023,0,s*0.036),0.103,s<0)
	_quader("tief",Vector3(0,0.466,2.343),Vector3(1.612,0.184,0.021))
	_quader("rot",Vector3(0,0.463,2.358),Vector3(1.568,0.15,0.015))
	_quader("licht",Vector3(0,0.403,2.368),Vector3(1.55,0.022,0.009))
	_quader("alu",Vector3(0,0.574,2.345),Vector3(1.562,0.014,0.016))
	_quader("gummi",Vector3(0,0.465,2.37),Vector3(0.289,0.071,0.013))
	_schrift("R I E D L",Vector3(0,0.465,2.379),0.059,false,Color("dce1dc"))
	_schrift("26",Vector3(0.617,0.294,2.347),0.074,false,Color("e2e1cf"))
	_quader("stahl",Vector3(-0.614,-0.132,2.331),Vector3(0.135,0.069,0.11))
	_quader("tief",Vector3(-0.614,-0.135,2.389),Vector3(0.118,0.046,0.005))
	for s: float in [-1,1]:
		_quader("bremse",Vector3(s*0.509,0.477,2.37),Vector3(0.304,0.098,0.019))
		_quader("orange",Vector3(s*0.726,0.488,2.37),Vector3(0.108,0.092,0.018))
		_quader("rueck",Vector3(s*0.304,0.481,2.37),Vector3(0.088,0.076,0.02))
		for y: float in [0.451,0.485,0.516]:
			_quader("rot",Vector3(s*0.51,y,2.381),Vector3(0.308,0.005,0.003))
		_quader("rot",Vector3(s*0.842,0.464,2.276),Vector3(0.057,0.13,0.177),Basis(Vector3.UP,-s*0.533))
		_quader("gummi",Vector3(s*0.573,0.405,-2.342),Vector3(0.463,0.159,0.04))
		_quader("vorn",Vector3(s*0.535,0.408,-2.366),Vector3(0.354,0.121,0.026))
		_quader("orange",Vector3(s*0.755,0.408,-2.366),Vector3(0.07,0.121,0.025))
		_quader("stahl",Vector3(s*0.552,0.408,-2.381),Vector3(0.012,0.12,0.006))
		_stab("kante",Vector3(s*0.593,0.54,-2.283),Vector3(s*0.708,0.609,-1.30),0.014)
	_quader("alu",Vector3(0,0.43,-2.346),Vector3(0.659,0.149,0.04))
	_quader("tief",Vector3(0,0.43,-2.365),Vector3(0.628,0.128,0.02))
	for i in 15:
		_quader("stahl",Vector3((i-7)*0.041,0.43,-2.379),Vector3(0.011,0.119,0.009))
	_quader("alu",Vector3(0,0.435,-2.384),Vector3(0.061,0.061,0.012),Basis(Vector3.BACK,PI/4))
	_quader("tief",Vector3(0,-0.058,-2.372),Vector3(0.862,0.071,0.011))

func _rund(f: String, x: float, r: float, x2: float, r2: float) -> void:
	for i in 40:
		var a := Vector3(0,cos(i*TAU/40),sin(i*TAU/40))
		var b := Vector3(0,cos((i+1)*TAU/40),sin((i+1)*TAU/40))
		var n := Vector3.RIGHT*(r-r2)+(a+b)*0.5*(x2-x)
		_viereck(f,Vector3.RIGHT*x+a*r,Vector3.RIGHT*x+b*r,Vector3.RIGHT*x2+b*r2,Vector3.RIGHT*x2+a*r2,n,true)

func rad(seite: int) -> Node3D:
	_materialien()
	if not _radnetz:
		_rund("reifen",-0.106,0.189,-0.117,0.294)
		_rund("reifen",-0.117,0.294,-0.095,0.333)
		_rund("gummi",-0.095,0.333,0.095,0.333)
		for j in 4:
			_rund("reifen",-0.095+j*0.049,0.34,-0.053+j*0.049,0.34)
		_rund("reifen",0.095,0.333,0.117,0.294)
		_rund("reifen",0.117,0.294,0.117,0.242)
		_rund("gummi",0.117,0.242,0.117,0.216)
		_rund("alu",0.118,0.216,0.118,0.196)
		_rund("stahl",0.118,0.196,0.071,0.186)
		_rund("dunkel",0.071,0.186,0.071,0.001)
		_rund("felge",0.108,0.082,0.108,0.001)
		_rund("alu",0.111,0.039,0.111,0.001)
		for i in 10:
			var b := Basis(Vector3.RIGHT,TAU*i/10)
			_quader("felge",b*Vector3(0.094,0.137,0),Vector3(0.032,0.13,0.042),b)
			if i%2==0:
				_quader("dunkel",b*Vector3(0.11,0.061,0),Vector3(0.007,0.016,0.016),b)
		_radnetz = _fertig()
	var r := MeshInstance3D.new()
	r.mesh = _radnetz
	if seite<0: r.rotation.y = PI
	return r

func _ready() -> void:
	_materialien()
	_bleche()
	_kabine()
	_enden()
	var karosse := MeshInstance3D.new()
	karosse.name = "Riedl26"
	karosse.mesh = _fertig()
	add_child(karosse)
