extends RefCounted
## Länge 59,8 m, größte Breite 11,88 m. Bug in +X.
const BAU := preload("res://scripts/flugmodell.gd")
const ACHSE := 9.40
const TUER := 0.0
const SPANTEN := [
	Vector2(-29.9,0.055),Vector2(-29.2,0.55),Vector2(-26,1.56),
	Vector2(-23,2.50),Vector2(-20,3.38),Vector2(-17,4.14),
	Vector2(-14,4.79),Vector2(-11,5.25),Vector2(-8,5.57),
	Vector2(-5,5.76),Vector2(-2,5.84),Vector2(1,5.84),
	Vector2(4,5.84),Vector2(7,5.84),Vector2(10,5.80),
	Vector2(13,5.70),Vector2(16,5.54),Vector2(19,5.25),
	Vector2(22,4.86),Vector2(25,4.17),Vector2(27,3.36),
	Vector2(28.6,2.24),Vector2(29.46,1.24),Vector2(29.80,0.50),Vector2(29.9,0.04)]
const SEGEL := Color("#ccd2d0")
const ZINN := Color("#87979f")
const NACHT := Color("#173849")
const KUPFER := Color("#ce893d")
const LACK := Color("#e8ddc1")
const NUSS := Color("#77482c")
const GLAS := Color(0.17,0.40,0.52,0.64)
var _bau := BAU.new()


func montiere(schiff: Node3D,links: Node3D,rechts: Node3D) -> void:
	for netz: SurfaceTool in [_bau._haut,_bau._glas,_bau._schraube]:
		netz.begin(Mesh.PRIMITIVE_TRIANGLES)
		netz.set_smooth_group(0)
	_bau._netz = _bau._haut
	_huelle()
	_gondel()
	for s: float in [-1,1]:
		_kennung(s)
		_flossen(s,false)
		_flossen(s,true)
		_motor(s)
	_bau._abschluss(schiff,_bau._haut,"Silberhaut",0.48,0.33)
	_bau._abschluss(schiff,_bau._glas,"Panoramascheiben",0.12,0.15,true)
	_bau._netz = _bau._schraube
	for i in 3:
		var richtung := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/3.0)
		_bau._stab(richtung*0.05,richtung*0.90,0.068,NUSS,0.12)
		_bau._stab(richtung*0.90,richtung*1.14,0.12,KUPFER,0.077)
		_bau._stab(richtung*1.14,richtung*1.19,0.077,LACK,0.002)
	var schraube := _bau._abschluss(links,_bau._schraube,"Holzpropeller",0.4,0.12)
	rechts.add_child(schraube.duplicate())
	links.position = Vector3(-7.04,3.80,-3.65)
	rechts.position = Vector3(-7.04,3.80,3.65)


static func punkt(spant: Vector2,w: float) -> Vector3:
	return Vector3(spant.x,ACHSE+spant.y*sin(w),spant.y*cos(w))


func _huelle() -> void:
	for i in range(1,SPANTEN.size()):
		var a: Vector2 = SPANTEN[i-1]
		var b: Vector2 = SPANTEN[i]
		for k in 64:
			var u := TAU*k/64.0
			var v := TAU*((k+1)%64)/64.0
			var mitte := u+PI/64.0
			var n := Vector3(0,sin(mitte),cos(mitte))
			var farbe := SEGEL.darkened(0.018*(i%2)+0.021*(k%2))
			if n.y < -0.37: farbe = ZINN
			if n.y < -0.32 and n.y > -0.54: farbe = NACHT
			if (n.y < -0.28 and n.y > -0.37) or i in [3,20]: farbe = KUPFER
			if i in [1,2,4,21,22,23,24]: farbe = NACHT
			if i==24: farbe = KUPFER
			var au := punkt(a,u)
			var av := punkt(a,v)
			var bu := punkt(b,u)
			var bv := punkt(b,v)
			_bau._feld(au,av,bv,bu,n,farbe)
			if k%4==0 and i>1 and i<24:
				_bau._stab(au,bu,0.018,ZINN,0.018,5)
			if i in [3,7,10,13,16,19,21]:
				_bau._stab(bu,bv,0.019,ZINN,0.019,5)
	_bau._stab(Vector3(29.76,ACHSE,0),Vector3(29.93,ACHSE,0),0.38,KUPFER,0.003,20)
	_bau._stab(Vector3(-29.82,ACHSE,0),Vector3(-29.96,ACHSE,0),0.15,ZINN,0.003,12)


## Das Monogramm folgt der Krümmung der Außenhaut auf beiden Seiten.
func _schriftpunkt(p: Vector2,s: float) -> Vector3:
	var w := p.y/5.84
	return Vector3(2.5+p.x*s,ACHSE+5.885*sin(w),s*5.885*cos(w))


func _strich(a: Vector2,b: Vector2,s: float) -> void:
	var quer := a.direction_to(b).orthogonal()*0.22
	var n := maxi(1,ceili(absf(a.y-b.y)*3.0))
	for i in n:
		var p := a.lerp(b,float(i)/n)
		var q := a.lerp(b,float(i+1)/n)
		_bau._feld(_schriftpunkt(p+quer,s),_schriftpunkt(q+quer,s),
				_schriftpunkt(q-quer,s),_schriftpunkt(p-quer,s),Vector3.BACK*s,NACHT)


func _kennung(s: float) -> void:
	for x: float in [-3.23,-0.94,1.35]:
		_strich(Vector2(x,-1.25),Vector2(x,1.58),s)
		if x<1.0: _strich(Vector2(x-0.22,-1.10),Vector2(x+1.57,-1.10),s)
	for y: float in [-1.10,0.13,1.36]:
		_strich(Vector2(1.34,y),Vector2(2.48,y),s)
	for y: float in [-0.485,0.745]:
		for i in 10:
			var a := PI*i/10.0-PI/2
			var b := a+PI/10
			var o := Vector2(2.43,y)
			_strich(o+Vector2.from_angle(a)*0.626,o+Vector2.from_angle(b)*0.626,s)


func _flossen(s: float,senkrecht: bool) -> void:
	var mitte := Vector3(0,ACHSE,0)
	var draussen := (Vector3.UP if senkrecht else Vector3.BACK)*s
	var v := Vector3.BACK if senkrecht else Vector3.UP
	var span := 7.72 if senkrecht else 5.94
	# Vorderkante, Hinterkante und Stärke an Wurzel, Zierband und Randbogen.
	var profile := [Vector4(0.70,-16.3,-29.12,0.23),Vector4(span*0.75,-22.3,-28.87,0.14),
		Vector4(span*0.8,-22.75,-28.84,0.13),Vector4(span*0.95,-24.25,-28.74,0.08),
		Vector4(span,-24.94,-28.44,0.035)]
	for i in range(1,profile.size()):
		var a: Vector4 = profile[i-1]
		var b: Vector4 = profile[i]
		var p := mitte+draussen*a.x
		var q := mitte+draussen*b.x
		var farbe := SEGEL if i==1 else (KUPFER if i==2 else NACHT)
		for seite: float in [-1,1]:
			var n := v*seite
			_bau._feld(p+Vector3.RIGHT*a.y+n*a.w,q+Vector3.RIGHT*b.y+n*b.w,
					q+Vector3.RIGHT*b.z+n*b.w,p+Vector3.RIGHT*a.z+n*a.w,n,farbe)
			_bau._stab(p+Vector3.RIGHT*(a.z+1.2)+n*a.w,q+Vector3.RIGHT*(b.z+1.2)+n*b.w,0.018,ZINN)
			var r := p+Vector3.RIGHT*(a.y if seite>0 else a.z)
			var t := q+Vector3.RIGHT*(b.y if seite>0 else b.z)
			_bau._feld(r+v*a.w,r-v*a.w,t-v*b.w,t+v*b.w,Vector3.RIGHT*seite,farbe)
		if i==profile.size()-1:
			var r := q+Vector3.RIGHT*b.y
			var t := q+Vector3.RIGHT*b.z
			_bau._feld(r+v*b.w,r-v*b.w,t-v*b.w,t+v*b.w,draussen,NACHT)


func _gondel() -> void:
	# Ring aus Fensterpfosten mit schräger, dreiteiliger Front.
	var umriss := [Vector2(-4.9,-0.72),Vector2(-4.2,-1.23),Vector2(-3.1,-1.23),
		Vector2(-1.85,-1.23),Vector2(-0.56,-1.23),Vector2(0.56,-1.23),
		Vector2(1.86,-1.23),Vector2(3.2,-1.23),Vector2(4.44,-1.23),
		Vector2(5.14,-0.63),Vector2(5.14,0.63),Vector2(4.44,1.23),Vector2(3.2,1.23),
		Vector2(1.86,1.23),Vector2(0.56,1.23),Vector2(-0.56,1.23),
		Vector2(-1.85,1.23),Vector2(-3.1,1.23),Vector2(-4.2,1.23),Vector2(-4.9,0.72)]
	var hoehen := [Vector3(0.30,0.77,0.60),Vector3(0.50,0.93,0.84),
		Vector3(0.81,1,1),Vector3(1.38,1,1),Vector3(1.49,1,1),
		Vector3(2.56,0.97,0.98),Vector3(2.69,1.01,1.04),Vector3(2.87,0.88,0.67)]
	for i in umriss.size():
		var a: Vector2 = umriss[i]
		var b: Vector2 = umriss[(i+1)%umriss.size()]
		var n := Vector3(b.y-a.y,0,a.x-b.x).normalized()
		for j in range(1,hoehen.size()):
			var u: Vector3 = hoehen[j-1]
			var v: Vector3 = hoehen[j]
			var p := Vector3(a.x*u.y,u.x,a.y*u.z)
			var q := Vector3(b.x*u.y,u.x,b.y*u.z)
			var r := Vector3(b.x*v.y,v.x,b.y*v.z)
			var t := Vector3(a.x*v.y,v.x,a.y*v.z)
			var farbe := LACK if j in [3,7] else (KUPFER if j==4 else NACHT)
			if j==5:
				_bau._stab(p,t,0.057,NACHT)
				_bau._netz = _bau._glas
				farbe = GLAS
			if i in [4,14] and j in [2,3,4]: farbe = NUSS
			_bau._feld(p,q,r,t,n,farbe)
			_bau._netz = _bau._haut
			if j==1 or j==7:
				var dach := j==7
				var mitte := Vector3.UP*(v.x if dach else u.x)
				_bau._netz.set_color(LACK)
				_bau._netz.add_vertex(t if dach else q)
				_bau._netz.add_vertex(r if dach else p)
				_bau._netz.add_vertex(mitte)
	for s: float in [-1,1]:
		for x: float in [-3.6,-1.45,1.45,3.6]:
			_bau._stab(Vector3(x,2.50,s),Vector3(x*1.6,4.27,s*2.15),0.055,ZINN)
			_bau._stab(Vector3(x,2.55,s),Vector3(x*1.6,4.08,0),0.033,NACHT)
			_bau._stab(Vector3(x,0.31,0.76*s),Vector3(x,0.14,0.86*s),0.067,ZINN)
			_bau._stab(Vector3(x-0.42,0.08,0.86*s),Vector3(x+0.42,0.08,0.86*s),0.082,NACHT)
		for x: float in [-3.69,-2.36,-1.15,1.45,2.74,4.02]:
			_bau._stab(Vector3(x,1.46,s*0.68),Vector3(x-0.18,2.03,s*0.68),0.17,NUSS,0.13)
		for x: float in [-0.56,0.56]:
			_bau._stab(Vector3(x,0.44,s*1.31),Vector3(x,2.55,s*1.21),0.038,KUPFER)
		_bau._stab(Vector3(-0.42,1.22,s*1.26),Vector3(-0.22,1.22,s*1.26),0.034,KUPFER)
		for i in 2:
			var p := Vector3(0,0.17+i*0.22,(1.59-i*0.26)*s)
			_bau._feld(p+Vector3(-0.56,0,-0.13),p+Vector3(-0.56,0,0.13),
					p+Vector3(0.56,0,0.13),p+Vector3(0.56,0,-0.13),Vector3.UP,NUSS)
			_bau._stab(p-Vector3.RIGHT*0.56,p+Vector3.RIGHT*0.56,0.05,KUPFER)
		_bau._stab(Vector3(0.54,0.12,s*1.68),Vector3(0.54,0.64,s*0.94),0.043,NACHT)
		_bau._stab(Vector3(-0.54,0.12,s*1.68),Vector3(-0.54,0.64,s*0.94),0.043,NACHT)


func _motor(s: float) -> void:
	var p := Vector3(-5.4,3.80,s*3.65)
	for x: float in [-0.82,0.82]:
		_bau._stab(p+Vector3.RIGHT*x,Vector3(-5.4+x*1.7,5.46,s*3.15),0.07,ZINN)
		_bau._stab(p+Vector3.RIGHT*x,Vector3(-5.4+x*1.7,4.17,s*1.37),0.06,NACHT)
	var profil := [Vector2(-1.84,0.004),Vector2(-1.69,0.18),Vector2(-1.44,0.16),
		Vector2(-1.19,0.38),Vector2(-0.88,0.50),Vector2(0.65,0.52),
		Vector2(0.75,0.51),Vector2(1.22,0.39),Vector2(1.48,0.035)]
	for i in range(1,profil.size()):
		var a: Vector2 = profil[i-1]
		var b: Vector2 = profil[i]
		var farbe := KUPFER if i in [1,6] else (NACHT if i in [2,3,4,7] else ZINN)
		_bau._stab(p+Vector3.RIGHT*a.x,p+Vector3.RIGHT*b.x,a.y,farbe,b.y,20)
	for i in 7:
		var q := p+Vector3(-0.54+i*0.15,0,s*0.51)
		_bau._stab(q-Vector3.UP*0.175,q+Vector3.UP*0.175,0.035,NACHT)
