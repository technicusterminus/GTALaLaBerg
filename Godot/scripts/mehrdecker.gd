extends RefCounted
## Eigenbauten der Museumsstaffel. Länge und Spannweite nach den Sammlungen
## https://www.jonathanaereistorici.it/en/collezione/sopwith-camel/
## https://greatwarflyingmuseum.org/the-aircraft/fokker-dr-i/dr-i-description-and-specifications/
## +X zeigt zur Luftschraube, +Z zum rechten Flügel. Der Sporn bleibt fest.
const Bau := preload("res://scripts/flugmodell.gd")
const NEIGUNG := preload("res://scripts/jaeger_modell.gd").NEIGUNG
const NAMEN := ["Sopwith Camel", "Fokker Dr.I"]
const MASSE := [Vector4(5.71, 8.53, 1.39, 1.30), Vector4(5.77, 7.19, 1.53, 1.31)]
const FORM := [Vector4(0.43, 0.50, -0.41, 0.78), Vector4(0.43, 0.49, -0.49, 0.84)]
const HOLZ := Color("ae6833")
const LEDER := Color("613924")
const LEINEN := Color("ead6a9")
const MESSING := Color("c19650")
const GUMMI := Color("26272a")
const SEIL := Color("535252")
const ZINN := Color("97a2a3")
const BLECH := Color("393c3b")
const ROT := Color("a12920")
const OLIV := Color("575b39")
const HAUT := Color("c99470")

var _bau := Bau.new()
var _drei := false
var _m: Vector4
var _f: Vector4
var _lack: Color
var _nabe: float
var _heck: float


static func baue(eltern: Node3D, typ: int) -> Dictionary:
	var modell = new()
	return modell._aufbau(eltern, typ == 8)


func _aufbau(eltern: Node3D, drei: bool) -> Dictionary:
	_drei = drei
	_m = MASSE[int(drei)]
	_f = FORM[int(drei)]
	_lack = ROT if drei else OLIV
	_nabe = 1.79 if drei else 1.86
	_heck = _nabe + 0.14 - _m.x
	var zelle := Node3D.new()
	zelle.name = "Zelle"
	zelle.position.y = _m.z
	zelle.rotation.z = NEIGUNG
	eltern.add_child(zelle)
	var beine := SurfaceTool.new()
	var figur := SurfaceTool.new()
	for netz: SurfaceTool in [_bau._haut, _bau._glas, _bau._schraube, beine, figur]:
		netz.begin(Mesh.PRIMITIVE_TRIANGLES)
		netz.set_smooth_group(0)
	_bau._netz = _bau._haut
	_rumpf()
	_sternmotor()
	_kanzel()
	for s: float in [-1, 1]:
		for i in (3 if drei else 2):
			_fluegel(s, i)
		_streben(s)
		_leitwerk(s)
	_bau._abschluss(zelle, _bau._haut, "Bespannung", 0.54, 0.11)
	_bau._abschluss(zelle, _bau._glas, "Windschutz", 0.12, 0.1, true)
	_bau._netz = _bau._schraube
	_luftschraube()
	var prop := _bau._abschluss(zelle, _bau._schraube, "Holzluftschraube", 0.32, 0.17)
	prop.position.x = _nabe
	_bau._netz = beine
	_fahrwerk()
	var fahrwerk := _bau._abschluss(zelle, beine, "Festfahrwerk", 0.61, 0.15)
	_bau._netz = figur
	_besatzung()
	var pilot := _bau._abschluss(zelle, figur, "Pilot", 0.76, 0.03)
	pilot.hide()
	return {"zelle": zelle, "propeller": prop, "fahrwerk": fahrwerk, "pilot": pilot}


func _spant(a: Vector4, w: float) -> Vector3:
	var p := _bau._spant(a, w)
	# Die Fokker hat einen kantigeren, stoffbespannten Kastenrumpf.
	if _drei and a.x < 0.94:
		p.z = a.w * signf(cos(w)) * pow(absf(cos(w)), 0.48)
		p.y = a.y + a.z * signf(sin(w)) * pow(absf(sin(w)), 0.53)
	if absf(a.x - _f.z) < 0.49:
		p.y = minf(p.y, 0.315)
	return p


func _rumpf() -> void:
	var k := _f.z
	var ringe: Array[Vector4] = [
		Vector4(_heck + 0.04, 0.09, 0.024, 0.016), Vector4(_heck + 0.29, 0.10, 0.16, 0.058),
		Vector4(-2.87, 0.07, 0.21, 0.13), Vector4(-2.00, 0.04, 0.29, 0.23),
		Vector4(-1.80, 0.04, 0.31, 0.26), Vector4(k - 0.67, 0.02, 0.41, 0.36),
		Vector4(k - 0.47, 0.01, 0.44, 0.40), Vector4(k + 0.45, 0.0, _f.y, _f.x),
		Vector4(k + 0.63, 0.035, 0.50, 0.43), Vector4(0.74, 0, 0.50, 0.43),
		Vector4(_nabe - 0.69, 0, 0.46, 0.46), Vector4(_nabe - 0.66, 0, 0.515, 0.515),
		Vector4(_nabe - 0.25, 0, 0.515, 0.515), Vector4(_nabe - 0.18, 0, 0.47, 0.47),
		Vector4(_nabe - 0.19, 0, 0.414, 0.414)]
	for i in range(1, ringe.size()):
		for j in 24:
			var u := TAU * j / 24.0
			var v := TAU * (j + 1) / 24.0
			var n := Vector3(0, sin((u + v) * 0.5), cos((u + v) * 0.5))
			var ton := LEINEN if n.y < -0.49 else _lack
			if i == 4:
				ton = LEINEN
			if i >= 11:
				ton = ROT if _drei else ZINN
			if i == 14:
				n = Vector3.RIGHT
			var a := _spant(ringe[i - 1], u)
			var b := _spant(ringe[i - 1], v)
			_bau._feld(a, b, _spant(ringe[i], v), _spant(ringe[i], u), n, ton)
			if i in [6, 12, 13]:
				_bau._stab(a, b, 0.007, BLECH, -1, 4)


func _sternmotor() -> void:
	var mitte := Vector3(_nabe - 0.43, 0, 0)
	_bau._stab(mitte, mitte + Vector3.RIGHT * 0.01, 0.513, GUMMI, 0.001, 24)
	for i in 9:
		var r := Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 9.0)
		var p := mitte + Vector3.RIGHT * 0.112
		_bau._stab(p + r * 0.10, p + r * 0.46, 0.048, BLECH, 0.072, 8)
		for j in 4:
			var a := p + r * (0.25 + 0.042 * j)
			_bau._stab(a, a + r * 0.016, 0.078, ZINN, -1, 8)
		_bau._stab(p + Vector3.RIGHT * 0.091, p + r * 0.42 + Vector3.RIGHT * 0.071, 0.011, MESSING, -1, 5)
	_bau._stab(mitte, Vector3(_nabe, 0, 0), 0.155, ZINN, 0.074, 20)
	for s: float in [-1, 1]:
		var a := Vector3(0.25, 0.495, 0.155 * s)
		_bau._stab(a, a + Vector3.RIGHT * 0.44, 0.064, BLECH, 0.061, 8)
		_bau._stab(a + Vector3.RIGHT * 0.41, a + Vector3.RIGHT * 1.14, 0.039, GUMMI, 0.029, 8)
		_bau._stab(a + Vector3.RIGHT * 1.08, a + Vector3.RIGHT * 1.15, 0.039, BLECH, 0.022, 8)


func _kanzel() -> void:
	var o := Vector3(_f.z, 0.32, 0)
	for i in 24:
		var u := TAU * i / 24.0
		var v := TAU * (i + 1) / 24.0
		var a := o + Vector3(0.423 * cos(u), 0, 0.272 * sin(u))
		var b := o + Vector3(0.423 * cos(v), 0, 0.272 * sin(v))
		_bau._stab(a, b, 0.028, LEDER, -1, 6)
		_bau._feld(a, b, b.lerp(o, 0.995), a.lerp(o, 0.995), Vector3.UP, GUMMI)
	_bau._stab(o + Vector3(-0.25, 0, 0), o + Vector3(-0.30, 0.19, 0), 0.18, LEDER, 0.12)
	_bau._stab(o + Vector3(0.27, 0, 0), o + Vector3(0.17, 0.20, 0), 0.018, BLECH, 0.026)
	for s: float in [-1, 1]:
		var a := o + Vector3(0.54, 0.12, 0)
		var b := o + Vector3(0.34, 0.02, s * 0.255)
		var c := o + Vector3(0.28, 0.32, s * 0.195)
		var d := o + Vector3(0.42, 0.39, 0)
		_bau._netz = _bau._glas
		_bau._feld(a, b, c, d, Vector3.RIGHT, Bau.GLAS)
		_bau._netz = _bau._haut
		_bau._stab(b, c, 0.014, MESSING)
		_bau._stab(c, d, 0.014, MESSING)
		if s > 0:
			_bau._stab(a, d, 0.012, MESSING)


func _besatzung() -> void:
	var o := Vector3(_f.z - 0.084, 0.32, 0)
	_bau._stab(o, o + Vector3.UP * 0.25, 0.153, LEDER, 0.186, 14)
	_bau._stab(o + Vector3.UP * 0.25, o + Vector3.UP * 0.31, 0.186, LEDER, 0.092, 14)
	_bau._stab(o + Vector3.UP * 0.29, o + Vector3.UP * 0.37, 0.13, LEINEN, 0.111, 14)
	var kopf := o + Vector3(0.034, 0.465, 0)
	_bau._stab(kopf - Vector3.UP * 0.13, kopf + Vector3.UP * 0.038, 0.073, HAUT, 0.124, 14)
	_bau._stab(kopf + Vector3.UP * 0.027, kopf + Vector3.UP * 0.112, 0.132, LEDER, 0.105, 16)
	_bau._stab(kopf + Vector3.UP * 0.112, kopf + Vector3.UP * 0.15, 0.105, LEDER, 0.002, 16)
	_bau._stab(kopf + Vector3(0.09, 0.004, 0), kopf + Vector3(0.145, -0.028, 0), 0.023, HAUT, 0.015)
	for s: float in [-1, 1]:
		var auge := kopf + Vector3(0.095, 0.027, 0.056 * s)
		_bau._stab(auge, auge + Vector3.RIGHT * 0.035, 0.050, MESSING, 0.043, 10)
		_bau._stab(auge + Vector3.RIGHT * 0.035, auge + Vector3.RIGHT * 0.048, 0.043, BLECH, 0.001, 10)
		_bau._stab(kopf + Vector3(-0.055, 0.062, 0.07 * s), kopf + Vector3(-0.055, -0.09, 0.083 * s), 0.075, LEDER, 0.049)
		var ellenbogen := o + Vector3(0.12, 0.054, s * 0.20)
		_bau._stab(o + Vector3(0, 0.23, s * 0.133), ellenbogen, 0.076, LEDER, 0.058)
		_bau._stab(ellenbogen, o + Vector3(0.27, 0.17, 0.024 * s), 0.058, LEDER, 0.043)
		_bau._stab(o + Vector3(0.26, 0.17, 0.024 * s), o + Vector3(0.31, 0.21, 0.019 * s), 0.048, GUMMI, 0.032)


## Gleiche Profilstationen wie bei den übrigen Maschinen. Die Camel trägt
## V-Stellung nur unten, der Dreidecker wird von unten nach oben breiter.
func _fluegel(s: float, ebene: int) -> void:
	var halb := _m.y * 0.5
	var x := 0.25 + 0.30 * ebene
	var y := -0.39 + 1.34 * ebene
	var tiefe := 1.39
	if _drei:
		halb -= (2 - ebene) * 0.37
		x = 0.16 + 0.28 * ebene
		y = -0.48 + 0.80 * ebene + (0.02 if ebene == 2 else 0.0)
		tiefe = 1.02 if ebene != 2 else 1.14
	var stationen: Array[Vector4] = []
	for t: float in [0, 0.09, 0.16, 0.27, 0.38, 0.49, 0.60, 0.71, 0.82, 0.91, 0.96, 0.986, 0.998, 1]:
		var rand := sqrt(maxf(0.0, 1.0 - pow(t, 38.0 if _drei else 16.0)))
		var breite := maxf(0.008, tiefe * rand)
		if t < 0.16 and ebene > 0:
			breite -= (0.16 - t) * 1.73
		var h := y + (t * 0.31 if not _drei and ebene == 0 else 0.0)
		stationen.append(Vector4(t * halb, x + tiefe * rand * 0.5, breite, h))
	_profil(stationen, s, 0)


func _profil(stationen: Array[Vector4], s: float, art: int) -> void:
	for i in range(1, stationen.size()):
		var a := stationen[i - 1]
		var b := stationen[i]
		for j in 32:
			var p := _bau._profil(a, s, art, j)
			var q := _bau._profil(b, s, art, j)
			var r := _bau._profil(b, s, art, j + 1)
			var u := _bau._profil(a, s, art, j + 1)
			var n := Vector3.BACK if art == 2 else Vector3.UP
			var ton := _lack if j < 16 or art == 2 else (ROT.darkened(0.15) if _drei else LEINEN)
			if art == 0 and i in [8, 10]:
				ton = LEINEN if _drei else Color("b88638")
			if art == 2 and not _drei:
				ton = LEINEN if j in range(10, 23) else ROT
			if j in range(12, 20):
				ton = ton.darkened(0.092)
			_bau._feld(p, q, r, u, n if j < 16 else -n, ton)
			if j == 12 and (art != 0 or i > 5):
				_bau._stab(p, q, 0.005, SEIL, -1, 4)
			if art == 0 and i in range(3, 10) and j in range(2, 13, 2):
				_bau._stab(p, _bau._profil(a, s, art, j + 2), 0.005, ton.lightened(0.11), -1, 4)


func _leitwerk(s: float) -> void:
	var waagrecht: Array[Vector4] = []
	var senkrecht: Array[Vector4] = []
	for t: float in [0, 0.16, 0.35, 0.58, 0.78, 0.90, 0.97, 1.0]:
		var r := sqrt(maxf(0, 1.0 - t * t))
		var tiefe := 1.32 * (1.0 - 0.79 * t if _drei else r)
		waagrecht.append(Vector4(t * 1.38, _heck + 0.12 + tiefe + t * 0.10, maxf(0.012, tiefe), 0.135))
		var b := 0.89 * sqrt(maxf(0, 1.0 - pow(1.89 * t - 0.89, 2))) if _drei else (1.3 - t * 0.58) * r
		senkrecht.append(Vector4(0.026 + t * 1.09, _heck + b + t * 0.074, maxf(0.012, b), 0))
	_profil(waagrecht, s, 1)
	_bau._stab(Vector3(_heck + 0.76, -0.049, 0), Vector3(_heck + 0.62, 0.135, 0.92 * s), 0.016, SEIL, -1, 5)
	if s > 0:
		_profil(senkrecht, 1, 2)


func _streben(s: float) -> void:
	if _drei:
		# Breiter I-Stiel statt äußerer Kreuzverspannung.
		var a := Vector3(0.16, -0.48, s * 2.33)
		var b := Vector3(0.72, 1.14, s * 2.33)
		for k in range(-2, 3):
			var d := Vector3.RIGHT * k * 0.038
			_bau._stab(a + d, b + d, 0.024, BLECH, -1, 6)
		for k: float in [-1, 1]:
			_bau._stab(Vector3(0.38 + k * 0.38, 0.24, s * 0.32), Vector3(0.76, 1.14, s * 0.72), 0.024, BLECH)
		_bau._stab(Vector3(0.21, -0.46, s * 2.54), Vector3(0.0, -0.81, s * 2.48), 0.026, HOLZ)
	else:
		for k: float in [-1, 1]:
			var unten := Vector3(0.25 + k * 0.42, -0.178, s * 2.90)
			var oben := Vector3(0.55 + k * 0.42, 0.95, s * 2.90)
			var fuss := Vector3(0.25 + k * 0.42, -0.34, s * 0.41)
			var kopf := Vector3(0.55 + k * 0.42, 0.95, s * 0.68)
			_bau._stab(unten, oben, 0.034, HOLZ, -1, 8)
			_bau._stab(fuss, oben, 0.006, SEIL, -1, 4)
			_bau._stab(kopf, unten, 0.006, SEIL, -1, 4)
			_bau._stab(Vector3(0.46 + k * 0.38, 0.23, s * 0.30), kopf, 0.027, HOLZ)
			_bau._stab(unten, Vector3(0.55 - k * 0.42, 0.95, s * 2.90), 0.006, SEIL, -1, 4)


func _fahrwerk() -> void:
	var x := 0.74
	var r := 0.35
	var y := (r - _m.z - x * sin(NEIGUNG)) / cos(NEIGUNG)
	var rad := Vector3(x, y, 0)
	var achse := Vector3.BACK * _f.w
	_bau._stab(rad - achse, rad + achse, 0.042, BLECH)
	for s: float in [-1, 1]:
		var m := rad + s * achse
		var p := m - Vector3.BACK * s * 0.09
		for k: float in [-1, 1]:
			var a := Vector3.BACK * k
			_bau._stab(m, m + a * 0.046, r, GUMMI, r - 0.018, 24)
			_bau._stab(m + a * 0.046, m + a * 0.051, r - 0.018, GUMMI, r - 0.056, 24)
			_bau._stab(m + a * 0.051, m + a * 0.098, r - 0.056, _lack, 0.041, 24)
			_bau._stab(m + a * 0.098, m + a * 0.11, 0.041, MESSING, 0.001, 12)
			_bau._stab(p, Vector3(0.53 + 0.66 * k, -0.28, 0.29 * s), 0.034, BLECH, 0.042)
		_bau._stab(p, Vector3(0.93, -0.31, -0.28 * s), 0.007, SEIL, -1, 4)
		if _drei:
			var mini: Array[Vector4] = [Vector4(0, x + 0.30, 0.67, y), Vector4(0.76, x + 0.30, 0.67, y)]
			_profil(mini, s, 1)
	# Die Spornkufe folgt derselben Aufstandsebene wie die Räder.
	var ende := _heck + 0.34
	var kufe := Vector3(ende, (0.037 - _m.z - ende * sin(NEIGUNG)) / cos(NEIGUNG), 0)
	_bau._stab(kufe, Vector3(ende + 0.35, 0.07, 0), 0.036, HOLZ, 0.054)
	_bau._stab(kufe, kufe + Vector3(-0.19, 0.07, 0), 0.036, BLECH, 0.026)


func _luftschraube() -> void:
	_bau._stab(Vector3(-0.07, 0, 0), Vector3(0.092, 0, 0), 0.125, HOLZ, 0.12, 20)
	_bau._stab(Vector3(0.092, 0, 0), Vector3(0.14, 0, 0), 0.12, MESSING, 0.002, 20)
	for s: float in [-1, 1]:
		var radial := Vector3.UP * s
		var alt := PackedVector3Array()
		for ring: Vector3 in [Vector3(0.04, 0.087, 0.76), Vector3(0.24, 0.066, 0.60),
				Vector3(0.55, 0.122, 0.36), Vector3(0.81, 0.115, 0.25), Vector3(0.93, 0.086, 0.18),
				Vector3(0.98, 0.056, 0.14), Vector3(1, 0.003, 0.09)]:
			var u := (Vector3.BACK * s).rotated(radial, ring.z)
			var v := radial.cross(u) * 0.26
			var o := radial * ring.x * _m.w
			var rand := PackedVector3Array()
			for j in 10:
				var a := TAU * j / 10.0
				rand.append(o + (cos(a) * u + sin(a) * v) * ring.y)
			if not alt.is_empty():
				for j in 10:
					var ton := MESSING if ring.x > 0.95 else (LEDER if j in [2, 7] else HOLZ)
					_bau._feld(alt[j - 1], rand[j - 1], rand[j], alt[j], rand[j] + rand[j - 1] - o * 2.0, ton)
			alt = rand
