extends RefCounted
## Wohnhof Ellighofen. Die lange Gasse in der Mitte führt vom Vorfeld
## geradewegs an die Ausgabe. Alle drei Veranden liegen auf Plattenhöhe.
const FICHTE := Color("bd9567")
const EICHE := Color("83583b")
const KALK := Color("e4dbbf")
const KIES := Color("968f7c")
const GRUEN := Color("3b594d")
const ZINK := Color("758588")
const EISEN := Color("303e40")
const ROT := Color("a74d31")
const GLAS := [Color("60838b"), Color("547079"), Color("6c898e"), Color("536971")]
const WAND := [Color("ddc596"), Color("8c9a81"), Color("b18b67")]
const DACH := [Color("86412e"), Color("475955"), Color("694337")]
const LICHT := Color("ffedc5")
const FILZ := [Color("596e61"), Color("566576"), Color("80836a")]

var _hof
var _rahmen := Transform3D.IDENTITY
var _nr := 0


static func baue(hof) -> void:
	var bau := new()
	bau._hof = hof
	bau._haus(Vector3(-224, 0.9, 59), 0.0, 0, 7)
	bau._haus(Vector3(-191, 0.9, 37), -PI * 0.5, 1, 9)
	bau._haus(Vector3(-190, 0.9, 85), PI * 0.5, 2, 7)
	bau._rahmen = Transform3D(Basis.IDENTITY, Vector3(-200, 0.9, 59))
	bau._freisitz()


## Die Längsseite mit dem Eingang liegt im Hauskoordinatensystem bei x = 6.
func _teil(p: Vector3, m: Vector3, ton: Color, nah := false) -> void:
	_hof._teil(_rahmen * p, m, ton, _hof.NAH if nah else _hof.BAU, _rahmen.basis)


func _box(p: Vector3, m: Vector3, hindernis := true) -> void:
	_hof._box(_rahmen * p, (_rahmen.basis * m).abs(), hindernis)


func _tafel(wort: String, p: Vector3, breite: float, mass: float) -> void:
	_teil(p, Vector3(0.085, 0.46, breite), GRUEN)
	var schild := Label3D.new()
	schild.text = wort
	schild.font_size = 100
	schild.pixel_size = mass
	schild.modulate = KALK
	schild.outline_size = 0
	schild.double_sided = false
	schild.visibility_range_end = 96.0
	schild.transform = _rahmen * Transform3D(Basis(Vector3.UP, PI * 0.5), p + Vector3.RIGHT * 0.05)
	_hof.add_child(schild)


func _haus(p: Vector3, winkel: float, nr: int, felder: int) -> void:
	_nr = nr
	_rahmen = Transform3D(Basis(Vector3.UP, winkel), p)
	var ende := 2.0 * felder
	_teil(Vector3.ZERO, Vector3(11.9, 0.026, 2 * ende), KIES if nr == 0 else EICHE)
	_teil(Vector3.UP * 3.49, Vector3(12, 0.12, 2 * ende), KALK)
	_box(Vector3.UP * 3.49, Vector3(12, 0.12, 2 * ende), false)
	Wetter.regenschutz(_hof, _rahmen * Vector3.UP * 3.49,
			(_rahmen.basis * Vector3(12.4, 0.32, 2 * ende + 0.4)).abs())
	for s: float in [-1, 1]:
		for i in felder:
			var z := 2.0 - ende + i * 4
			if z == 0 and s > 0:
				_eingang()
			else:
				_fenster(s, z, i)
		_giebel(s, ende)
		_dach(s, ende)
		for z: float in [-ende + 1.8, -5.3, 5.3, ende - 1.8]:
			var licht := Vector3(2.6 * s, 3.36, z)
			_teil(licht, Vector3(1.38, 0.14, 0.31), EISEN)
			_hof._teil(_rahmen * (licht - Vector3.UP * 0.08), Vector3(1.29, 0.04, 0.24), LICHT,
					_hof.LICHTER, _rahmen.basis)
	_veranda()
	if nr == 0:
		_kantine()
	else:
		_stube(ende)


func _fenster(s: float, z: float, i: int) -> void:
	var x := 5.85 * s
	_box(Vector3(x, 1.72, z), Vector3(0.30, 3.44, 4))
	_teil(Vector3(x, 0.19, z), Vector3(0.34, 0.38, 4), KIES)
	_teil(Vector3(x, 0.68, z), Vector3(0.30, 0.60, 4), WAND[_nr])
	_teil(Vector3(x, 3.04, z), Vector3(0.30, 0.80, 4), WAND[_nr])
	for k: float in [-1, 1]:
		_teil(Vector3(x, 1.81, z + k * 1.57), Vector3(0.30, 1.66, 0.86), WAND[_nr])
		_teil(Vector3(x, 1.81, z + k * 1.11), Vector3(0.21, 1.66, 0.07), KALK)
		if _nr == 1 and (i % 3 != 1):
			_teil(Vector3(s * 6.05, 1.81, z + k * 1.54), Vector3(0.085, 1.63, 0.70), GRUEN)
			for y: float in [1.21, 2.41]:
				_teil(Vector3(s * 6.10, y, z + k * 1.54), Vector3(0.04, 0.068, 0.68), EISEN, true)
	_hof._teil(_rahmen * Vector3(x, 1.81, z), Vector3(0.048, 1.66, 2.24),
			GLAS[posmod(i + _nr + int(s), 4)], _hof.GLASFELD, _rahmen.basis)
	_teil(Vector3(x, 1.81, z), Vector3(0.17, 1.66, 0.074), KALK)
	_teil(Vector3(x, 2.26, z), Vector3(0.16, 0.065, 2.22), KALK)
	_teil(Vector3(x, 0.98, z), Vector3(0.46, 0.082, 2.49), ZINK)
	_teil(Vector3(s * 6.008, 1.91, z - 1.955), Vector3(0.073, 3.06, 0.09), EICHE)
	if _nr == 2:
		for j in 3:
			_teil(Vector3(s * 6.011, 0.50 + j * 0.18, z), Vector3(0.024, 0.025, 3.95), EICHE, true)


func _eingang() -> void:
	# Die geöffneten Türflügel stehen an der Laibung. Keine Schwelle.
	for s: float in [-1, 1]:
		var rand := Vector3(5.85, 1.72, s * 1.79)
		_teil(rand, Vector3(0.30, 3.44, 0.42), WAND[_nr])
		_box(rand, Vector3(0.30, 3.44, 0.42))
		var tuer := Vector3(6.76, 1.29, s * 1.58)
		_teil(tuer, Vector3(1.53, 2.58, 0.09), GRUEN)
		_box(tuer, Vector3(1.53, 2.58, 0.09))
		_teil(tuer + Vector3.UP * 0.45, Vector3(1.24, 1.24, 0.11), GLAS[0])
		_teil(tuer + Vector3(0.60, -0.21, 0), Vector3(0.07, 0.31, 0.25), FICHTE, true)
	_teil(Vector3(5.85, 3.02, 0), Vector3(0.30, 0.84, 3.16), WAND[_nr])
	_box(Vector3(5.85, 3.02, 0), Vector3(0.30, 0.84, 3.16), false)


func _veranda() -> void:
	var breite: float = [15.0, 12.0, 10.0][_nr]
	_teil(Vector3(7.46, 0.006, 0), Vector3(2.96, 0.025, breite), FICHTE)
	var dach := Vector3(7.46, 3.17, 0)
	var mass := Vector3(3.28, 0.14, breite + 0.55)
	var kipp := _rahmen.basis * Basis(Vector3.BACK, -0.11)
	_hof._teil(_rahmen * dach, mass, DACH[_nr], _hof.BAU, kipp)
	_hof._box(_rahmen * dach, mass, false, kipp)
	Wetter.regenschutz(_hof, _rahmen * dach, (_rahmen.basis * mass).abs())
	_teil(Vector3(8.76, 2.83, 0), Vector3(0.17, 0.24, breite), EICHE)
	_tafel(["KANTINE", "UNTERKUNFT  A", "UNTERKUNFT  B"][_nr], Vector3(8.89, 2.87, 0), 3.62, 0.0034)
	for s: float in [-1, 1]:
		var ende := breite * 0.5 - 0.12
		for z: float in [1.98, ende]:
			_teil(Vector3(8.76, 1.38, s * z), Vector3(0.17, 2.76, 0.17), EICHE)
		var laenge := ende - 1.98
		var mitte := s * (1.98 + laenge * 0.5)
		_box(Vector3(8.76, 0.54, mitte), Vector3(0.18, 1.08, laenge + 0.17))
		for y: float in [0.24, 1.04]:
			_teil(Vector3(8.76, y, mitte), Vector3(0.15, 0.08, laenge), EICHE)
		for i in range(1, ceili(laenge / 0.20)):
			_teil(Vector3(8.76, 0.64, s * (1.98 + i * 0.20)), Vector3(0.064, 0.78, 0.095), GRUEN, true)


func _giebel(s: float, ende: float) -> void:
	var z := (ende - 0.15) * s
	_teil(Vector3(0, 1.72, z), Vector3(11.4, 3.44, 0.30), WAND[_nr])
	_box(Vector3(0, 1.72, z), Vector3(11.4, 3.44, 0.30))
	var st: SurfaceTool = _hof._teile[_hof.BAU]
	st.set_color(EICHE)
	st.set_normal(_rahmen.basis.z * s)
	st.add_vertex(_rahmen * Vector3(-6.02 * s, 3.43, s * ende))
	st.add_vertex(_rahmen * Vector3(0, 5.61, s * ende))
	st.add_vertex(_rahmen * Vector3(6.02 * s, 3.43, s * ende))
	_teil(Vector3(0, 4.26, s * (ende + 0.04)), Vector3(1.76, 0.89, 0.10), EISEN)
	for i in 5:
		_teil(Vector3(0, 3.94 + i * 0.16, s * (ende + 0.10)), Vector3(1.65, 0.07, 0.12), ZINK, true)
	for k: float in [-1, 1]:
		_teil(Vector3(k * 3.28, 1.82, s * ende), Vector3(2.18, 1.62, 0.10), KALK)
		for j: float in [-1, 1]:
			_teil(Vector3(k * 3.28 + j * 0.52, 1.82, s * (ende + 0.06)), Vector3(0.96, 1.46, 0.04), GLAS[_nr])
		_teil(Vector3(k * 6.17, 1.71, s * (ende - 0.18)), Vector3(0.12, 3.42, 0.12), ZINK, true)


func _dach(s: float, ende: float) -> void:
	var neigung := _rahmen.basis * Basis(Vector3.BACK, -s * atan(0.35))
	var mitte := _rahmen * Vector3(3.24 * s, 4.476, 0)
	var mass := Vector3(6.94, 0.20, ende * 2 + 0.96)
	_hof._teil(mitte, mass, DACH[_nr], _hof.BAU, neigung)
	_hof._box(mitte, mass, false, neigung)
	_teil(Vector3(6.44 * s, 3.27, 0), Vector3(0.21, 0.17, mass.z), ZINK)
	if _nr == 0:
		# Aufgesetzter Lüftungsreiter über der Küche.
		_teil(Vector3(s * 0.58, 5.75, -5), Vector3(0.18, 0.84, 7.0), EISEN)
		for i in 4:
			_teil(Vector3(s * 0.69, 5.64 + i * 0.13, -5), Vector3(0.12, 0.056, 6.94), ZINK, true)
		if s > 0:
			_teil(Vector3(0, 6.22, -5), Vector3(1.83, 0.16, 7.38), GRUEN)
			_box(Vector3(0, 5.86, -5), Vector3(1.46, 0.84, 7.08), false)
			for z: float in [-8.44, -1.56]:
				_teil(Vector3(0, 5.76, z), Vector3(1.18, 0.86, 0.12), EICHE)
	else:
		var kamin := Vector3(s * 1.42, 5.56, s * (ende - 4.6))
		_teil(kamin, Vector3(0.61, 1.39, 0.82), ROT)
		_teil(kamin + Vector3.UP * 0.66, Vector3(0.80, 0.14, 1.02), KIES)
		_box(kamin, Vector3(0.64, 1.46, 0.86), false)
		if _nr == 2:
			for z: float in [-4, 0, 4]:
				var ort := mitte + neigung * Vector3(0, 0.12, z)
				_hof._teil(ort, Vector3(1.76, 0.12, 2.32), ZINK, _hof.BAU, neigung)
				_hof._teil(ort + neigung.y * 0.07, Vector3(1.59, 0.05, 2.13), GLAS[0], _hof.GLASFELD, neigung)


func _kantine() -> void:
	# An der Ausgabe bleibt hinter dem Tresen eine eigene Arbeitsgasse.
	_box(Vector3(-3.43, 0.50, 0), Vector3(0.94, 1.0, 5.4))
	_teil(Vector3(-3.43, 0.49, 0), Vector3(0.78, 0.94, 5.3), GRUEN)
	_teil(Vector3(-3.43, 0.97, 0), Vector3(0.94, 0.08, 5.4), ZINK)
	_teil(Vector3(-3.43, 1.72, 0), Vector3(0.94, 0.12, 5.4), EISEN)
	for z: float in [-2.57, 2.57]:
		_teil(Vector3(-3.35, 1.35, z), Vector3(0.06, 0.70, 0.06), ZINK)
		_teil(Vector3(-3.43, 2.55, z), Vector3(0.038, 1.76, 0.038), EISEN)
	_tafel("ESSENSAUSGABE", Vector3(-3.46, 2.46, 0), 3.78, 0.0031)
	for i in 5:
		var ort := Vector3(-3.44, 1.06, -1.94 + i * 0.82)
		_teil(ort, Vector3(0.57, 0.10, 0.69), EISEN)
		_teil(ort + Vector3.UP * 0.04, Vector3(0.50, 0.04, 0.62), [EICHE, ROT, FICHTE, GRUEN, KALK][i], true)
	for i in 8:
		_teil(Vector3(-3.42, 1.026 + 0.026 * i, 2.10), Vector3(0.43, 0.022, 0.54), KALK, true)
	_box(Vector3(-5.30, 0.54, 0), Vector3(0.74, 1.08, 5.40))
	_teil(Vector3(-5.30, 0.53, 0), Vector3(0.74, 1.06, 5.40), ZINK)
	for i in 6:
		var z := -2.25 + 0.90 * i
		_teil(Vector3(-4.92, 0.55, z), Vector3(0.04, 0.92, 0.85), KALK)
		_teil(Vector3(-4.88, 0.84, z), Vector3(0.056, 0.048, 0.38), EISEN, true)
	for s: float in [-1, 1]:
		for x: float in [-2.50, 2.65]:
			_tisch(Vector3(x, 0, s * 5.18))
			_tisch(Vector3(x, 0, s * 10.60))
		_teil(Vector3(0, 3.30, s * 11.6), Vector3(11.42, 0.23, 0.18), EICHE)
		_teil(Vector3(0, 3.30, s * 3.24), Vector3(11.42, 0.23, 0.18), EICHE)


func _tisch(p: Vector3) -> void:
	_box(p + Vector3.UP * 0.39, Vector3(0.92, 0.78, 2.80))
	_teil(p + Vector3.UP * 0.74, Vector3(0.92, 0.08, 2.80), FICHTE)
	for s: float in [-1, 1]:
		var bank := p + Vector3(s * 0.91, 0.44, 0)
		_box(bank - Vector3.UP * 0.20, Vector3(0.43, 0.48, 2.72))
		_teil(bank, Vector3(0.43, 0.08, 2.72), EICHE)
		for t: float in [-1, 1]:
			_teil(p + Vector3(s * 0.32, 0.36, t * 1.08), Vector3(0.082, 0.72, 0.082), GRUEN)
			_teil(bank + Vector3(0, -0.22, t * 1.08), Vector3(0.34, 0.44, 0.07), GRUEN)
	_teil(p + Vector3.UP * 0.81, Vector3(0.26, 0.06, 0.33), EICHE, true)
	for i in 2:
		_teil(p + Vector3(0, 0.90, 0.064 - i * 0.128), Vector3(0.09, 0.14, 0.09), ROT if i == 0 else KALK, true)


func _stube(ende: float) -> void:
	_tafel("STUBENDIENST", Vector3(-5.62, 2.33, 0), 2.28, 0.0023)
	_teil(Vector3(-5.61, 1.54, 0), Vector3(0.11, 1.09, 2.18), EICHE)
	for i in 4:
		_teil(Vector3(-5.54, 1.55, -0.74 + i * 0.49), Vector3(0.04, 0.72, 0.43), KALK, true)
	for s: float in [-1, 1]:
		if _nr == 2:
			_tisch(Vector3(2.84 * s, 0, 8.53))
		for i in range(1, int(ende / 4)):
			for t: float in [-1, 1]:
				if _nr == 2 and t > 0 and i > 1:
					continue
				var ort := Vector3(s * 4.48, 0, 4.0 * i * t)
				_bett(ort - Vector3.BACK * 0.53, s, posmod(i + int(t), 3))
				var spind := ort + Vector3(0.80 * s, 0.98, 1.26)
				_teil(spind, Vector3(0.73, 1.96, 0.99), GRUEN)
				_box(spind, Vector3(0.73, 1.96, 0.99))
				_teil(spind - Vector3.RIGHT * s * 0.38, Vector3(0.037, 1.83, 0.88), FILZ[0], true)
				_teil(spind + Vector3(-s * 0.42, 0.56, 0), Vector3(0.048, 0.13, 0.27), KALK, true)
				_teil(spind + Vector3(-s * 0.44, -0.06, -0.28), Vector3(0.07, 0.22, 0.066), EISEN, true)


func _bett(p: Vector3, s: float, muster: int) -> void:
	var doppel := _nr == 1
	var h := 2.04 if doppel else 0.73
	_box(p + Vector3.UP * (h * 0.5), Vector3(2.08, h, 0.92))
	for a: float in [-1, 1]:
		for b: float in [-1, 1]:
			_teil(p + Vector3(a * 1.00, h * 0.5, b * 0.43), Vector3(0.062, h, 0.062), EISEN)
	for i in (2 if doppel else 1):
		var ort := p + Vector3.UP * (0.32 + i * 1.18)
		_teil(ort, Vector3(2.06, 0.12, 0.91), EISEN)
		_teil(ort + Vector3.UP * 0.14, Vector3(1.95, 0.16, 0.86), KALK)
		_teil(ort + Vector3(-0.22 * s, 0.20, 0), Vector3(1.47, 0.11, 0.88), FILZ[muster])
		_teil(ort + Vector3(0.71 * s, 0.27, 0), Vector3(0.39, 0.11, 0.66), KALK)
	if doppel:
		for i in 5:
			_teil(p + Vector3(-s, 0.47 + 0.31 * i, 0), Vector3(0.05, 0.056, 0.86), ZINK, true)
		_teil(p + Vector3(0, 1.96, 0.43), Vector3(2.03, 0.06, 0.06), EISEN)


func _freisitz() -> void:
	# Die Seitenplätze halten die Sichtachse zur Kantine und die beiden
	# Wege zu den Schlafhäusern frei. Querlatten werfen schmale Schatten.
	for s: float in [-1, 1]:
		var p := Vector3(-7.65, 0, 8.0 * s)
		_teil(p, Vector3(8.13, 0.025, 5.80), KIES)
		for a: float in [-1, 1]:
			_tisch(p + Vector3(1.91 * a, 0, 0))
			for b: float in [-1, 1]:
				var pfosten := p + Vector3(3.76 * a, 1.36, 2.59 * b)
				_teil(pfosten, Vector3(0.16, 2.72, 0.16), EICHE)
				_box(pfosten, Vector3(0.16, 2.72, 0.16))
			_teil(p + Vector3(0, 2.72, a * 2.59), Vector3(8.14, 0.21, 0.15), EICHE)
		for i in 14:
			_teil(p + Vector3(-3.90 + 0.60 * i, 2.89, 0), Vector3(0.16, 0.16, 5.94), FICHTE)
