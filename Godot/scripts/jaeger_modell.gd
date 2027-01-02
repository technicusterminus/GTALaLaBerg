extends RefCounted
## Längsachse +X, rechte Fläche +Z. Die Lackierungen und alle Geometrien
## entstehen hier im Spiel. Spornlage am Boden, in der Luft Zelle aufrichten.
const Bau := preload("res://scripts/flugmodell.gd")
const NAMEN := ["Spitfire", "P-51 Mustang", "Corsair", "Hurricane", "P-47 Thunderbolt", "P-40 Warhawk"]
## Modellmaße in Metern: Länge, Spannweite, Höhe der Längsachse, Propellerradius.
const MASSE := [
	Vector4(9.12,11.23,1.43,1.57), Vector4(9.83,11.28,1.52,1.70),
	Vector4(10.16,12.49,1.64,1.98), Vector4(9.84,12.19,1.47,1.65),
	Vector4(11.00,12.43,1.66,1.89), Vector4(9.66,11.38,1.48,1.59)]
## Halbe Breite, halbe Höhe, Kanzelmitte, halbe Spurweite.
const FORM := [
	Vector4(0.45,0.58,-0.36,1.00), Vector4(0.49,0.63,-0.38,1.71),
	Vector4(0.71,0.74,-1.03,2.13), Vector4(0.49,0.64,-0.29,1.42),
	Vector4(0.76,0.86,-0.51,2.12), Vector4(0.50,0.62,-0.42,1.39)]
## Oberseite, zweiter Flächenton, Unterseite, Motorhaube und Randbogen.
const FARBE := [
	["#53604c","#727d80","#afbec1","#cec793"],
	["#c1cbd2","#a4b0ba","#a9b5b9","#28558c"],
	["#233d56","#315673","#7c9aab","#d6b457"],
	["#867350","#525b3d","#c0c6b8","#a23d32"],
	["#abb5ba","#919fa7","#a3adb0","#a73328"],
	["#58604a","#46513f","#b4baa6","#c59b50"]]
const NEIGUNG := 0.17
const DUNKEL := Color("#20262b")
const REIFEN := Color("#1e2022")
const METALL := Color("#899299")
const CHROM := Color("#dce1dc")
const GLAS := Color(0.28,0.49,0.60,0.52)
const GELB := Color("#f4ba47")
const LEDER := Color("#694638")
var _bau := Bau.new()
var _beine := SurfaceTool.new()
var _typ: int
var _mass: Vector4
var _form: Vector4
var _oben: Color
var _zweite: Color
var _unten: Color
var _akzent: Color
var _nabe: float
var _stern: bool


static func baue(eltern: Node3D, typ: int) -> Dictionary:
	var modell = new()
	return modell._aufbau(eltern, clampi(typ, 0, MASSE.size()-1))


func _aufbau(eltern: Node3D, typ: int) -> Dictionary:
	_typ = typ
	_mass = MASSE[typ]
	_form = FORM[typ]
	_oben = Color(FARBE[typ][0])
	_zweite = Color(FARBE[typ][1])
	_unten = Color(FARBE[typ][2])
	_akzent = Color(FARBE[typ][3])
	_stern = typ in [2,4]
	_nabe = _mass.x * 0.46 - (0.32 if _stern else 0.57)
	var zelle := Node3D.new()
	zelle.name = "Zelle"
	zelle.position.y = _mass.z
	zelle.rotation.z = NEIGUNG
	eltern.add_child(zelle)
	for netz: SurfaceTool in [_bau._haut, _bau._glas, _bau._schraube, _beine]:
		netz.begin(Mesh.PRIMITIVE_TRIANGLES)
		netz.set_smooth_group(0)
	_bau._netz = _bau._haut
	_rumpf()
	_kanzel()
	_antrieb()
	for s: float in [-1.0,1.0]:
		_flaeche(s, 0)
		_flaeche(s, 1)
	_flaeche(1.0, 2)
	var silber := typ in [1,4]
	_bau._abschluss(zelle, _bau._haut, "Flugzeughaut", 0.33 if silber else 0.49, 0.58 if silber else 0.21)
	_bau._abschluss(zelle, _bau._glas, "Haube", 0.12, 0.18, true)
	_bau._netz = _bau._schraube
	_schraube()
	var prop := _bau._abschluss(zelle, _bau._schraube, "Luftschraube", 0.31, 0.3)
	prop.position.x = _nabe
	_bau._netz = _beine
	_fahrwerk()
	var beine := _bau._abschluss(zelle, _beine, "Spornfahrwerk", 0.62, 0.22)
	return {"zelle":zelle, "propeller":prop, "fahrwerk":beine}


## Ein Kreisring quer zur Längsachse. Am Kanzelsüll endet das Blech
## unter der Verglasung, damit die Sitzschale von außen sichtbar bleibt.
func _punkt(a: Vector4, winkel: float) -> Vector3:
	var p := _bau._spant(a, winkel)
	if absf(a.x-_form.z) <= 0.89:
		p.y = minf(p.y, _form.y*0.49)
	return p


func _rumpf() -> void:
	var l := _mass.x
	var h := _form.y
	var b := _form.x
	var k := _form.z
	var spanten: Array[Vector4] = [
		Vector4(-0.54*l,0.15,0.02,0.018), Vector4(-0.525*l,0.14,0.13,0.062),
		Vector4(-0.47*l,0.13,0.205,0.096), Vector4(-0.40*l,0.10,h*0.44,b*0.32),
		Vector4(-0.31*l,0.07,h*0.63,b*0.53), Vector4(k-1.10,0.03,h*0.87,b*0.82),
		Vector4(k-0.84,0.0,h*0.92,b*0.89), Vector4(k-0.3,-0.02,h,b*0.98),
		Vector4(k+0.32,-0.02,h,b), Vector4(k+0.79,-0.01,h,b),
		Vector4(k+1.00,0.0,h*0.96,b*0.97), Vector4(1.38,0.0,h*0.95,b*0.95)]
	if _stern:
		spanten.append_array([Vector4(_nabe-1.74,0,h*0.89,b*0.93),Vector4(_nabe-1.58,0,h*1.01,b*1.07),
			Vector4(_nabe-0.54,0,h*1.01,b*1.07), Vector4(_nabe-0.31,0,h*0.98,b*1.05),
			Vector4(_nabe-0.22,0,h*0.88,b*0.94), Vector4(_nabe-0.20,0,h*0.77,b*0.84)])
	else:
		spanten.append_array([Vector4(_nabe-1.34,0,h*0.91,b*0.90), Vector4(_nabe-0.50,0,h*0.83,b*0.83),
			Vector4(_nabe-0.23,0,h*0.69,b*0.75), Vector4(_nabe-0.12,0,0.315,0.315)])
	for i in range(1, spanten.size()):
		var a := spanten[i-1]
		var c := spanten[i]
		for j in 28:
			var u := TAU*j/28.0
			var v := TAU*((j+1)%28)/28.0
			var winkel := u + PI/28.0
			var rand := -0.34 + 0.10*sin(i*1.74+cos(winkel))
			var ton := _oben if sin(winkel)>rand else _unten
			if ton == _oben and _typ in [0,3,5] and sin(2.9*a.x+cos(winkel)*2.1+sin(winkel)) > 0.24:
				ton = _zweite
			if _typ in [1,4] and sin(winkel)>0.68 and a.x>k:
				ton = Color("#404735")
			if a.x > _nabe-0.58:
				ton = _akzent if _typ != 2 else _oben
			var p := _punkt(a,u)
			var q := _punkt(a,v)
			_bau._feld(p,q,_punkt(c,v),_punkt(c,u),Vector3(0,sin(winkel),cos(winkel)),ton)
			if i in [3,5,11,13,14] or (j in [0,14] and i < 7):
				_bau._stab(p, q if i in [3,5,11,13,14] else _punkt(c,u), 0.0045, ton.darkened(0.40), -1.0, 4)
	# Antennenmast und leichte Verspannung zum oberen Ende des Seitenruders.
	var mast := Vector3(k-1.18,h+0.40,0)
	_bau._stab(mast-Vector3.UP*0.62,mast,0.029,DUNKEL,0.012)
	if _typ not in [1,4]:
		_bau._stab(mast,Vector3(-l*0.475,l*0.157,0),0.005,DUNKEL,-1,4)


func _kanzel() -> void:
	var k := _form.z
	var grund := 0.43*_form.y
	var blase := _typ in [1,2,4]
	var h := 0.92 if blase else 0.83
	var b := minf(0.43,_form.x*0.82)
	var rahmen: Array[Vector4] = [
		Vector4(-1.06,0.16,0.70,0.9), Vector4(-0.84,0.58,0.89,0.84),
		Vector4(-0.59,0.86,0.97,0.76), Vector4(-0.23,1.0,1.0,0.78),
		Vector4(0.19,0.99,1.0,0.83), Vector4(0.44,0.89,0.99,0.81),
		Vector4(0.71,0.60,0.93,0.76), Vector4(0.98,0.17,0.71,0.81)]
	for i in range(1,rahmen.size()):
		var a := rahmen[i-1]
		var c := rahmen[i]
		for j in 14:
			var ring := PackedVector3Array()
			for punkt: Vector4 in [a,c]:
				for e in [j,j+1]:
					var w := PI*float(e)/14.0
					var form := punkt.w if blase else 0.57
					ring.append(Vector3(k+punkt.x,grund+h*punkt.y*pow(maxf(0.0,sin(w)),form),
							b*punkt.z*signf(cos(w))*pow(absf(cos(w)),form)))
			_bau._netz = _bau._haut if j in [0,13] or i==1 or i==7 else _bau._glas
			_bau._feld(ring[0],ring[1],ring[3],ring[2], Vector3(0,sin(PI*(j+0.5)/14.0),cos(PI*(j+0.5)/14.0)),
					_oben if _bau._netz == _bau._haut else GLAS)
			_bau._netz = _bau._haut
			if i in [1,5,6] or (not blase and i in [2,4]):
				_bau._stab(ring[2],ring[3],0.019,_oben)
			if j in [1,13] or (not blase and j==7):
				_bau._stab(ring[0],ring[2],0.016,DUNKEL)
	var sitz := Vector3(k-0.29,grund+0.09,0)
	_bau._stab(sitz,sitz+Vector3(-0.13,0.49,0),0.20,LEDER,0.16,14)
	_bau._stab(sitz+Vector3(-0.13,0.49,0),sitz+Vector3(-0.14,0.63,0),0.145,DUNKEL,0.11,14)
	var pult := Vector3(k+0.49,grund+0.18,0)
	_bau._stab(pult-Vector3.BACK*0.26,pult+Vector3.BACK*0.26,0.17,DUNKEL,-1,14)
	_bau._stab(pult-Vector3(0.24,0.2,0),pult-Vector3(0.34,-0.12,0),0.021,DUNKEL,0.031)


func _luftschacht(x: float, y: float, z: float, l: float, h: float, b: float) -> void:
	var v := Vector3(x,y,z)
	var unten := Vector3(0,h,0)
	var rechts := Vector3(0,0,b)
	var links := v-rechts
	var oben := v+rechts
	var a := v+rechts-unten
	var c := v-rechts-unten
	var hinten := Vector3(-l,h*0.52,0)
	_bau._feld(links,oben,a,c,Vector3.RIGHT,DUNKEL)
	_bau._feld(c,a,a+hinten,c+hinten,Vector3.DOWN,_unten)
	for s: float in [-1.0,1.0]:
		var rand := v+rechts*s
		_bau._feld(rand,rand-unten,rand-unten+hinten,rand+hinten,Vector3.BACK*s,_unten)
		_bau._stab(rand,rand-unten,0.023,_unten)
	_bau._stab(a,c,0.025,_unten)
	for j in range(1,4):
		var versatz := -unten*(j/4.0)+Vector3.RIGHT*0.01
		_bau._stab(links+versatz,oben+versatz,0.009,METALL,-1,5)


func _antrieb() -> void:
	var h := _form.y
	if _stern:
		# Tief liegender vorderer Zylinderkranz, geschlossene dunkle Rückwand.
		var mitte := Vector3(_nabe-0.31,0,0)
		_bau._stab(mitte,mitte+Vector3.RIGHT*0.03,h*0.96,DUNKEL,0.01,32)
		for j in 14:
			var r := Vector3.UP.rotated(Vector3.RIGHT,TAU*j/14.0)
			_bau._stab(mitte+0.19*r,mitte+h*0.82*r,0.068,METALL,0.093)
			_bau._stab(mitte+h*0.58*r,mitte+h*0.78*r,0.102,Color("#4b5153"),0.099)
			var hinten := Vector3(_nabe-1.72,0,0)+Vector3(0,r.y*h,r.z*_form.x)*0.97
			_bau._stab(hinten,hinten+Vector3.RIGHT*0.26,0.014,DUNKEL)
		_bau._stab(mitte,mitte+Vector3.RIGHT*0.30,0.24,METALL,0.13,18)
	else:
		for s: float in [-1.0,1.0]:
			for i in 6:
				var p := Vector3(_nabe-0.68-i*0.173,0.10,(_form.x*(0.78+i*0.020))*s)
				var d := Vector3(-0.15,0.024,0.12*s)
				_bau._stab(p,p+d,0.048,Color("#694e40"),0.057)
				_bau._stab(p+d,p+d*1.03,0.054,DUNKEL,0.001)
		_bau._stab(Vector3(_nabe-0.13,0,0),Vector3(_nabe,0,0),0.315,DUNKEL,0.27,24)
	match _typ:
		0:
			for s: float in [-1.0,1.0]:
				_luftschacht(0.52,-0.27,s*1.30,1.10,0.37,0.31)
		1: _luftschacht(0.33,-0.49,0.0,2.38,0.44,0.35)
		2:
			for s: float in [-1.0,1.0]:
				_luftschacht(1.81,-0.34,s*0.88,0.77,0.23,0.21)
		3: _luftschacht(-0.20,-0.47,0,1.15,0.44,0.42)
		4: _luftschacht(_nabe-0.23,-0.53,0,1.16,0.32,0.39)
		5: _luftschacht(_nabe-0.37,-0.29,0,1.87,0.55,0.35)


## Die Station bestimmt Spannweite, Nase, Tiefe und Höhe der Profilsehne.
## Der Knick der Corsair liegt bei etwa einem Drittel der Halbspannweite.
func _station(t: float, art: int) -> Vector4:
	var l := _mass.x
	if art == 2:
		var bogen := sqrt(maxf(0.0,1.0-t*t*t))
		var eckig := _typ in [1,2,4]
		var tiefe := (0.18-0.093*t)*(1.0 if eckig and t < 0.96 else bogen)
		var ende := -0.532+0.012*t+0.04*t*t*t*t
		return Vector4(0.11+l*t*0.155,(ende+tiefe)*l,maxf(0.012,tiefe*l),0)
	if art == 1:
		var rund := sqrt(maxf(0.0,1.0-pow(t,3.8)))
		var tiefe := maxf(0.012,(0.164-0.055*t)*l*rund)
		return Vector4(t*l*0.203,-l*(0.34+0.089*t)+0.23*(tiefe-1.0),tiefe,0.13+0.08*t)
	var halb := _mass.y*0.5
	var ende := sqrt(maxf(0.0,1.0-pow(t,14.0)))
	var nase := 1.91-0.45*t
	var sehne := 2.67-1.45*t
	var hoehe := -0.40 + 0.48*t
	match _typ:
		0:
			# Elliptische Fläche mit nach hinten auslaufender Nasenleiste.
			sehne = 2.62*sqrt(maxf(0.0,1.0-t*t))
			nase = 0.88+0.39*sehne-0.36*t*t
			ende = 1.0
		1:
			nase = 1.96-0.32*t+maxf(0.0,0.4-t)*0.73
			sehne = 2.81-1.56*t
			ende = sqrt(maxf(0.0,1.0-pow(t,42.0)))
		2:
			hoehe = -0.31 - 1.58*minf(0.34,t) + 0.96*maxf(0.0,t-0.34)
			nase = 1.89-0.64*t
			sehne = 3.08-1.73*t
		3:
			nase = 1.83-0.41*t*t
			sehne = 2.87-1.44*t
			hoehe = -0.37+maxf(0.0,t-0.21)*0.62
		4:
			nase = 2.17-0.77*t*t
			sehne = 3.16-1.49*t
			hoehe = -0.51+0.65*t
			ende = sqrt(maxf(0.0,1.0-pow(t,6.0)))
		5:
			nase = 1.80-0.38*t
			sehne = 2.98-1.84*t
			hoehe = -0.37+0.57*t
	nase -= (1.0-ende)*sehne*0.4
	return Vector4(halb*t,nase,maxf(0.014,sehne*ende),hoehe)


func _flaeche(s: float, art: int) -> void:
	var schnitte: Array[float] = [0.0,0.13,0.24,0.34,0.47,0.56,0.63,0.69,0.78,0.87,0.93,0.97,0.99,1.0]
	if art > 0:
		schnitte = [0.0,0.21,0.53,0.74,0.88,0.95,0.985,1.0]
	var a := _station(0.0,art)
	for i in range(1,schnitte.size()):
		var t := schnitte[i]
		var c := _station(t, art)
		var oben := Vector3.BACK if art == 2 else Vector3.UP
		for j in 32:
			var p := _bau._profil(a,s,art,j)
			var q := _bau._profil(c,s,art,j)
			var r := _bau._profil(c,s,art,j+1)
			var u := _bau._profil(a,s,art,j+1)
			var ton := _oben if j<16 or art==2 else _unten
			if _typ in [0,3,5] and (j<16 or art == 2):
				var z := (t-0.37)*8.0
				if sin(2.42*p.x+z+0.75*cos(2.1*z+s)) > 0.07:
					ton = _zweite
			elif j in [5,6,7,8] and t < 0.88:
				ton = _zweite
			if art == 0:
				if _typ == 1 and i in [6,8]:
					ton = _akzent
				if _typ in [0,5] and t > 0.35 and (j<2 or j>29):
					ton = GELB
				if t > 0.97 and _typ in [1,4]:
					ton = _akzent
			elif art == 2 and _typ in [1,4] and (j in range(11,21) or t > 0.95):
				ton = _akzent
			if j in [12,13,14,15,16,17,18,19] and t < 0.92:
				ton = ton.darkened(0.092)
			_bau._feld(p,q,r,u,oben if j < 16 else -oben,ton)
			if j==12 and t<0.98:
				_bau._stab(p,q,0.007,DUNKEL,-1,5)
			if i in [3,5,9] and j < 16:
				_bau._stab(p,u,0.004,ton.darkened(0.48),-1,4)
		a = c
	if art != 0:
		return
	var saum := _station(0.984,0)
	var lampe := Vector3(saum.y-0.14,saum.w,s*saum.x)
	_bau._stab(lampe,lampe+Vector3.BACK*(s*0.095),0.055,Color("#208d72") if s>0 else Color("#bc3029"),0.02)
	for j in (2 if _typ in [0,3] else 3):
		var ort := _station(0.41+0.039*j,0)
		var punkt := Vector3(ort.y-0.04,ort.w,s*ort.x)
		_bau._stab(punkt,punkt+Vector3.RIGHT*0.11,0.038,METALL,0.031)
		_bau._stab(punkt+Vector3.RIGHT*0.11,punkt+Vector3.RIGHT*0.115,0.027,DUNKEL,0.001)
	if s<0:
		var ort := _station(0.81,0)
		var spitze := Vector3(ort.y-0.06,ort.w,s*ort.x)
		_bau._stab(spitze,spitze+Vector3.RIGHT*0.56,0.019,CHROM,0.011)


func _schraube() -> void:
	var blattzahl := 4 if _typ in [1,4] else 3
	var radius := _mass.w
	var kegel := 0.32 if _stern else 0.57
	var breite := 0.17 if _stern else 0.312
	var lack := METALL if _stern else _akzent
	_bau._stab(Vector3(-0.09,0,0),Vector3(0.10,0,0),breite,lack,breite*0.98,24)
	_bau._stab(Vector3(0.10,0,0),Vector3(kegel*0.7,0,0),breite*0.98,lack,breite*0.68,24)
	_bau._stab(Vector3(kegel*0.7,0,0),Vector3(kegel*0.94,0,0),breite*0.68,lack,breite*0.31,24)
	_bau._stab(Vector3(kegel*0.94,0,0),Vector3(kegel,0,0),breite*0.31,lack,0.001,24)
	for i in blattzahl:
		var richtung := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/blattzahl)
		var quer := Vector3.RIGHT.cross(richtung)
		var vorher := PackedVector3Array()
		for ring: Vector3 in [Vector3(0.07,0.07,0.74),Vector3(0.26,0.105,0.54),Vector3(0.54,0.14,0.39),
				Vector3(0.86,0.112,0.25),Vector3(0.944,0.091,0.18),Vector3(0.985,0.063,0.17),Vector3(1,0.005,0.15)]:
			var mitte := richtung*radius*ring.x + quer*0.064*ring.x*ring.x
			var u := quer.rotated(richtung,ring.z)
			var v := richtung.cross(u)*0.23
			var ecken := PackedVector3Array()
			for j in 10:
				var winkel := TAU*j/10.0
				ecken.append(mitte+(u*cos(winkel)+v*sin(winkel))*ring.y)
			if not vorher.is_empty():
				for j in 10:
					_bau._feld(vorher[j-1],ecken[j-1],ecken[j],vorher[j],ecken[j]+ecken[j-1]-mitte*2.0,
							GELB if ring.x>0.95 else DUNKEL)
			vorher = ecken


func _reifen(m: Vector3, r: float) -> void:
	# Ring mit abgerundeten Schultern und getrennter Nabe.
	for s: float in [-1.0,1.0]:
		var achse := Vector3.BACK*s*r
		var m1 := m+achse*0.17
		var m2 := m+achse*0.29
		_bau._stab(m,m1,r,REIFEN,r*0.99,24)
		_bau._stab(m1,m2,r*0.99,REIFEN,r*0.83,24)
		_bau._stab(m2,m+achse*0.32,r*0.83,REIFEN,r*0.54,24)
		_bau._stab(m+achse*0.32,m2,r*0.54,CHROM,r*0.37,24)
		_bau._stab(m2,m+achse*0.40,r*0.37,METALL,r*0.13,18)
		_bau._stab(m+achse*0.40,m+achse*0.42,r*0.13,DUNKEL,0.001)


func _fahrwerk() -> void:
	# Bei der Bodenneigung liegen die drei Reifenunterseiten auf y=0.
	var x := 1.16 if _typ==2 else 1.27
	var r := 0.41 if _stern else 0.345
	var y := (r-_mass.z-x*sin(NEIGUNG))/cos(NEIGUNG)
	for s: float in [-1.0,1.0]:
		var m := Vector3(x,y,s*_form.w)
		var ziel := _station(_form.w/(_mass.y*0.5),0)
		var achse := m+Vector3.BACK*s*r*0.45
		var lager := Vector3(x-0.31,ziel.w,s*_form.w*0.93)
		var stoss := achse.lerp(lager,0.41)
		_reifen(m,r)
		_bau._stab(m,achse,0.06,METALL)
		_bau._stab(achse,stoss,0.054,CHROM)
		_bau._stab(stoss,lager,0.074,_unten,0.096)
		_bau._stab(stoss,lager-Vector3.RIGHT*0.54,0.036,METALL)
		var a := achse + Vector3.BACK*s*0.03
		var b := lager + Vector3.BACK*s*0.07
		for seite: float in [-1.0,1.0]:
			_bau._feld(a+Vector3.RIGHT*0.11,a-Vector3.RIGHT*0.15,b-Vector3.RIGHT*0.32,b+Vector3.RIGHT*0.19,
					Vector3.BACK*seite,_unten if seite==s else METALL)
	var hinten := -_mass.x*0.445
	var sporn := Vector3(hinten,(0.148-_mass.z-hinten*sin(NEIGUNG))/cos(NEIGUNG),0.0)
	_reifen(sporn,0.148)
	for s: float in [-1.0,1.0]:
		var aufnahme := sporn+Vector3.BACK*s*0.063
		_bau._stab(aufnahme,Vector3(hinten+0.12,0.05,s*0.04),0.026,METALL,0.036)
