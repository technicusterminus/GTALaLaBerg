extends RefCounted
## Eigenständiges Zeughaus am Westhof, inspiriert von der historischen
## Landsberger Artilleriekaserne. Der Hof stellt die durchgehende Bodenplatte.
## https://commons.wikimedia.org/wiki/File:Artillerie-Kaserne_in_Landsberg_am_Lech,_Postkarte_von_vor_1913.jpg
const AUSGABE := Vector3(-66, 0, -10.65)
const KALK := Color("e4d8bc")
const NATURSTEIN := Color("bca98b")
const FIRN := Color("f6ead3")
const ZIEGEL := Color("98503a")
const ROT := Color("7c4031")
const DACH := Color("994c34")
const ZINK := Color("687775")
const TINTE := Color("263338")
const EICHE := Color("9e7046")
const STAHL := Color("36544e")
const SALBEI := Color("708271")
const HONIG := Color("edbd5b")
const GLAS := Color("536f7e")


static func baue(hof) -> void:
	_mauern(hof)
	_dach(hof)
	_portal(hof)
	_einrichtung(hof)
	Wetter.regenschutz(hof, Vector3(-66, 5.57, -5.5), Vector3(22, 0.42, 15))


static func _schild(hof, wort: String, ort: Vector3, mass: float, ton := FIRN) -> void:
	var tafel := Label3D.new()
	tafel.text = wort
	tafel.modulate = ton
	tafel.font_size = 100
	tafel.pixel_size = mass
	tafel.outline_size = 0
	tafel.double_sided = false
	tafel.position = ort
	tafel.visibility_range_end = 95.0
	hof.add_child(tafel)


static func _mauern(hof) -> void:
	hof._wand(Vector3(-66, 2.85, -12.81), Vector3(22, 5.70, 0.38), KALK)
	hof._teil(Vector3(-66, 0.51, -12.8), Vector3(22.03, 1.02, 0.47), ZIEGEL)
	hof._teil(Vector3(-66, 1.04, -12.8), Vector3(22.07, 0.095, 0.5), NATURSTEIN)
	for s: float in [-1, 1]:
		# Ein Fensterfeld hat eine tiefe Laibung und einen steinernen Sturz.
		var ecke := Vector3(-66 + s * 10.81, 0, -5.5)
		_fensterreihe(hof, ecke, Basis(Vector3.UP, s * PI * 0.5), 14.28, 5)
		_fensterreihe(hof, Vector3(-66 + s * 7.30, 0, 1.81), Basis.IDENTITY, 7.40, 3)
		hof._wand(Vector3(-66 + s * 3.40, 2.85, 1.81), Vector3(0.40, 5.70, 0.38), ZIEGEL)
		for z: float in [-12.78, 1.78]:
			for i in 16:
				var p := Vector3(ecke.x, 0.177 + 0.35 * i, z)
				var breite := 0.62 if i % 2 == 0 else 0.51
				hof._teil(p, Vector3(breite, 0.335, breite), ROT if i % 4 == 1 else ZIEGEL)
		# Klinkerpfeiler im Portal mit zurückspringenden Fugen.
		for i in 14:
			var p := Vector3(-66 + s * 3.41, 0.195 + 0.39 * i, 2.02)
			hof._teil(p, Vector3(0.37 if i % 2 == 1 else 0.42, 0.369, 0.24), NATURSTEIN)
		for x: float in [-75.96, -56.04]:
			var z := -5.5 + 7.79 * s
			hof._teil(Vector3(x, 2.93, z), Vector3(0.12, 5.53, 0.13), ZINK, hof.NAH)
			for y: float in [0.62, 2.92, 5.3]:
				hof._teil(Vector3(x, y, z - s * 0.13), Vector3(0.18, 0.08, 0.41), TINTE, hof.NAH)
	hof._teil(Vector3(-66, 4.85, 1.81), Vector3(6.40, 1.7, 0.38), KALK)
	hof._box(Vector3(-66, 4.85, 1.81), Vector3(6.40, 1.7, 0.38), false)


static func _fensterreihe(hof, p: Vector3, r: Basis, breite: float, anzahl: int) -> void:
	hof._box(p + Vector3.UP * 2.85, (r * Vector3(breite, 5.7, 0.38)).abs())
	var schritt := breite / anzahl
	var steg := schritt - 1.54
	for mass: Vector3 in [Vector3(0.51, 1.02, 0.42), Vector3(1.11, 0.18, 0.49),
			Vector3(4.79, 1.82, 0.38), Vector3(5.48, 0.14, 0.52)]:
		var ton := ZIEGEL if mass.x < 1.0 else (KALK if mass.y > 1.5 else NATURSTEIN)
		hof._teil(p + Vector3.UP * mass.x, Vector3(breite, mass.y, mass.z), ton, hof.BAU, r)
	for i in anzahl + 1:
		var rand := i == 0 or i == anzahl
		var x := schritt * i - breite * 0.5
		if rand:
			x -= signf(x) * steg * 0.25
		hof._teil(p + r * Vector3(x, 2.54, 0), Vector3(steg * (0.5 if rand else 1.0), 2.68, 0.38), KALK, hof.BAU, r)
		if i == anzahl:
			continue
		var mitte := p + r * Vector3((i + 0.5) * schritt - breite * 0.5, 2.54, 0)
		hof._teil(mitte, Vector3(1.54, 2.68, 0.064), GLAS, hof.GLASFELD, r)
		for dx: float in [-0.73, 0, 0.73]:
			hof._teil(mitte + r.x * dx, Vector3(0.078, 2.68, 0.163), STAHL, hof.BAU, r)
		for dy: float in [-1.30, -0.46, 0.39, 1.30]:
			hof._teil(mitte + r.y * dy, Vector3(1.54, 0.078, 0.16), FIRN, hof.BAU, r)
		hof._teil(mitte + r * Vector3(0, -1.32, 0.17), Vector3(1.86, 0.12, 0.33), NATURSTEIN, hof.BAU, r)
		for k in range(-4, 5):
			var keil := Vector3(k * 0.193, 1.48 - k * k * 0.0028, 0.218)
			hof._teil(mitte + r * keil, Vector3(0.184, 0.27, 0.10), NATURSTEIN if k == 0 else ZIEGEL, hof.NAH,
					r * Basis(Vector3.BACK, -k * 0.028))


static func _giebel(hof, p: Vector3, u: Vector3, h: float, ton: Color) -> void:
	var st: SurfaceTool = hof._teile[hof.BAU]
	for s: float in [-1, 1]:
		st.set_color(ton)
		st.set_normal(u.normalized().cross(Vector3.UP) * s)
		st.add_vertex(p - s * u)
		st.add_vertex(p + Vector3.UP * h)
		st.add_vertex(p + s * u)


static func _dach(hof) -> void:
	hof._teil(Vector3(-66, 5.68, -5.5), Vector3(22.44, 0.24, 15.36), FIRN)
	hof._box(Vector3(-66, 5.68, -5.5), Vector3(22.44, 0.24, 15.36), false)
	for s: float in [-1, 1]:
		_giebel(hof, Vector3(-66 + s * 10.94, 5.75, -5.50), Vector3.BACK * 7.55, 4.65, KALK)
		var rot := Basis(Vector3.RIGHT, s * atan(4.85 / 7.90))
		var p := Vector3(-66, 7.99, -5.50 + s * 3.95)
		var masse := Vector3(22.86, 0.23, 9.30)
		hof._teil(p, masse, DACH, hof.BAU, rot)
		hof._box(p, masse, false, rot)
		for i in 25:
			hof._teil(p + rot * Vector3(0, 0.112, 4.5 - 0.375 * i), Vector3(22.80, 0.033, 0.061), ROT, hof.NAH, rot)
		for x: float in [-77.41, -54.59]:
			hof._teil(Vector3(x, p.y, p.z), Vector3(0.12, 0.37, 9.38), FIRN, hof.BAU, rot)
		hof._teil(Vector3(-66, 5.45, -5.5 + s * 7.85), Vector3(22.88, 0.15, 0.19), ZINK)
		var kamin := Vector3(-66 + s * 8.5, 9.55, -7.7)
		hof._teil(kamin, Vector3(0.68, 2.27, 0.79), ZIEGEL)
		hof._teil(kamin + Vector3.UP * 1.16, Vector3(0.85, 0.19, 0.96), TINTE)
		hof._box(kamin, Vector3(0.68, 2.27, 0.79), false)
	hof._teil(Vector3(-66, 10.51, -5.5), Vector3(22.92, 0.25, 0.31), ROT)
	# Quer zum First sitzt ein eigener Zwerchgiebel mit Ladeluke.
	_giebel(hof, Vector3(-66, 5.76, 2.17), Vector3.RIGHT * 3.82, 3.34, KALK)
	for s: float in [-1, 1]:
		var rot := Basis(Vector3.BACK, -s * atan(3.34 / 3.82))
		var p := Vector3(-66 + s * 1.94, 7.43, -0.70)
		var m := Vector3(5.25, 0.17, 6.32)
		hof._teil(p, m, DACH, hof.BAU, rot)
		hof._box(p, m, false, rot)
		hof._teil(Vector3(p.x, p.y, 2.43), Vector3(5.26, 0.29, 0.14), ZIEGEL, hof.BAU, rot)
	hof._teil(Vector3(-66, 6.74, 2.206), Vector3(1.78, 1.77, 0.11), NATURSTEIN)
	hof._teil(Vector3(-66, 6.72, 2.27), Vector3(1.54, 1.62, 0.08), STAHL)
	for i in range(-4, 5):
		hof._teil(Vector3(-66 + 0.16 * i, 6.72, 2.32), Vector3(0.13, 1.60, 0.05), SALBEI, hof.NAH)
	for s: float in [-1, 1]:
		hof._teil(Vector3(-66, 6.72 + 0.48 * s, 2.37), Vector3(1.51, 0.09, 0.065), TINTE)


static func _portal(hof) -> void:
	hof._teil(Vector3(-66, 4.12, 2.08), Vector3(6.84, 0.22, 0.32), NATURSTEIN)
	hof._teil(Vector3(-66, 4.83, 2.04), Vector3(5.43, 0.83, 0.19), STAHL)
	_schild(hof, "WAFFENLAGER", Vector3(-66, 4.85, 2.15), 0.0059)
	for s: float in [-1, 1]:
		var x := -66 + s * 3.31
		# Die zwei Torblätter schlagen nach innen auf. Der Mittelgang bleibt frei.
		hof._wand(Vector3(x, 2.02, 0.08), Vector3(0.18, 3.94, 3.21), STAHL)
		for i in 13:
			hof._teil(Vector3(x, 2.02, -1.40 + i * 0.246), Vector3(0.20, 3.86, 0.227), SALBEI, hof.NAH)
		for y: float in [0.42, 2.06, 3.54]:
			hof._teil(Vector3(x, y, 0.08), Vector3(0.22, 0.117, 3.17), TINTE)
			for k in 5:
				hof._teil(Vector3(x, y, -1.24 + 0.66 * k), Vector3(0.24, 0.042, 0.042), ZINK, hof.NAH)
		hof._teil(Vector3(x, 1.15, -1.25), Vector3(0.26, 0.52, 0.054), HONIG, hof.NAH)
		var leuchte := Vector3(-66 + s * 3.40, 3.21, 2.38)
		hof._teil(leuchte, Vector3(0.28, 0.44, 0.26), FIRN, hof.LICHTER)
		hof._teil(leuchte + Vector3(0, 0.26, -0.11), Vector3(0.41, 0.10, 0.55), TINTE)
		hof._teil(leuchte - Vector3.UP * 0.25, Vector3(0.35, 0.08, 0.34), TINTE)


static func _einrichtung(hof) -> void:
	# An den drei Trägern hängen Leuchten zwischen den beiden Lagergängen.
	for z: float in [-10.31, -5.60, -0.89]:
		hof._teil(Vector3(-66, 5.35, z), Vector3(21.33, 0.42, 0.3), EICHE)
		for x: float in [-73, -66, -59]:
			for s: float in [-1, 1]:
				hof._teil(Vector3(x + s * 0.72, 4.90, z), Vector3(0.031, 0.56, 0.031), TINTE, hof.NAH)
			hof._teil(Vector3(x, 4.60, z), Vector3(1.88, 0.12, 0.33), ZINK)
			hof._teil(Vector3(x, 4.52, z), Vector3(1.74, 0.052, 0.24), FIRN, hof.LICHTER)
	for s: float in [-1, 1]:
		var x := -66 + s * 7.72
		_regal(hof, x, -11.88)
		_regal(hof, x, -6.45)
		hof._teil(Vector3(-66 + 2.19 * s, 0.005, -6.94), Vector3(0.072, 0.01, 9.02), HONIG, hof.NAH)
		for i in 3:
			var stapel := Vector3(x + (i - 1) * 1.44, 0, -3.58)
			var n := 1 + (i + int(s) + 2) % 3
			hof._box(stapel + Vector3.UP * 0.266 * n, Vector3(1.27, 0.532 * n, 0.79))
			for j in n:
				_kiste(hof, stapel + Vector3.UP * (0.266 + 0.532 * j), i + j)
	hof._teil(Vector3(-66, 0.005, -9.60), Vector3(4.32, 0.01, 0.091), HONIG, hof.NAH)
	hof._teil(Vector3(-66, 3.18, -12.56), Vector3(5.86, 0.61, 0.15), STAHL)
	_schild(hof, "AUSGABE", Vector3(-66, 3.18, -12.47), 0.0048)
	for i in 3:
		var art: int = [Waffe.Art.SCHROTFLINTE, Waffe.Art.KARABINER, Waffe.Art.PRAEZISION][i]
		_staender(hof, -67.88 + i * 1.88, art)


static func _kiste(hof, p: Vector3, nr: int) -> void:
	hof._teil(p, Vector3(1.24, 0.50, 0.76), EICHE if nr % 2 == 0 else SALBEI)
	hof._teil(p + Vector3.UP * 0.23, Vector3(1.27, 0.07, 0.78), STAHL)
	for s: float in [-1, 1]:
		hof._teil(p + Vector3.RIGHT * s * 0.46, Vector3(0.046, 0.532, 0.79), TINTE, hof.NAH)
		hof._teil(p + Vector3.BACK * s * 0.388, Vector3(0.32, 0.12, 0.02), KALK, hof.NAH)


static func _regal(hof, x: float, z: float) -> void:
	hof._box(Vector3(x, 1.32, z), Vector3(4.25, 2.64, 1.10))
	for s: float in [-1, 1]:
		for t: float in [-1, 1]:
			hof._teil(Vector3(x + s * 2.08, 1.32, z + t * 0.50), Vector3(0.09, 2.64, 0.1), STAHL)
	for i in 4:
		var y := 0.21 + 0.76 * i
		hof._teil(Vector3(x, y, z), Vector3(4.23, 0.084, 1.08), ZINK)
		if i == 3:
			break
		for k in 3:
			if i == 2 and k == 1:
				continue
			_kiste(hof, Vector3(x + (k - 1) * 1.34, y + 0.308, z), i + k + int(x))


static func _staender(hof, x: float, art: int) -> void:
	hof._box(Vector3(x, 1.12, -12.17), Vector3(1.84, 2.24, 0.83))
	hof._teil(Vector3(x, 1.15, -12.52), Vector3(1.82, 2.30, 0.16), NATURSTEIN)
	hof._teil(Vector3(x, 0.21, -12.16), Vector3(1.83, 0.42, 0.75), STAHL)
	hof._teil(Vector3(x, 0.45, -12.16), Vector3(1.84, 0.06, 0.77), EICHE)
	hof._teil(Vector3(x, 1.17, -12.36), Vector3(1.78, 0.09, 0.21), EICHE)
	for s: float in [-1, 1]:
		hof._teil(Vector3(x + 0.88 * s, 1.13, -12.21), Vector3(0.072, 2.26, 0.73), STAHL)
	hof._teil(Vector3(x, 2.16, -12.13), Vector3(1.82, 0.28, 0.77), STAHL)
	hof._teil(Vector3(x, 2.00, -12.06), Vector3(1.51, 0.045, 0.14), FIRN, hof.LICHTER)
	_schild(hof, Waffe.NAMEN[art], Vector3(x, 2.16, -11.73), 0.00155)
	# Die drei Gruppen teilen sich die Netze mit den ausrüstbaren Modellen.
	# Ihre Griffpunkte sind verschieden. Die hinterste Kante steht auf dem Holz.
	var gruppe := MultiMesh.new()
	gruppe.transform_format = MultiMesh.TRANSFORM_3D
	gruppe.mesh = Waffe.Form.netz(art)
	gruppe.instance_count = 4
	var hoehe := 0.48 + gruppe.mesh.get_aabb().end.z
	var dreh := Basis(Vector3.UP, 1.15) * Basis(Vector3.RIGHT, PI / 2.0)
	for i in 4:
		var p := Vector3(x - 0.63 + i * 0.42, hoehe, -12.16)
		gruppe.set_instance_transform(i, Transform3D(dreh, p))
		hof._teil(Vector3(p.x, 1.17, -12.24), Vector3(0.16, 0.043, 0.23), TINTE, hof.NAH)
	var ansicht := MultiMeshInstance3D.new()
	ansicht.name = "Staender" + Waffe.NAMEN[art]
	ansicht.multimesh = gruppe
	ansicht.visibility_range_end = 48.0
	hof.add_child(ansicht)
