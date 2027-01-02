extends RefCounted
## Eigenes B-52H-Modell. Meter, Nase +X, rechte Seite +Z, Reifen auf y=0.
## 48,5 × 56,4 × 12,4 m. Ein Rumpfnetz, ein für alle acht Motoren
## wiederverwendetes Triebwerk und ein gemeinsames einziehbares Fahrwerk.
const Bau := preload("res://scripts/kampfheli_modell.gd")
const LACK := Bau.Stoff.LACK
const METALL := Bau.Stoff.METALL
const GLAS := Bau.Stoff.SCHEIBE
const LICHT := Bau.Stoff.LICHT
const GRAU := Color("63707d")
const BAUCH := Color("505e69")
const RUECKEN := Color("717f8c")
const NAHT := Color("414a55")
const SCHWARZ := Color("151b22")
const GUMMI := Color("252a31")
const ALU := Color("a4afb4")
const TITAN := Color("6c706f")
const GLANZ := Color("284655")
const HELL := Color("bec9ce")
const OCKER := Color("dda85f")
const MOTORORTE := [Vector3(4.4,2.52,8.4),Vector3(-1.90,1.93,17.1)]
static var _rumpf: ArrayMesh
static var _fahrwerk: ArrayMesh
static var _triebwerk: ArrayMesh
var _bau := Bau.new()


static func baue(eltern: Node3D) -> Node3D:
	if _rumpf == null:
		var modell = new()
		modell._formen()
	_anhang(eltern,_rumpf,"Zelle")
	for s: float in [-1,1]:
		for i in MOTORORTE.size():
			var punkt: Vector3 = MOTORORTE[i]
			for nr in 2:
				var name := "Turbine%d" % (4+2*i+nr+1 if s>0 else 4-2*i-nr)
				var motor := _anhang(eltern,_triebwerk,name)
				motor.position = Vector3(punkt.x,punkt.y,s*(punkt.z+(-0.74 if nr==0 else 0.74)))
	return _anhang(eltern,_fahrwerk,"Fahrwerk")


static func _anhang(eltern: Node3D, netz: ArrayMesh, titel: String) -> MeshInstance3D:
	var teil := MeshInstance3D.new()
	teil.name = titel
	teil.mesh = netz
	eltern.add_child(teil)
	return teil


func _formen() -> void:
	_spanten()
	_bruecke()
	_flosse()
	for s: float in [-1,1]:
		_tragwerk(s)
		_stabilisator(s)
		for p: Vector3 in MOTORORTE:
			_pylon(Vector3(p.x,p.y,p.z*s))
	_rumpf = _bau._netz()
	_motor()
	_triebwerk = _bau._netz()
	for s: float in [-1,1]:
		for x: float in [6.8,-6.15]:
			_bein(Vector3(x,0.565,s*0.815))
		_stuetzrad(s)
	_fahrwerk = _bau._netz()


func _blech(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,ton: Color,stoff := LACK) -> void:
	_bau._feld(_bau._st(ton,stoff),a,b,c,d,n)


func _spanten() -> void:
	# Länglicher Rumpf mit abgeflachter Unterseite, breiten Schultern
	# und der nach vorn abgesetzten, dunkleren Bugverkleidung.
	var profile: Array[Vector4] = [
		Vector4(-24.50,4.52,0.085,0.11),Vector4(-23.81,4.52,0.31,0.37),
		Vector4(-22.2,4.53,0.58,0.69),Vector4(-20.2,4.48,0.83,0.89),
		Vector4(-17.55,4.27,1.12,1.09),Vector4(-14.86,3.98,1.48,1.31),
		Vector4(-11.45,3.58,1.86,1.59),Vector4(-9.45,3.38,1.99,1.67),
		Vector4(-8.1,3.33,2.0,1.70),Vector4(-5.4,3.33,2.0,1.70),
		Vector4(-1.5,3.33,2.0,1.70),Vector4(3.2,3.33,2.0,1.70),
		Vector4(7.7,3.33,2.0,1.70),Vector4(12.1,3.33,2.0,1.70),
		Vector4(15.2,3.33,2.0,1.70),Vector4(17.25,3.28,1.94,1.66),
		Vector4(19.15,3.20,1.78,1.59),Vector4(20.24,3.09,1.52,1.47),
		Vector4(21.54,3.04,1.28,1.30),Vector4(22.40,3.06,1.13,1.15),
		Vector4(23.14,3.13,0.89,0.88),Vector4(23.82,3.16,0.46,0.47),Vector4(24,3.17,0.06,0.06)]
	var alt := PackedVector3Array()
	var vorher := Vector3.ZERO
	for p in profile:
		var mitte := Vector3(p.x,p.y,0)
		var ring := PackedVector3Array()
		for j in 28:
			var w := j*TAU/28.0
			var f := 0.84+0.16*smoothstep(16,23,absf(p.x))
			ring.append(mitte+Vector3(0,signf(cos(w))*pow(absf(cos(w)),f)*p.z,signf(sin(w))*pow(absf(sin(w)),f)*p.w))
		for i in 28:
			var j := (i+1)%28
			if alt.is_empty() or p==profile[-1]:
				_bau._dreieck(_bau._st(NAHT,LACK),mitte,ring[i],ring[j],Vector3.LEFT if alt.is_empty() else Vector3.RIGHT)
			if alt.is_empty(): continue
			var h := mini(i,27-i)
			var ton := RUECKEN if h<4 else (BAUCH if h>8 else GRAU)
			if p.x>21.6 or p.x < -22.3: ton = NAHT
			_blech(alt[i],alt[j],ring[j],ring[i],ring[i]+ring[j]-2*mitte,ton)
			# Eingelassene umlaufende Fugen an der Radarnase und den Spantstößen.
			if p.x<21.8 and p.x> -22.0:
				var u := (alt[i]-vorher).normalized()*0.008
				var v := (alt[j]-vorher).normalized()*0.008
				_blech(alt[i]+u,alt[j]+v,alt[j].lerp(ring[j],0.014)+v,alt[i].lerp(ring[i],0.014)+u,u+v,NAHT)
		alt = ring
		vorher = mitte
	for s: float in [-1,1]:
		var auge := Vector3(20.21,1.92,s*0.72)
		_bau._rohr(auge-Vector3.RIGHT*1.72,auge,0.065,BAUCH,LACK,14,0.405)
		_bau._rohr(auge,auge+Vector3.RIGHT*0.63,0.405,NAHT,LACK,14,0.23)
		_bau._rohr(auge+Vector3.RIGHT*0.62,auge+Vector3.RIGHT*0.70,0.19,GLANZ,GLAS,14)
		# Seitliche Geräteklappen, Beschläge und Wartungstür.
		for x: float in [-8.52,-6.70,9.3,12.33,15.70]:
			var p := Vector3(x,3.26,1.708*s)
			_bau._platte(p+Vector3(-0.62,-0.41,0),p+Vector3(0.62,-0.41,0),p+Vector3(0.62,0.41,0),p+Vector3(-0.62,0.41,0),Vector3.BACK*0.023,NAHT)
			var q := p+Vector3.BACK*s*0.017
			_bau._platte(q+Vector3(-0.59,-0.38,0),q+Vector3(0.59,-0.38,0),q+Vector3(0.59,0.38,0),q+Vector3(-0.59,0.38,0),Vector3.BACK*0.024,GRAU)
			_bau._rohr(q+Vector3(-0.48,0,0.024*s),q+Vector3(-0.33,0,0.024*s),0.026,ALU,METALL,6)
		_bau._rohr(Vector3(14.55,3.38,s*1.715),Vector3(14.55,3.38,s*1.74),0.18,NAHT,LACK,16)
		_bau._rohr(Vector3(14.55,3.38,s*1.74),Vector3(14.55,3.38,s*1.75),0.14,GLANZ,GLAS,16)
		_bau._rohr(Vector3(16.1,5.29,s*0.14),Vector3(14.95,5.83,s*0.14),0.068,GRAU,LACK,8,0.025)


func _bruecke() -> void:
	# Verjüngte Cockpithaube mit zwei Frontscheiben und je vier
	# gestaffelten Seitenscheiben samt einzeln modellierten A-Säulen.
	for s: float in [-1,1]:
		var unten: Array[Vector3] = [Vector3(14.68,4.50,1.03*s),Vector3(16.12,4.49,1.33*s),
			Vector3(17.33,4.46,1.31*s),Vector3(18.42,4.41,1.25*s),
			Vector3(19.34,4.37,1.02*s),Vector3(20.14,4.33,0)]
		var oben: Array[Vector3] = [Vector3(14.68,5.04,0.81*s),Vector3(16.12,5.57,0.98*s),
			Vector3(17.22,5.56,0.99*s),Vector3(18.12,5.47,0.91*s),
			Vector3(18.83,5.39,0.71*s),Vector3(19.13,5.35,0)]
		for i in 5:
			var a := unten[i]
			var b := unten[i+1]
			var c := oben[i+1]
			var d := oben[i]
			var n := Vector3(i*0.26,0.6,s)
			_blech(a,b,c,d,n,GRAU if i==0 else GLANZ,LACK if i==0 else GLAS)
			_blech(a,b,b-Vector3.UP*0.62,a-Vector3.UP*0.62,n,GRAU)
			var first := Vector3(d.x,d.y+0.15,0)
			var last := Vector3(c.x,c.y+0.15,0)
			_blech(d,c,last,first,Vector3.UP,RUECKEN)
			_bau._rohr(b,c,0.047,NAHT,LACK,8)
			_bau._rohr(a,b,0.068,NAHT,LACK,8)
			_bau._rohr(c,d,0.048,NAHT,LACK,8)
		_blech(Vector3(13.45,5.18,0),Vector3(14.68,5.19,0),oben[0],unten[0],Vector3.UP,GRAU)

## Die ganze Schale folgt demselben Flügelprofil, einschließlich der
## nach unten hängenden äußeren Flügel und der eingebetteten Klappen.
func _fluegel(z: float, t: float, oberseite: bool) -> Vector3:
	var weg := absf(z)
	var vorn := 9.10-0.748*weg
	var hinten := -1.52-0.424*weg
	var dicke := (vorn-hinten)*(0.046 if oberseite else -0.035)
	var profil := sqrt(maxf(0,t*(1.0-t)))*2
	var hoehe := 4.93-0.036*weg-0.00185*weg*weg
	return Vector3(lerpf(vorn,hinten,t),hoehe+dicke*profil,z)


func _tragwerk(s: float) -> void:
	var laengen := PackedFloat32Array([1.13,3.8,7.53,7.62,9.12,12.86,12.93,16.8,19.1,19.18,22.15,24.5,26.8,27.56,28.2])
	var tiefen := PackedFloat32Array([0,0.023,0.08,0.16,0.31,0.57,0.67,0.683,0.78,0.789,0.97,1])
	for i in range(1,laengen.size()):
		var z0 := s*laengen[i-1]
		var z1 := s*laengen[i]
		for j in range(1,tiefen.size()):
			var v := tiefen[j-1]
			var h := tiefen[j]
			for oben: bool in [true,false]:
				var ton := GRAU if oben else BAUCH
				if j in [1,2]: ton = RUECKEN
				if j in [7,9] or i in [3,6,9]: ton = NAHT
				if j==10: ton = RUECKEN if (i%2)==0 else BAUCH
				if i==14: ton = NAHT
				_blech(_fluegel(z0,v,oben),_fluegel(z0,h,oben),_fluegel(z1,h,oben),_fluegel(z1,v,oben),Vector3.UP if oben else Vector3.DOWN,ton)
			if i==laengen.size()-1:
				_blech(_fluegel(z1,v,true),_fluegel(z1,h,true),_fluegel(z1,h,false),_fluegel(z1,v,false),Vector3.BACK*s,NAHT)
	var ende := _fluegel(s*28.09,0.21,true)
	_bau._rohr(ende-Vector3.RIGHT*0.19,ende+Vector3.RIGHT*0.14,0.086,Color("d84535") if s<0 else Color("57c4aa"),LICHT,8)
	# Die langen Außentanks und das kleine Stützfahrwerk liegen
	# jeweils auf unterschiedlichen Stationen.
	var tank := Vector3(-7.74,2.38,23.24*s)
	_bau._rohr(tank-Vector3.RIGHT*2.28,tank+Vector3.RIGHT*2.22,0.53,BAUCH,LACK,16)
	_bau._rohr(tank+Vector3.RIGHT*2.22,tank+Vector3.RIGHT*3.23,0.53,GRAU,LACK,16,0.058)
	_bau._rohr(tank-Vector3.RIGHT*2.28,tank-Vector3.RIGHT*3.68,0.53,NAHT,LACK,16,0.036)
	_bau._platte(tank+Vector3(-1,0.4,0),tank+Vector3(1,0.4,0),tank+Vector3(1,0.82,0),tank+Vector3(-1,0.82,0),Vector3.BACK*0.29,GRAU)


func _flosse() -> void:
	# Verkürztes H-Leitwerk mit abgesetzter Ruderfuge und dunkler Kappe.
	var v := Vector3(-12.9,5.1,0)
	var spitz := Vector3(-19.42,12.40,0)
	var e := Vector3(-22.14,12.40,0)
	var h := Vector3(-20.87,4.96,0)
	_bau._platte(v,spitz,e,h,Vector3.BACK*0.31,GRAU)
	_bau._platte(v.lerp(h,0.72),spitz.lerp(e,0.66),e,h,Vector3.BACK*0.32,BAUCH)
	_bau._platte(v.lerp(spitz,0.84),spitz,e,h.lerp(e,0.84),Vector3.BACK*0.34,NAHT)
	_bau._platte(v.lerp(spitz,0.855),v.lerp(spitz,0.886),h.lerp(e,0.886),h.lerp(e,0.855),Vector3.BACK*0.353,OCKER)
	# Die helle gebrochene Raute ist die fiktive Kennung des Westhofs.
	for s: float in [-1,1]:
		var m := Vector3(-18.88,9.6,0.168*s)
		var oben := m+Vector3.UP*0.68
		var unten := m-Vector3.UP*0.68
		for k: float in [-1,1]:
			var ecke := m+Vector3.RIGHT*k*0.55
			_bau._rohr(oben,ecke,0.043,HELL,LACK,5)
			_bau._rohr(ecke,unten.lerp(ecke,0.28),0.043,HELL,LACK,5)
	_bau._rohr(Vector3(-12.88,5.06,0),Vector3(-16.62,9.3,0),0.183,RUECKEN,LACK,12,0.103)


func _stabilisator(s: float) -> void:
	var a := Vector3(-14.86,5.05,0.29*s)
	var b := Vector3(-20.91,5.91,8.1*s)
	var c := Vector3(-23.09,5.91,8.1*s)
	var d := Vector3(-20.8,5.05,0.29*s)
	_bau._platte(a,b,c,d,Vector3.UP*0.205,GRAU)
	_bau._platte(a.lerp(d,0.7),b.lerp(c,0.7),c,d,Vector3.UP*0.219,BAUCH)
	_bau._rohr(a,b,0.109,RUECKEN,LACK,10,0.083)


func _pylon(m: Vector3) -> void:
	var oben := _fluegel(m.z,0.44,false)
	var vorn := _fluegel(m.z,0.012,false)
	var unten := m+Vector3(1.71,0.29,0)
	var hinten := m+Vector3(-1.72,0.31,0)
	_bau._platte(vorn,oben,hinten,unten,Vector3.BACK*0.46,GRAU)
	_bau._rohr(unten,vorn,0.232,RUECKEN,LACK,10,0.153)
	_bau._platte(unten+Vector3.BACK*0.73,hinten+Vector3.BACK*0.73,hinten-Vector3.BACK*0.73,unten-Vector3.BACK*0.73,Vector3.UP*0.43,BAUCH)


func _motor() -> void:
	# Ringlippe mit echtem Einzug bis zur ersten sichtbaren Verdichterstufe.
	# Keine geschlossene Rohrkappe vor dem Schaufelrad.
	var profil: Array[Vector2] = [Vector2(-2.39,0.46),Vector2(-1.81,0.52),Vector2(-1.64,0.595),
		Vector2(-0.49,0.65),Vector2(-0.38,0.685),Vector2(1.43,0.72),
		Vector2(1.49,0.72),Vector2(2.04,0.689),Vector2(2.15,0.661),
		Vector2(2.19,0.618),Vector2(2.14,0.58),Vector2(1.75,0.545)]
	for i in 28:
		var w := i*TAU/28.0
		var u := Vector3(0,cos(w),sin(w))
		var v := Vector3(0,cos(w+TAU/28),sin(w+TAU/28))
		for j in range(1,profil.size()):
			var p := profil[j-1]
			var q := profil[j]
			var a := p.x*Vector3.RIGHT
			var b := q.x*Vector3.RIGHT
			var ton := TITAN if j<3 else (GRAU if j in [3,5,7] else NAHT)
			if j in [8,9,10]: ton = ALU
			var norm := (u+v).normalized()*(q.x-p.x)-Vector3.RIGHT*(q.y-p.y)
			_blech(a+u*p.y,b+u*q.y,b+v*q.y,a+v*p.y,norm,ton,METALL if j<3 or j>7 else LACK)
	var nabe := Vector3.RIGHT*1.76
	_bau._rohr(nabe-Vector3.RIGHT*0.02,nabe,0.56,SCHWARZ,LACK,24)
	_bau._rohr(nabe,nabe+Vector3.RIGHT*0.275,0.163,TITAN,METALL,16,0.061)
	for i in 22:
		var w := i*TAU/22.0
		var a := Vector3(0,cos(w),sin(w))
		var b := Vector3(0,cos(w+0.18),sin(w+0.18))
		var c := Vector3(0,cos(w+0.38),sin(w+0.38))
		_blech(nabe+a*0.13+Vector3.RIGHT*0.08,nabe+b*0.54+Vector3.RIGHT*0.065,nabe+c*0.54+Vector3.RIGHT*0.013,nabe+b*0.13+Vector3.RIGHT*0.02,Vector3.RIGHT,TITAN,METALL)
	_bau._rohr(Vector3.LEFT*2.36,Vector3.LEFT*2.39,0.46,SCHWARZ,LACK,24)
	_bau._rohr(Vector3.LEFT*2.39,Vector3.LEFT*2.65,0.19,NAHT,METALL,16,0.055)


func _reifen(m: Vector3,r: float,b: float) -> void:
	var z := Vector3.BACK*b*0.5
	_bau._rohr(m-z,m+z,r,GUMMI,LACK,20)
	for s: float in [-1,1]:
		var p := m+z*s
		_bau._rohr(p,p+z*s*0.08,r*0.57,ALU,METALL,18)
		_bau._rohr(p+z*s*0.08,p+z*s*0.16,r*0.41,TITAN,METALL,14)
		_bau._rohr(p+z*s*0.16,p+z*s*0.19,r*0.18,NAHT,LACK,12)


func _bein(m: Vector3) -> void:
	for s: float in [-1,1]:
		_reifen(m+Vector3.BACK*s*0.23,m.y,0.36)
	_bau._rohr(m-Vector3.BACK*0.41,m+Vector3.BACK*0.41,0.085,TITAN,METALL)
	_bau._rohr(m,m+Vector3.UP*0.97,0.108,ALU,METALL,12)
	_bau._rohr(m+Vector3.UP*0.67,m+Vector3.UP*1.7,0.17,BAUCH,LACK,12)
	_bau._rohr(m+Vector3.UP*0.18,m+Vector3(-0.73,1.56,0),0.076,TITAN,METALL)


func _stuetzrad(s: float) -> void:
	var m := Vector3(-6.34,0.305,s*20.55)
	_reifen(m,0.305,0.205)
	var halter := m+Vector3(0,0,0.143*s)
	var oben := _fluegel(s*20.55,0.15,false)
	_bau._rohr(m,halter,0.065,TITAN,METALL)
	_bau._rohr(halter,oben,0.069,ALU,METALL)
	_bau._rohr(halter.lerp(oben,0.52),oben,0.093,GRAU,LACK)
	_bau._rohr(halter.lerp(oben,0.45),oben+Vector3(-0.88,0,0),0.055,TITAN,METALL)
