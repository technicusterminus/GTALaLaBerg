extends Node3D
## Spielfiguren der 102. Modellmaße in cm, Blickrichtung +Z.
## Pro beweglichem Teil entsteht genau eine Oberfläche mit Vertexfarben.

const TINTE := "372535"
const LEINEN := "ffebc5"
const MESSING := "ffc466"
const KORALLE := "df4e38"
const SOHLE := "2a2734"
const SEITEN := [-1.0, 1.0]

var _wer: String
var _fell: String
var _haut: String
var _jacke: String
var _hose: String
var _saum: String
var _iris: String
var _huefte: Vector2
var _schulter: Vector2
var _arm: float
var _breite: float
var _bein: float
var _knochel: float
var _gesicht: float
var _auge: Vector3
var _blick: float
var _zeit: float
var _phase := 0.0
var _gang := 0.0
var _tragen := 0.0

var _figur := Node3D.new()
var _rumpf: MeshInstance3D
var _kopf: MeshInstance3D
var _augen: MeshInstance3D
var _schwanz: MeshInstance3D
var _beine: Array[MeshInstance3D] = []
var _arme: Array[MeshInstance3D] = []

# Nur beim Aufbau benötigt. Die Einheitskugeln werden für alle Figuren geteilt.
static var _kugeln := {}
static var _stoff: StandardMaterial3D
var _stueck: MeshInstance3D
var _punkte := PackedVector3Array()
var _normalen := PackedVector3Array()
var _farben := PackedColorArray()
var _index := PackedInt32Array()


func baue(wer: String, pendler:=0) -> void:
	_wer = wer.capitalize()
	match _wer:
		"Tobi":
			_palette("985033", "e7ae76", "24646b", "303d51", "66a59b", "b77835")
			_masse(13.5, 54, 31, 104, 24, 10.4, 135, 11, 2, 25.6, 4.65)
		"Basti":
			_palette("91412b", "ffbc83", "ca3e29", "304961", "ffc05a", "95632b")
			_masse(7.5, 38, 15, 69, 17.2, 5.45, 90, 7.3, 1, 18.6, 3.55)
		"Bini":
			_palette("633535", "eeb17d", "287c78", "453556", "a7d6bc", "488473")
			_masse(7, 37, 14, 66, 16, 5.2, 86.5, 7, 1, 18.6, 3.45)
		"Oda":
			_palette("784533", "f7cc96", "488ca4", "34475e", "b3dee0", "7f8e49")
			_masse(8.6, 43, 16, 73, 17, 5.65, 97, 8, 1, 16.7, 3.52)
		"Susn":
			_palette("586578", "fff0cf", "d6872e", "33364c", "ffbf5b", "c49235")
			_masse(6.7, 46, 13.5, 76, 15.5, 4.9, 94, 7.8, 1, 15.5, 3.8)
		"Zenta":
			_palette("c4c6cc", "edb08b", "8f4658", "49405e", "efad91", "467083")
			_masse(9, 54, 20, 91, 23, 7.1, 114, 6.1, 0, 15.2, 2.85)
		"Pia":
			_palette("602f2f", "cc835e", "355774", "28334a", "6388a0", "446257")
			_masse(8.6, 75, 18.5, 119.5, 23.8, 6.1, 139, 5.7, 0, 13.9, 2.8)
		_:
			push_error("Unbekannte Figur der 102: " + wer)
			return

	if pendler>0:
		_jacke=["5b676c","973f32","31535b","885670","186571"][(pendler-1)%5]
		_saum=["b7d3a8","ffc270","70bfb1","eac59c","e9ba8a"][(pendler-1)%5]
		_fell=["623829","764830","ac7040","918d8c","633a28"][(pendler-1)%5]
	if not _stoff:
		_stoff = StandardMaterial3D.new()
		_stoff.vertex_color_use_as_albedo = true
		_stoff.vertex_color_is_srgb = true
		_stoff.roughness = 0.84
	_figur.name = _wer
	_figur.scale = Vector3.ONE * 0.01
	add_child(_figur)
	_rumpf = _teil(_figur, "Rumpf")
	match _wer:
		"Tobi": _koch()
		"Basti", "Bini", "Susn", "Oda": _jacken()
		"Pia", "Zenta": _frauen()
	_kopf = _teil(_rumpf, "Kopf", Vector3(0, _gesicht, 4 if _wer == "Zenta" else 1))
	match _wer:
		"Tobi": _baer()
		"Basti", "Bini": _affe()
		"Susn": _katze()
		"Oda": _otter()
		"Zenta", "Pia": _mensch()
	_gesichtszuege()
	_augen = _teil(_kopf, "Augen", Vector3.UP * _auge.y)
	_augenpaar()
	_schweif()
	for s: float in SEITEN:
		_glieder(s)
	_abschluss()
	belebe(0.0, 0.0, false)


func _palette(fell: String, haut: String, jacke: String, hose: String, saum: String, iris: String) -> void:
	_fell = fell
	_haut = haut
	_jacke = jacke
	_hose = hose
	_saum = saum
	_iris = iris


func _masse(hx: float, hy: float, sx: float, sy: float, arm: float, breite: float,
		gesicht: float, ax: float, ay: float, az: float, blick: float) -> void:
	_huefte = Vector2(hx, hy)
	_schulter = Vector2(sx, sy)
	_arm = arm
	_breite = breite
	_knochel = hx * 0.7
	_bein = (hy - _knochel) * 0.508
	_gesicht = gesicht
	_auge = Vector3(ax, ay, az)
	_blick = blick
	_zeit = fmod(gesicht * 0.64, 5.0)


func _teil(eltern: Node3D, titel: String, p := Vector3.ZERO) -> MeshInstance3D:
	_abschluss()
	_stueck = MeshInstance3D.new()
	_stueck.name = titel
	_stueck.position = p
	eltern.add_child(_stueck)
	return _stueck


func _abschluss() -> void:
	if _punkte.is_empty():
		return
	var daten := []
	daten.resize(Mesh.ARRAY_MAX)
	daten[Mesh.ARRAY_VERTEX] = _punkte
	daten[Mesh.ARRAY_NORMAL] = _normalen
	daten[Mesh.ARRAY_COLOR] = _farben
	daten[Mesh.ARRAY_INDEX] = _index
	var netz := ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, daten)
	netz.surface_set_material(0, _stoff)
	_stueck.mesh = netz
	_punkte = PackedVector3Array()
	_normalen = PackedVector3Array()
	_farben = PackedColorArray()
	_index = PackedInt32Array()


func _oval(f: String, x: float, y: float, z: float, a: float, b: float, c: float,
		neigung := 0.0, drehung := 0.0) -> void:
	var n := 24 if maxf(a, b) > 14 else (14 if maxf(a, b) > 3 else 10)
	if not _kugeln.has(n):
		var form := SphereMesh.new()
		form.radius = 1.0
		form.height = 2.0
		form.radial_segments = n
		form.rings = int(n * 0.5)
		_kugeln[n] = form.get_mesh_arrays()
	var daten: Array = _kugeln[n]
	var mitte := Vector3(x, y, z)
	var achsen := Basis(Vector3.UP, drehung) * Basis(Vector3.BACK, neigung)
	var r := Vector3(a, b, c)
	var start := _punkte.size()
	var farbe := Color(f)
	for p: Vector3 in daten[Mesh.ARRAY_VERTEX]:
		_punkte.append(mitte + achsen * (p * r))
		_normalen.append(achsen * (p / r).normalized())
		_farben.append(farbe.darkened(0.12 * maxf(0, -p.y)))
	for i: int in daten[Mesh.ARRAY_INDEX]:
		_index.append(start + i)


func _streifen(n: int) -> void:
	var i := _punkte.size() - 2 * (n + 1)
	for k in n:
		var a := i + k
		var b := a + n + 1
		_index.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))


# Aufeinanderfolgende Querschnitte mit Höhe, Breite, Tiefe und Versatz nach vorn.
# Über den Öffnungswinkel entstehen auch Schürzen, Taschen und Besätze.
func _schnitt(f: String, reihen: Array[Vector4], winkel := PI, x := 0.0,
		mitte := 0.0, n := 20) -> void:
	var farbe := Color(f)
	for i in reihen.size():
		var p := reihen[i]
		var d := reihen[mini(i + 1, reihen.size() - 1)] - reihen[maxi(i - 1, 0)]
		for j in n + 1:
			var a := mitte + winkel * (2.0 * j / n - 1.0)
			var u := sin(a)
			var v := cos(a)
			_punkte.append(Vector3(x + p.y * u, p.x, p.w + p.z * v))
			var quer := Vector3(p.y * v, 0, -p.z * u)
			var hoch := Vector3(d.y * u, d.x, d.w + d.z * v)
			_normalen.append(quer.cross(hoch).normalized())
			_farben.append(farbe.darkened(0.1 if i == 0 else 0.0))
		if i > 0:
			_streifen(n)


# Durchgehende, auch an den Biegungen geschlossene Kordel mit optionaler Spitze.
func _kordel(f: String, pfad: Array[Vector3], r: float, ende := -1.0) -> void:
	var u := Vector3.ZERO
	var farbe := Color(f)
	var n := 10 if r > 1.5 else 6
	for i in pfad.size():
		var t := (pfad[mini(i + 1, pfad.size() - 1)] - pfad[maxi(0, i - 1)]).normalized()
		if i == 0:
			u = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.BACK)
		u = u.slide(t).normalized()
		var v := u.cross(t)
		var breit := lerpf(r, ende if ende >= 0 else r, float(i) / (pfad.size() - 1))
		for j in n + 1:
			var a := TAU * j / n
			var normal := u * sin(a) + v * cos(a)
			_punkte.append(pfad[i] + normal * breit)
			_normalen.append(normal)
			_farben.append(farbe)
		if i > 0:
			_streifen(n)


func _bogen(f: String, a: Vector3, b: Vector3, c: Vector3, r: float, ende := -1.0) -> void:
	var pfad: Array[Vector3] = []
	for i in 9:
		var t := i * 0.125
		pfad.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
	_kordel(f, pfad, r, ende)


func _koch() -> void:
	_oval(_hose, 0, 54, 0, 30, 15, 23)
	_schnitt(_jacke, [Vector4(49, 18, 14, 0), Vector4(53, 29, 22, 1),
		Vector4(64, 34, 27, 2), Vector4(77, 35, 29, 3), Vector4(93, 33, 26, 2),
		Vector4(104, 30, 22, 0), Vector4(111, 21, 17, 0), Vector4(114, 12, 12, 0)])
	_oval(_fell, 0, 114, 0, 18, 14, 16)
	# Die zwei Schürzenteile folgen der Wölbung des Bauchs.
	_schnitt("efd9b7", [Vector4(39, 33, 27, 4), Vector4(49, 34, 27, 4),
		Vector4(65, 35, 28, 2), Vector4(75, 36, 30, 3)], 1.34)
	_schnitt(KORALLE, [Vector4(41, 33.6, 27.5, 4), Vector4(42.4, 33.8, 27.6, 4)], 1.34)
	_schnitt(LEINEN, [Vector4(72, 36, 30, 3), Vector4(78, 36, 30, 3),
		Vector4(93, 34, 27, 2), Vector4(103, 32, 23.6, 0)], 0.62)
	_schnitt("ecd6aa", [Vector4(71.5, 36, 30.7, 3), Vector4(76.5, 36.3, 31, 3)])
	_schnitt("dbb588", [Vector4(52, 33, 28, 4), Vector4(64, 35, 29, 2)], 0.37)
	_schnitt(LEINEN, [Vector4(54, 34, 28.5, 4), Vector4(65, 35, 30, 2)], 0.35)
	# Ein aufgesticktes Spiegelei auf der Brusttasche.
	_oval("fff9e2", -6, 88, 30.8, 6, 4.6, 1.35, -0.18, -0.15)
	_oval("ffad30", -6, 88.8, 32, 2.9, 2.8, 1.2)
	for s: float in SEITEN:
		_kordel(LEINEN, [Vector3(14*s, 100, 23), Vector3(17*s, 109, 15),
			Vector3(18*s, 112, 0), Vector3(16*s, 108, -15), Vector3(11*s, 101, -22),
			Vector3(0, 87, -26.4), Vector3(-12*s, 74, -25)], 2.6)
		_oval(MESSING, 14*s, 100, 23.7, 1.85, 1.85, 0.85)
		_bogen(LEINEN, Vector3(0, 74, -28), Vector3(s*20, 86, -29),
			Vector3(0, 72.5, -29), 1.9)
		_bogen("f3d9b1", Vector3(0, 75, -28), Vector3(s*6, 67, -29),
			Vector3(s*9, 57 + 3*s, -26), 2.6, 2.1)
	_oval("fff0d9", 0, 74, -29.8, 4.6, 3.6, 2.5)
	_oval(KORALLE, 0, 111.5, 0, 23.8, 5, 22)
	_oval("b63928", 0, 109, 21, 5, 4, 4)
	_oval(KORALLE, 4.2, 103.4, 24.7, 3, 8, 2, 0.55)


func _jacken() -> void:
	var katze := _wer == "Susn"
	var bini := _wer == "Bini"
	var h := _huefte.y
	var y := _schulter.y
	var w := _schulter.x
	var unten := h - (9 if katze else 1)
	_oval(_hose, 0, h, 0, w * 0.93, 8, w * 0.75)
	_oval(_fell, 0, y + 6, 0, w * 0.65, 12, 9.5)
	_schnitt(_jacke, [Vector4(unten, w+2, w*0.88, 0), Vector4(h+5, w+1, w*0.84, 0),
		Vector4(h+13, w-0.8, w*0.75, 0), Vector4(y-3, w+1, w*0.8, 0),
		Vector4(y+3, w-1, w*0.71, 0), Vector4(y+6, 7, 7, 0)])
	_schnitt(_saum, [Vector4(unten-0.5, w+2.2, w*0.91, 0),
		Vector4(unten+1.6, w+2, w*0.89, 0)])
	if _wer == "Oda":
		_oval(_saum, 0, y+4, 0, 12.5, 3.4, 12)
		_oval(LEINEN, 0, y+5, 0, 10.1, 3.6, 11)
		for s: float in SEITEN:
			_kordel(_saum, [Vector3(s*7, y+3, 10), Vector3(0, y-7, 13)], 1.15)
		_schnitt("76b6be", [Vector4(h+5, 17.6, 14, 0), Vector4(h+15, 16.9, 13, 0)], 0.34, 0, 0.49)
		_oval(LEINEN, -8.3, y-8, 11.6, 4.5, 2.8, 0.8, -0.07, -0.34)
		_oval("467c86", -8.7, y-8, 12.3, 2.8, 0.7, 0.41, -0.07, -0.34)
		return
	_kordel("382d3a", [Vector3(0, unten+1, w*0.9), Vector3(0, h+5, w*0.84),
		Vector3(0, h+13, w*0.75), Vector3(0, y-3, w*0.8), Vector3(0, y+5, 8.6)], 0.68)
	_oval(MESSING, 0, y-5, w*0.8 + 0.4, 0.96, 1.62, 0.72)
	for s: float in SEITEN:
		_bogen(_saum, Vector3(5*s, h+3, w*0.8), Vector3(9*s, h+6, w*0.71),
			Vector3(11*s, h+9, w*0.49), 0.7)
	if bini:
		# Lederriemen und Umhängetasche mit eingestecktem Bleistift.
		_oval(MESSING, 0, y+4, 0, 13, 3.6, 12)
		for s: float in SEITEN:
			_kordel("803d31", [Vector3(-10, y+5, 0), Vector3(-9, y+1, s*9),
				Vector3(-3, y-6, s*11.6), Vector3(4, h+12, s*10.4),
				Vector3(10, h+6, s*9.5), Vector3(14, h+2, s*6)], 1.7)
		_oval("85442e", 11.6, h, 7.6, 8.2, 7.9, 4.3, -0.15, 0.44)
		_oval("b96937", 13, h+3.1, 10.1, 7.7, 4.65, 2.6, -0.15, 0.44)
		_oval(MESSING, 14, h+1.4, 12.2, 1.6, 1.6, 0.9)
		_kordel("ffc952", [Vector3(7, h+5, 12), Vector3(5, h+15, 13)], 0.63)
		_oval("ec7771", 5, h+15, 13, 0.74, 1, 0.74)
	elif katze:
		_oval("982c42", 0, y+3, 0, 14.5, 5, 13.2, 0.1)
		_oval("ce4457", 0, y+5, 0, 15, 4, 13, -0.12)
		_oval("b32948", -8, y+2, -10, 4, 4, 3.6)
		_oval("cd414e", -5, y-7, -13.1, 3.8, 12, 2, 0.34)
		_oval("e95158", -10, y-4, -12.8, 3, 9, 1.8, -0.24)
		for s: float in SEITEN:
			_oval("875238", 5*s, y-5, 10, 2.7, 6, 1.5, -0.56*s, 0.24*s)
	else:
		# Kurzjacke mit Kapuze und zwei eingefassten Zugbändern.
		_oval("9c302a", 0, y-1, -8, 15.6, 9.6, 8.6)
		_oval("e1532b", 0, y+3, -8, 16, 5.2, 9)
		_oval("f7af3f", 0, y+4, 1, 13, 3.8, 11)
		for s: float in SEITEN:
			_bogen(LEINEN, Vector3(s*5, y+3, 10.5), Vector3(s*3, y-2, 13),
				Vector3(s*4, y-8+s, 12.2), 0.43)
			_oval(MESSING, s*4, y-8+s, 12.2, 0.78, 1.15, 0.64)


func _frauen() -> void:
	var zenta := _wer == "Zenta"
	var y := _schulter.y
	var h := _huefte.y
	var w := _schulter.x
	var unten := h - (5 if zenta else 20)
	_oval(_haut, 0, y+8, 1, 8.5, 14, 8)
	_oval(_hose, 0, h+1, 0, w, 9, 14)
	_schnitt(_jacke, [Vector4(unten, w+4, 17, 0), Vector4(h+1, w+3, 16, 0),
		Vector4(h+15, w, 14, 0), Vector4(y-8, w+1, 15, 1),
		Vector4(y, w, 12.5, 0), Vector4(y+6, 10, 9, 0)])
	_schnitt(_saum, [Vector4(unten, w+4.4, 17.3, 0), Vector4(unten+1, w+4.2, 17.4, 0)])
	if zenta:
		_oval("e5c4aa", 0, 58, 12.5, 20, 6, 21)
		_schnitt(LEINEN, [Vector4(59, 24, 18, 0), Vector4(70, 21, 16, 0),
			Vector4(83, 22, 16, 1), Vector4(91, 21, 13, 0)], 0.64)
		for s: float in SEITEN:
			_kordel(LEINEN, [Vector3(10*s, 86, 14), Vector3(s*12, 95, 6),
				Vector3(12*s, 96, 0), Vector3(s*11, 92, -11), Vector3(0, 69, -15)], 2.1)
		_schnitt("f2bb94", [Vector4(68, 22, 16.8, 0), Vector4(72, 22, 17, 0)])
		_oval("e48d71", 0, y+5, 2, 11.3, 2.9, 9.8)
	else:
		_oval("be3b37", 0, y+5, 0, 11, 7.8, 10.6)
		_schnitt("24394d", [Vector4(h+12, w+1, 15.2, 0), Vector4(h+17, w+0.9, 15.4, 0)])
		_oval(MESSING, 0, h+14.5, 15, 3.6, 2.4, 0.8)
		for s: float in SEITEN:
			_oval(_saum, s*7, y-6, 13, 4, 13.5, 2, -s*0.45, s*0.3)
			_oval(_saum, s*12, h+3, 13.2, 5.6, 1.3, 1.2, s*0.25, s*0.39)
			for i in 2:
				_oval(MESSING, s*3, y-16-i*6, 15.5-i*0.8, 1.05, 1.05, 0.65)
		_oval(LEINEN, 11, y-7, 15.1, 3.8, 1.8, 0.5, 0.05, 0.34)
		_oval("365c73", 11, y-7, 15.6, 2.6, 0.45, 0.32, 0.05, 0.34)


func _baer() -> void:
	for s: float in SEITEN:
		_oval("703b2c", 23*s, 21, -2, 10.8, 11.6, 6.5)
		_oval("bd7650", 23*s, 21, 1, 8.3, 8.8, 4)
		_oval("693532", 23*s, 21, 2.8, 6.4, 6.8, 3.1)
	_oval(_fell, 0, 0, 0, 32, 27, 27)
	for s: float in SEITEN:
		_oval(_fell, 19.5*s, -6.5, 6, 13, 11, 13)
		_oval("ae6037", 12*s, 5.3, 21.4, 10.6, 10.4, 4.65, -s*0.25, s*0.35)
		_oval("cd8656", 12*s, 11, 22.1, 6.8, 3.1, 2.6, -s*0.24, s*0.32)
		_oval("773827", 24*s, -11.2, 10.2, 7.3, 2.2, 6, s*0.46)
	# Weiche Schnauze mit einem dunklen Nasenrücken und zwei Mundwinkeln.
	_oval(_haut, 0, -9.3, 24.5, 17.4, 10.7, 11.4)
	_oval("3f2830", 0, -5.6, 35.1, 7.8, 4.95, 4.4)
	_oval("a56a58", -2.1, -3.5, 38.8, 2.3, 0.8, 0.54, 0.12)
	_kordel(TINTE, [Vector3(0, -7, 36), Vector3(0, -11, 35.7)], 0.63)
	for s: float in SEITEN:
		_bogen("60322b", Vector3(0,-11,35.7), Vector3(s*4,-14,35.1),
			Vector3(s*8.6,-11.2,34.1), 0.67, 0.38)
		for j in 3:
			_oval("aa643f", s*(9+j*1.6), -6.5-(j%2)*2.1, 34.2-j*0.74, 0.58, 0.55, 0.48)
	_oval("8a402a", 1, 25.8, 4.6, 10, 3.2, 6.5, 0.33)
	_oval("b46537", -3, 26.4, 4.1, 7, 2.6, 5, 0.58)


func _affe() -> void:
	var bini := _wer == "Bini"
	for s: float in SEITEN:
		_oval(_fell, 20.2*s, -0.5, -0.4, 8.8, 9.8, 5.3)
		_oval(_haut, 20.6*s, -0.6, 2.3, 6.75, 7.6, 3)
		_oval("bf6e56", 21.1*s, -0.4, 3.8, 4.6, 5, 2)
		_oval(_haut, 20.4*s, -2.3, 5, 2.45, 2.85, 1.35)
		if bini:
			_oval(MESSING, 22.4*s, -8.7, 2, 1.6, 2.1, 1.6)
	_oval(_fell, 0, 0, 0, 21.3, 18.8, 17.8)
	for s: float in SEITEN:
		_oval(_haut, 6.7*s, 1, 14.45, 9.8, 11.8, 4.64, -s*0.14, s*0.19)
		_oval("e58c70", s*11.7, -4, 17.3, 3.4, 1.85, 1, 0, s*0.25)
	_oval(_haut, 0, -7.5, 15.1, 13.45, 8.85, 8.38)
	_oval("be664a", 0, -4.3, 22.9, 3.3, 1.93, 1.5)
	for s: float in SEITEN:
		_oval("613337", s*1.3, -4.52, 24.1, 0.72, 0.55, 0.57, s*0.4)
	_bogen("75372e", Vector3(-5.4,-9,22.7), Vector3(0,-12.3,23.75),
		Vector3(6.7,-8.7 if bini else -7,22.44), 0.45, 0.29)
	if bini:
		_oval(_fell, 5, 14.4, -11.2, 9.3, 7.5, 9)
		_oval("855048", 5, 16, -12, 9.1, 5.45, 7.1, -0.25)
		_oval("cf6833", 0, 11.35, -1.6, 19.8, 5.8, 16.9)
		_oval("ffb649", 0, 12.35, -1, 19.15, 5.2, 16.75)
		_oval("ffcc64", 13, 13.5, 9, 5.5, 2.3, 2.6, 0.77)
		_oval("ffd278", 16.5, 12.5, 8, 4, 2, 2.4, 0.08)
		_oval("b75135", 13, 11.6, 11.4, 2.6, 2.4, 2.3)
	else:
		_oval("702e27", -2, 16.8, 5.3, 11.5, 4.1, 8.1, 0.3)
		_oval("b0552a", 2, 17.7, 7.8, 8, 3.35, 7.2, 0.39)
		_oval("cf692b", -4, 16.9, 10, 6.8, 2.8, 5.3, 0.6)


func _otter() -> void:
	for s: float in SEITEN:
		_oval(_fell, s*19, 9.8, -0.4, 4.6, 5.2, 4.1)
		_oval("b8724d", s*19.2, 9.8, 2, 3, 3.4, 2.4)
	_oval(_fell, 0, 0, 0, 22.4, 18.9, 17.7)
	_oval(_haut, 0, -8.7, 10.6, 16.3, 9.4, 9.5)
	for s: float in SEITEN:
		_oval("ffe1ad", s*5.2, -6.5, 16, 8.6, 6, 6.35)
		for j in 3:
			_bogen("fbe5be", Vector3(s*8,-5.1-j*1.6,21.8), Vector3(s*16,-3-j*3,21),
				Vector3(s*23,-1.7-j*4.4,14), 0.23, 0.09)
		_bogen("743f34", Vector3(0,-8,21.3), Vector3(s*2.7,-10.7,22.4),
			Vector3(s*5.9,-9.6,21.4), 0.49, 0.27)
	_oval("40272b", 0, -4.5, 21.3, 4.55, 3.1, 2.55)
	_oval("95665a", -1.6, -3.4, 23.55, 1.2, 0.54, 0.37)
	_kordel(TINTE, [Vector3(0,-6,21.3), Vector3(0,-8,21.3)], 0.53)


func _katze() -> void:
	for s: float in SEITEN:
		_schnitt("435169", [Vector4(5, 9.2, 8, 0), Vector4(12, 8.4, 7.4, -1),
			Vector4(20, 5, 4.2, -2), Vector4(27, 1.5, 1.9, -3),
			Vector4(28, 0.1, 0.1, -3)], PI, 12.6*s)
		_schnitt("e49786", [Vector4(12, 5.9, 6.7, 0.2), Vector4(19, 3.4, 4, -0.8),
			Vector4(24, 0.2, 1.25, -0.8)], 1.28, 12.6*s)
	_oval(_fell, 0, 0, 0, 20.5, 17.4, 17)
	for s: float in SEITEN:
		_oval(_fell, s*15, -3, 2, 7, 5.6, 9, s*0.2)
		_oval("39465e", s*17, -1, 8.2, 4.35, 1.2, 2.1, s*0.25, s*0.6)
		_oval("39465e", s*17, -4.6, 8, 4.25, 1, 2.3, s*0.47, s*0.6)
		_oval(_haut, s*4.3, -6.6, 15.2, 7, 5.64, 5.12)
		_oval("e6af99", s*13.4, -4, 12, 2, 1.1, 1.15, 0, s*0.55)
		for j in 3:
			_bogen("ffeecd", Vector3(s*8.6,-5.7-j*1.2,19), Vector3(s*16,-4-j*2.7,18),
				Vector3(s*(25-j*0.9),-1.6-j*4.3,14), 0.28, 0.065)
		_bogen(TINTE, Vector3(0,-6.7,19.65), Vector3(s*2.3,-9.6,20.9),
			Vector3(s*5,-7.5,20.3), 0.48, 0.24)
	for i in range(-1, 2):
		var x := i * 4.0
		_bogen("39465e", Vector3(x,16.3,1), Vector3(x*1.6,15,12),
			Vector3(x*0.7,6,16), 1.82, 0.21)
	_oval("bd6263", 0, -4.65, 20.1, 2.55, 1.7, 1.6)
	_kordel(TINTE, [Vector3(0,-5.4,19.9), Vector3(0,-6.7,19.65)], 0.45)


func _mensch() -> void:
	var alt := _wer == "Zenta"
	var w := 17.8 if alt else 15.3
	var z := 16.2 if alt else 15.0
	_oval(_haut, 0, 0, 0, w, 18.6, z)
	_oval(_haut, 0, -7.3, 2.2, w*0.87, 11.2, z*0.82)
	_oval(_fell, 0, 5, -4, w+1.6, 16.2, z+1.7)
	for s: float in SEITEN:
		_oval(_haut, s*w, -2, 0, 3.3, 4.2, 2.95)
		_oval("ffc676" if alt else LEINEN, s*(w+0.8), -5.8, 2.3, 1.44, 1.7, 1.45)
		_oval("e19474" if alt else "bd654e", s*w*0.6, -5.3, z*0.74, 3.15, 1.4, 1.12, 0, s*0.55)
		_oval(_fell, s*w*0.63, 12.9, 4, w*0.61, 7.8, 9.1, -s*0.62)
		if alt:
			_oval("ede5d9", s*8.5, 13.7, 8, 10, 5.55, 6.9, -s*0.53)
			_oval("e4dbd3", s*15.3, 7.9, 5, 5.1, 7, 5)
			_bogen("b96e5c", Vector3(s*9.3,-1.7,14), Vector3(s*11,-2.5,13.4),
				Vector3(s*12.2,-2.4,11.7), 0.28, 0.16)
		else:
			_oval(_fell, s*15, 1, -2, 4.65, 14.6, 9, 0.09*s)
			_oval("803831", s*16.1, 1.8, 2.5, 3.4, 12.6, 6.7, 0.05*s)
	if alt:
		_oval("a4a4b4", 0, 7, -20.3, 10.4, 10.7, 8.6)
		_oval("d5d3d5", 0, 8, -20.2, 9.6, 10, 9.3, 0.6)
	else:
		_oval(_fell, 0, -5, -10.5, 18, 12.6, 10.4)
		_oval("74332c", 3, 13.5, 8.1, 14.5, 5.7, 7.2, -0.29)
		_oval("994738", 2, 16, 7, 11.5, 3.9, 7.5, -0.21)
	_oval("df9275" if alt else "bf6a51", 0, -3.4, z, 2.65, 2.35, 2.6)
	_bogen("90423c", Vector3(-4.4,-9,z-1.23), Vector3(0,-11.8,z-0.09),
		Vector3(4.95,-8.7,z-1.37), 0.62, 0.38)


func _gesichtszuege() -> void:
	var r := _blick
	var x := _auge.x
	var z := _auge.z
	var brille := _wer in ["Bini", "Zenta"]
	var rahmen := "433848" if _wer == "Bini" else "824229"
	for s: float in SEITEN:
		var y := _auge.y + r * (1.87 if brille else 1.53)
		var bogen := 0.09 if _wer in ["Pia", "Susn"] else -0.21
		if _wer == "Basti" and s < 0:
			y += 1.3
		_bogen("887270" if _wer == "Zenta" else TINTE,
			Vector3(s*(x-r*0.78), y-bogen*r, z+r*0.08), Vector3(s*x, y+r*0.51, z+r*0.15),
			Vector3(s*(x+r*0.93), y+0.65*r*bogen, z-r*0.51), r*0.19, r*0.095)
		if brille:
			var pfad: Array[Vector3] = []
			for j in 25:
				var a := j * TAU / 24
				pfad.append(Vector3(s*(x+1.53*r*cos(a)), _auge.y+1.36*r*sin(a),
					z+r*(0.78-0.27*cos(a))))
			_kordel(rahmen, pfad, 0.45)
			_bogen(rahmen, Vector3(s*(x+r*1.52), _auge.y, z+0.5*r),
				Vector3(s*(x+3.1*r), 1, z-1.6), Vector3(s*(x+3.8*r), 1, 2), 0.43)
	if brille:
		_bogen(rahmen, Vector3(-x+r*1.5, 1, z+r), Vector3(0, 3.2, z+r*1.18),
			Vector3(x-r*1.5, 1, z+r), 0.51)


func _augenpaar() -> void:
	var r := _blick
	var z := _auge.z
	var katze := _wer == "Susn"
	var h := r * (0.91 if katze else 1.12)
	for s: float in SEITEN:
		var x := s * _auge.x
		_oval("472732", x, h*0.07, z-0.15, 1.09*r, 1.09*h, r*0.56, 0.11*s, s*0.23)
		_oval("fff4df", x, 0, z, r, h, r*0.56, 0.11*s, s*0.23)
		x -= s*r*0.09
		_oval("473036", x, 0, z+r*0.42, r*0.76, h*0.81, r*0.24)
		_oval(_iris, x, -0.04*r, z+r*0.51, r*0.68, h*0.73, r*0.22)
		_oval("292534", x, 0.04*r, z+r*0.64, r*(0.33 if katze else 0.45), h*0.60, r*0.18)
		_oval("ffffff", x-r*0.25, r*0.35, z+r*0.82, r*0.225, r*0.225, r*0.095)
		_oval("fff1bd", x+r*0.34, -r*0.26, z+r*0.77, r*0.105, r*0.105, r*0.072)


func _schweif() -> void:
	if _wer in ["Pia", "Zenta"]:
		return
	_schwanz = _teil(_rumpf, "Schwanz", Vector3(0, _huefte.y + 3, -_huefte.x * 1.35))
	if _wer == "Tobi":
		_oval("7d392b", 0, -5.3, -6.4, 7.3, 7.6, 8.4)
	elif _wer == "Oda":
		_bogen(_fell, Vector3.ZERO, Vector3(1,-13,-10), Vector3(2,-16,-27), 8, 4.1)
		_bogen(_fell, Vector3(2,-16,-26), Vector3(2,-17,-37), Vector3(8,-13,-45), 4.32, 0.5)
	elif _wer == "Susn":
		_bogen(_fell, Vector3.ZERO, Vector3(-4,-9,-28), Vector3(13,1,-36), 3.7, 4)
		_bogen("374052", Vector3(12.6,0.8,-35.8), Vector3(17,3,-38), Vector3(19,8,-39), 4.1)
		_bogen(_fell, Vector3(18.9,7.8,-39), Vector3(21,12,-40), Vector3(21,16.3,-40), 4)
		_kordel("39465e", [Vector3(21,16,-40), Vector3(21,22,-40)], 4.1)
		_oval(LEINEN, 21, 24.7, -40, 4.1, 6, 4.1)
	else:
		var s := -1.0 if _wer == "Bini" else 1.0
		_bogen(_fell, Vector3.ZERO, Vector3(-2*s,-16,-20), Vector3(s*13,-10,-29), 2.67, 2.32)
		var pfad: Array[Vector3] = []
		for i in 23:
			var a := i*0.21 - 1.58
			var r := 13.0 - i*0.21
			pfad.append(Vector3(s*(13+r*cos(a)), 3+r*sin(a), -29-i*0.25))
		_kordel(_fell, pfad, 2.38)
		var spitze: Vector3 = pfad.back()
		_oval(_haut, spitze.x, spitze.y, spitze.z, 2.6, 2.64, 2.6)


func _glieder(s: float) -> void:
	var ort := "Rechts" if s < 0 else "Links"
	var zenta := _wer == "Zenta"
	var r := _breite
	var l := _arm
	var hand := _fell if _wer in ["Susn", "Tobi", "Oda"] else _haut
	var oben := _teil(_rumpf, "Arm" + ort, Vector3(s*_schulter.x, _schulter.y, 0))
	_arme.append(oben)
	_oval(_jacke, 0, -l*0.38, 0, r*1.15, l*0.79, r*1.22)
	_schnitt(_saum if _wer == "Tobi" else _jacke, [Vector4(-l, r, r*1.02, 0),
		Vector4(-0.88*l, r*1.12, r*1.16, 0), Vector4(-0.76*l, r*1.07, r*1.12, 0)])
	var unten := _teil(oben, "Unterarm", Vector3.DOWN * l)
	var lang := _wer not in ["Tobi", "Zenta", "Oda"]
	_oval(_jacke if lang else hand, 0, -l*0.35, 0, r, l*0.72, r)
	if lang:
		_schnitt(_saum, [Vector4(-0.92*l, r*0.92, r*0.91, 0),
			Vector4(-0.71*l, r*0.97, r, 0)])
	_oval(hand, 0, -1.13*l, 0, r*0.89, r*0.99, r*0.73)
	_oval(hand, -s*r*0.66, -1.07*l, 0.35*r, r*0.42, r*0.67, r*0.4, s*0.38)
	for i in range(-1, 2):
		_oval(hand, i*r*0.44, -1.13*l-r*0.63, 0, 0.37*r, 0.56*r, 0.53*r)
	if zenta:
		oben.rotation = Vector3(-0.22, 0, 0.09*s)
		unten.rotation = Vector3(-0.99, -0.41*s, 0)
		# Im Sitzen ist das Knie vor der Sitzkante. Der Fuß steht flach auf.
		_teil(_figur, "Bein" + ort, Vector3(s*_huefte.x, 0, 0))
		_oval(_hose, 0, 54, 15, 10.1, 8.7, 24)
		_kordel(_hose, [Vector3(0, 54, 31), Vector3(0, 5, 35)], 8.6, 5.7)
		_teil(_figur, "Schuh" + ort, Vector3(s*_huefte.x, _knochel, 35))
	else:
		var b := _huefte.x * 0.98
		var schenkel := _teil(_figur, "Bein" + ort, Vector3(s*_huefte.x, _huefte.y, 0))
		_beine.append(schenkel)
		_oval(_hose, 0, -_bein*0.42, 0, b*1.05, _bein*0.82, b*1.09)
		var wade := _teil(schenkel, "Wade", Vector3.DOWN * _bein)
		_oval(_hose, 0, -_bein*0.31, 0, b*0.93, _bein*0.73, b)
		_schnitt("445068", [Vector4(-0.97*_bein, b*0.85, b*0.9, 0),
			Vector4(-0.78*_bein, b*0.87, b*0.95, 0)])
		_teil(wade, "Schuh", Vector3.DOWN * _bein)
	_schuh()


func _schuh() -> void:
	var r := _huefte.x*0.89
	var h := _knochel
	var leder := "713b30" if _wer == "Tobi" else "533137"
	if _wer in ["Bini", "Basti"]:
		leder = _jacke
	_schnitt(SOHLE, [Vector4(-h, 0.1, 0.1, r*0.43), Vector4(-h, r, r*1.51, r*0.43),
		Vector4(-0.72*h, r*1.07, r*1.56, r*0.43), Vector4(-0.53*h, r, r*1.48, r*0.43)])
	_schnitt("d5ac84", [Vector4(-0.68*h, r*1.08, r*1.57, r*0.43),
		Vector4(-0.5*h, r*1.03, r*1.53, r*0.43)])
	_oval(leder, 0, -0.25*h, 0.43*r, r*1.045, 0.73*h, r*1.53)
	_oval(leder, 0, 0.17*h, -0.16*r, r*0.89, 0.88*h, 0.92*r)
	for j in 2:
		_bogen("d39662" if _wer == "Tobi" else LEINEN, Vector3(-r*0.5, 0.34*h, r*(0.85+j*0.26)),
			Vector3(0, h*(0.8-j*0.21), r*(0.93+j*0.26)), Vector3(r*0.5, 0.34*h, r*(0.85+j*0.26)),
			r*0.058)


func sitzen(schlaeft: bool) -> void:
	if schlaeft:
		_augen.scale.y=0.035
		_kopf.rotation=Vector3(0.57+0.047*sin(_zeit*1.65),-0.18,0.26)
	else:
		_kopf.rotation.y=-0.42+0.085*sin(_zeit*1.65)
	for i in 2:
		var bein:=_beine[i]
		bein.rotation.x=-1.52
		bein.get_child(0).rotation.x=1.45
		bein.get_child(0).get_child(0).rotation.x=0.07
		_arme[i].rotation=Vector3(-0.41 if schlaeft else -0.75,0,0.0)
		_arme[i].get_child(0).rotation=Vector3(-1.18,0.49 if i==0 else -0.49,0)


func belebe(delta: float, tempo: float, traegt: bool) -> void:
	_zeit += delta
	_gang = move_toward(_gang, sqrt(clampf(tempo / 3.45, 0.0, 1.0)), delta * 6.5)
	var ziel := _gang * _gang
	_tragen = 1.0 if traegt and _wer == "Tobi" else 0.0
	var takt := 7.8 + 6.7*ziel + clampf((22.5 - _bein)*0.32, 0.0, 2.4)
	_phase = fmod(_phase + delta * _gang * takt, TAU)
	var atem := sin(_zeit*2.35)
	var schwung := sin(_phase) * _gang
	var ruhig := 1.0 - _tragen
	# Der aufgesetzte Fuß läuft unter der Hüfte mit dem Bodentempo nach hinten.
	var schritt := (345.0 / takt) * schwung
	var grenze := -0.74 * smoothstep(0.26, 0.96, ziel)
	var flug := smoothstep(grenze, 1.0, -absf(cos(_phase))) * _gang
	var laenge := _bein * 2.0
	var senkung := laenge - sqrt(laenge*laenge - schritt*schritt) - flug*_bein*0.52
	_rumpf.position.y = -senkung
	_rumpf.rotation.y = -0.084 * schwung * ruhig
	_rumpf.scale.y = 1.0 + atem * 0.0045 * ruhig
	_kopf.rotation.y = 0.074 * sin(_zeit*0.91) + 0.054 * schwung * ruhig
	_kopf.rotation.x = 0.033 * atem + 0.042 * _gang + 0.095 * _tragen
	_kopf.rotation.z = sin(_zeit*1.52)*0.024 + 0.026 * schwung
	_augen.scale.y = 0.055 + 0.945 * smoothstep(0.012, 0.113, absf(fmod(_zeit, 3.97)-2.4))
	if _schwanz:
		_schwanz.rotation.y = sin(_zeit*2.5)*0.21 + 0.29*schwung
		_schwanz.rotation.x = atem*0.055 + 0.12*_gang
	if _wer == "Zenta":
		return

	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		# Knie aus der Zielposition des Fußes, im Stand bleibt die Sohle waagerecht.
		var oben := _beine[i]
		var unten := oben.get_child(0) as Node3D
		var schuh := unten.get_child(0) as Node3D
		var hub := smoothstep(grenze, 1.0, s*cos(_phase)) * _gang
		var y := _huefte.y - _knochel - senkung - hub*_bein*0.52
		var z := s * schritt
		var beugung := acos(clampf(sqrt(y*y+z*z) / laenge, 0.0, 1.0))
		oben.position.y = _huefte.y - senkung
		oben.rotation.x = -atan2(z, y) - beugung
		unten.rotation.x = 2*beugung
		schuh.rotation.x = -oben.rotation.x - unten.rotation.x + 0.16*hub
		var arm := _arme[i]
		var hand := arm.get_child(0) as Node3D
		if traegt and _wer == "Tobi":
			# Die Hände bleiben unter dem Tablett, auch wenn die Hüfte beim Schritt sinkt.
			arm.position.y = _schulter.y + senkung
			arm.rotation = Vector3(-1.155, 0.06*s, 0)
			hand.basis = arm.basis.inverse() * Basis.from_euler(Vector3(-PI/2, -0.21*s, 0))
		else:
			arm.position.y = _schulter.y
			arm.rotation = Vector3(0.13 + s*schwung*0.56 + atem*0.026, 0, s*0.21)
			hand.rotation = Vector3(-0.31 - _gang*0.45, 0, -s*0.12)
