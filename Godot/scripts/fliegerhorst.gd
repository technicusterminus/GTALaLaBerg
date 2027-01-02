extends RefCounted
## Eigenständige Flugwerft am Westhof. Die Werkstatt liegt an der Hallenwand,
## das stützenfreie Mittelschiff öffnet sich längs der Achse z = 7 zum Vorfeld.
## Gestaltung nach der historischen Werfthalle in Schleißheim.
## https://www.deutsches-museum.de/flugwerft-schleissheim/ausstellung/historische-flugplatzgebaeude

const EISEN := Color("30434a")
const LACK := Color("386761")
const PATINA := Color("638984")
const KALK := Color("d6cfba")
const DACH := Color("596867")
const KLINKER := [Color("914b38"), Color("a95639"), Color("884433"), Color("a75e44"), Color("994d37")]
const GLAS := [Color("65848d"), Color("72909a"), Color("58737c"), Color("68848a")]
const OCKER := Color("eab03d")
const HOLZ := Color("ae7650")
const ZINNOBER := Color("ae3f2a")
const LAMPE := Color("fff3d4")


static func baue(hof) -> void:
	_mauern(hof)
	_dach(hof)
	_tore(hof)
	_werkstatt(hof)
	Wetter.regenschutz(hof, Vector3(-119.5, 10.1, 7), Vector3(29, 0.6, 40))


## Vierkantprofile beliebiger Richtung, auch für die räumlichen Aussteifungen.
static func _stab(hof, a: Vector3, b: Vector3, d: float, ton: Color, nah := false) -> void:
	var x := a.direction_to(b)
	var z := x.cross(Vector3.RIGHT if absf(x.x) < 0.9 else Vector3.UP).normalized()
	hof._teil((a + b) * 0.5, Vector3(a.distance_to(b), d, d), ton,
			hof.NAH if nah else hof.BAU, Basis(x, z.cross(x), z))


## Für den Läuferverband nur die Sichtflächen bauen, die Fugen bleiben vertieft.
static func _ziegel(hof, p: Vector3, u: Vector3, laenge: float) -> void:
	for reihe in 8:
		var start := -0.21 * (reihe % 2)
		for i in ceili(laenge / 0.42) + 1:
			var a := maxf(start + 0.42 * i, 0.0)
			var b := minf(start + 0.42 * (i + 1), laenge)
			if b - a < 0.04:
				continue
			var mitte := p + u * ((a + b - laenge) * 0.5) + Vector3.UP * (0.075 + 0.15 * reihe)
			hof._flaeche(hof.NAH, mitte, u * (0.5 * (b - a) - 0.008), Vector3.UP * 0.067,
					KLINKER[posmod(hash(Vector2i(i, reihe)), KLINKER.size())])


static func _mauern(hof) -> void:
	# Im Rücken der Werkbänke läuft die Massivwand bis unter das Giebelfenster.
	hof._wand(Vector3(-133.82, 5.41, 7), Vector3(0.36, 9.02, 40), KALK)
	hof._teil(Vector3(-133.82, 1.5, 7), Vector3(0.42, 1.2, 40), KLINKER[2])
	for s: float in [-1, 1]:
		_ziegel(hof, Vector3(-133.82 + s * 0.216, 0.9, 7), Vector3.FORWARD * s, 40)
		var z := 7 + s * 19.82
		# Zwei Fensterbänder mit freistehenden Stahlsprossen.
		hof._box(Vector3(-119.5, 5.65, z), Vector3(28.3, 9.5, 0.36))
		hof._teil(Vector3(-119.5, 1.5, z), Vector3(28.3, 1.2, 0.38), KLINKER[2])
		hof._teil(Vector3(-119.5, 2.45, z), Vector3(28.3, 0.7, 0.32), KALK)
		hof._teil(Vector3(-119.5, 5.9, z), Vector3(28.3, 1.8, 0.32), KALK)
		hof._teil(Vector3(-119.5, 10.1, z), Vector3(28.3, 0.6, 0.32), KALK)
		for seite: float in [-1, 1]:
			_ziegel(hof, Vector3(-119.5, 0.9, z + seite * 0.196), Vector3.RIGHT * seite, 28.3)
		for y: float in [2.12, 2.8, 5.0, 6.8, 9.8]:
			hof._teil(Vector3(-119.5, y, z), Vector3(28.37, 0.12, 0.45), EISEN)
		for feld in 6:
			var x := -131.25 + 4.7 * feld
			for r in 2:
				var y := 3.9 if r == 0 else 8.3
				var h := 2.2 if r == 0 else 3.0
				hof._teil(Vector3(x, y, z), Vector3(4.68, h, 0.08), GLAS[(feld + r) % 4], hof.GLASFELD)
				for k in range(-1, 2):
					hof._teil(Vector3(x + k * 1.175, y, z), Vector3(0.067, h, 0.16), EISEN, hof.NAH)
				hof._teil(Vector3(x, y + 0.27, z), Vector3(4.7, 0.07, 0.18), LACK, hof.NAH)
		hof._teil(Vector3(-119.5, 10.25, z + s * 0.29), Vector3(29.6, 0.18, 0.24), LACK)
		for x: float in [-132.9, -106.1]:
			hof._teil(Vector3(x, 5.58, z + s * 0.33), Vector3(0.14, 9.36, 0.14), PATINA, hof.NAH)
			for y: float in [1.32, 4.31, 7.26, 9.95]:
				hof._teil(Vector3(x, y, z + s * 0.26), Vector3(0.2, 0.055, 0.37), EISEN, hof.NAH)
	for i in 9:
		hof._teil(Vector3(-133.59, 5.4, -12.64 + 4.91 * i), Vector3(0.2, 9.0, 0.25), LACK)


static func _bogen(z: float) -> float:
	return 13.7 - 0.00825 * (z - 7) * (z - 7)


static func _dach(hof) -> void:
	# Sechzehn Segmente tragen das gebogene Blechdach. Über den beiden
	# mittleren Feldern verläuft über die ganze Tiefe ein gläserner First.
	for i in 16:
		var a := -13.0 + 2.5 * i
		var b := a + 2.5
		var h := _bogen(b) - _bogen(a)
		var dreh := Basis(Vector3.RIGHT, -atan2(h, 2.5))
		var p := Vector3(-119.5, _bogen(a) + h * 0.5, a + 1.25)
		var glas := i in [7, 8]
		var mass := Vector3(29.6, 0.16, sqrt(6.25 + h * h) + 0.022)
		hof._teil(p, mass, GLAS[1] if glas else DACH, hof.GLASFELD if glas else hof.BAU, dreh)
		hof._box(p, mass, false, dreh)
		hof._teil(Vector3(-119.5, _bogen(a) + 0.09, a), Vector3(29.64, 0.105, 0.089), EISEN, hof.NAH)
		for x: float in [-134.21, -104.79]:
			hof._teil(Vector3(x, p.y, p.z), Vector3(0.2, 0.38, mass.z), LACK, hof.BAU, dreh)
			var wand := -133.82 if x < -119.5 else -105.24
			_giebelfeld(hof, wand, a, b)
	for i in 7:
		var x := -133.60 + 4.7 * i
		_traeger(hof, x)
		for k in 2:
			hof._teil(Vector3(x, 13.78, 5.75 + k * 2.5), Vector3(0.16, 0.16, 2.52), LACK, hof.BAU,
					Basis(Vector3.RIGHT, 0.021 if k == 1 else -0.021))


## Die Scheiben folgen dem Bogen bis an die Deckung, ohne überstehende Ecken.
static func _giebelfeld(hof, x: float, a: float, b: float) -> void:
	var st: SurfaceTool = hof._teile[hof.GLASFELD]
	var p := PackedVector3Array([Vector3(x, 9.88, a), Vector3(x, 9.88, b),
			Vector3(x, _bogen(b), b), Vector3(x, _bogen(a), a)])
	for seite: float in [-1, 1]:
		st.set_normal(Vector3.RIGHT * seite)
		st.set_color(GLAS[1 if a < 7 else 0])
		for index: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(p[index if seite > 0 else 3 - index])
	var h := minf(_bogen(a), _bogen(b)) - 9.88
	hof._box(Vector3(x, 9.88 + 0.5 * h, a + 1.25), Vector3(0.16, h, 2.5), false)
	hof._teil(Vector3(x, 9.88 + h * 0.5, a + 1.25), Vector3(0.16, h, 0.072), PATINA, hof.NAH)
	hof._teil(Vector3(x, 0.5 * (9.88 + _bogen(a)), a), Vector3(0.23, _bogen(a) - 9.88, 0.14), EISEN)


static func _traeger(hof, x: float) -> void:
	for s: float in [-1, 1]:
		var z := 7 + 19.79 * s
		hof._teil(Vector3(x, 5.53, z), Vector3(0.26, 9.26, 0.5), EISEN)
		hof._teil(Vector3(x, 1.43, z), Vector3(0.44, 1.06, 0.55), LACK)
		_stab(hof, Vector3(x, 7.36, z), Vector3(x, 9.51, z - s * 2.45), 0.18, LACK)
	hof._teil(Vector3(x, 9.53, 7), Vector3(0.29, 0.23, 39.6), EISEN)
	for i in 10:
		var a := -12.8 + 3.96 * i
		var b := a + 3.96
		var oben := Vector3(x, _bogen(a) - 0.26, a)
		var ende := Vector3(x, _bogen(b) - 0.26, b)
		_stab(hof, oben, ende, 0.19, LACK)
		_stab(hof, oben, Vector3(x, 9.53, a), 0.12, PATINA)
		_stab(hof, oben if i < 5 else ende, Vector3(x, 9.53, b if i < 5 else a), 0.12, LACK)
		if i in [2, 7]:
			var z := a + 1.98
			hof._teil(Vector3(x, 9.29, z), Vector3(0.42, 0.25, 2.8), EISEN)
			hof._teil(Vector3(x, 9.15, z), Vector3(0.34, 0.06, 2.68), LAMPE, hof.LICHTER)


static func _tore(hof) -> void:
	# Je zwei 6,50-m-Flügel stehen versetzt in ihren Schiebetaschen.
	hof._teil(Vector3(-105.21, 9.56, 7), Vector3(0.7, 0.82, 40.1), LACK)
	hof._box(Vector3(-105.21, 9.56, 7), Vector3(0.7, 0.82, 40.1), false)
	hof._teil(Vector3(-104.85, 9.9, 7), Vector3(0.06, 0.1, 40.1), OCKER)
	hof._teil(Vector3(-104.83, 9.2, 7), Vector3(0.24, 0.1, 40.2), EISEN)
	hof._schrift("HALLE 02", Vector3(-104.82, 9.535, 7), 0.0061)
	for s: float in [-1, 1]:
		var z := 7 + s * 16.5
		hof._box(Vector3(-105.38, 5.025, z), Vector3(0.76, 8.25, 7))
		hof._teil(Vector3(-105.42, 5.025, z + s * 3.28), Vector3(0.82, 8.25, 0.44), EISEN)
		for fluegel in 2:
			var x := -105.63 + 0.43 * fluegel
			var mitte := z + s * (-0.17 + 0.33 * fluegel)
			hof._teil(Vector3(x, 2.19, mitte), Vector3(0.12, 2.56, 6.50), LACK)
			hof._teil(Vector3(x, 6.02, mitte), Vector3(0.075, 5.10, 6.50), GLAS[2 + fluegel], hof.GLASFELD)
			hof._teil(Vector3(x, 8.83, mitte), Vector3(0.16, 0.52, 6.50), PATINA)
			for i in 6:
				var achse := mitte - 3.25 + 1.30 * i
				hof._teil(Vector3(x, 5.015, achse), Vector3(0.21, 8.21, 0.095), EISEN)
			for i in 4:
				hof._teil(Vector3(x, 3.46 + 1.30 * i, mitte), Vector3(0.18, 0.081, 6.51), LACK)
			for a: float in [-1, 1]:
				hof._teil(Vector3(x, 2.37, mitte + 1.625 * a), Vector3(0.14, 0.16, 3.18), OCKER)
		hof._teil(Vector3(-105.33, 5.025, z - s * 3.38), Vector3(0.65, 8.25, 0.23), EISEN)
		for i in 5:
			hof._teil(Vector3(-104.986, 1.11 + 0.39 * i, z - s * 3.38), Vector3(0.047, 0.22, 0.21), OCKER, hof.NAH)
		# Abgesetzte Lichtkästen und eingelassene Führungsschienen.
		hof._teil(Vector3(-104.69, 9.59, z), Vector3(0.36, 0.27, 1.82), EISEN)
		hof._teil(Vector3(-104.48, 9.56, z), Vector3(0.067, 0.19, 1.63), LAMPE, hof.LICHTER)
		hof._teil(Vector3(-105.42, 0.905, 7 + 7.0 * s), Vector3(0.069, 0.012, 14), EISEN, hof.NAH)
		hof._teil(Vector3(-119, 0.904, 7 + 11.6 * s), Vector3(27.5, 0.009, 0.105), OCKER)


static func _werkstatt(hof) -> void:
	# Aus der Halle erreichbar, mit freier Gasse zwischen Werkbank und Regal.
	hof._teil(Vector3(-133.38, 4.12, -6.5), Vector3(0.12, 0.64, 10.1), LACK)
	hof._schrift("WERFT   ·   INSTANDHALTUNG", Vector3(-133.30, 4.12, -6.5), 0.0040)
	hof._teil(Vector3(-129.4, 0.906, -11.58), Vector3(7.7, 0.01, 0.1), OCKER)
	hof._teil(Vector3(-125.55, 0.906, -8.13), Vector3(0.1, 0.01, 7.0), OCKER)
	_werkbank(hof)
	_regal(hof, -132.91, -3.50)
	_regal(hof, -132.91, 23.00)
	_werkzeugwagen(hof, Vector3(-130.21, 0.9, -9.93), PATINA)
	_wartungsbuehne(hof, Vector3(-127.18, 0.9, 14.19))
	_werkzeugwagen(hof, Vector3(-125.49, 0.9, 19.31), ZINNOBER)
	# Gelber Portalkran mit Kettenzug und schräg abgestützten Füßen.
	for z: float in [-10.87, -5.7]:
		hof._wand(Vector3(-127.29, 2.88, z), Vector3(0.19, 3.96, 0.22), OCKER)
		hof._wand(Vector3(-127.29, 1.01, z), Vector3(2.1, 0.22, 0.32), EISEN)
		for s: float in [-1, 1]:
			_stab(hof, Vector3(-127.29 + s * 0.94, 1.1, z), Vector3(-127.29, 2.25, z), 0.1, OCKER)
	hof._teil(Vector3(-127.29, 4.95, -8.28), Vector3(0.15, 0.3, 5.64), OCKER)
	hof._box(Vector3(-127.29, 4.95, -8.28), Vector3(0.33, 0.3, 5.64), false)
	for y: float in [4.8, 5.1]:
		hof._teil(Vector3(-127.29, y, -8.28), Vector3(0.33, 0.048, 5.64), OCKER)
	hof._teil(Vector3(-127.29, 4.68, -7.52), Vector3(0.49, 0.36, 0.58), ZINNOBER)
	for z: float in [-7.64, -7.4]:
		hof._teil(Vector3(-127.29, 3.96, z), Vector3(0.034, 1.08, 0.034), EISEN, hof.NAH)
	hof._teil(Vector3(-127.29, 3.37, -7.52), Vector3(0.12, 0.18, 0.29), OCKER, hof.NAH)
	for i in 6:
		var a := i * 0.75
		_stab(hof, Vector3(-127.29, 3.19 + 0.12 * cos(a), -7.52 + 0.12 * sin(a)),
				Vector3(-127.29, 3.19 + 0.12 * cos(a + 0.75), -7.52 + 0.12 * sin(a + 0.75)), 0.04, EISEN, true)


## Festgestellte Gummirollen mit Blechgabel und durchgehender Achse.
static func _rolle(hof, fuss: Vector3, r: float) -> void:
	var mitte := fuss + Vector3.UP * r
	for i in 4:
		hof._teil(mitte, Vector3(r * 0.85, 2.0 * r, 0.8284 * r), Color("242a2d"),
				hof.NAH, Basis(Vector3.RIGHT, i * PI / 4))
	hof._teil(mitte, Vector3(1.38 * r, 0.43 * r, 0.43 * r), KALK, hof.NAH)
	for s: float in [-1, 1]:
		hof._teil(mitte + Vector3(0.51 * s, 0.54, 0) * r,
				Vector3(0.14, 1.55, 0.63) * r, PATINA, hof.NAH)


## Die Treppe steigt vom Mittelgang zum Podest an. Die schräge Lauffläche
## verbindet die Stufenmitten und endet bündig auf dem Podest.
static func _wartungsbuehne(hof, p: Vector3) -> void:
	const HOEHE := 1.365
	var laufflaeche := Basis(Vector3.RIGHT, -atan2(HOEHE, 2.10))
	hof._box(p + Vector3(0, HOEHE * 0.5, 0.90) - laufflaeche.y * 0.06,
			Vector3(1.30, 0.12, Vector2(HOEHE, 2.10).length()), false, laufflaeche)
	hof._box(p + Vector3(0, HOEHE * 0.5, 2.525), Vector3(1.30, HOEHE, 1.15))
	hof._teil(p + Vector3(0, HOEHE - 0.05, 2.45), Vector3(1.34, 0.10, 1.30), PATINA)
	for i in 6:
		var tritt := p + Vector3(0, (i + 1) * 0.195, 0.15 + i * 0.30)
		hof._teil(tritt - Vector3.UP * 0.035, Vector3(1.29, 0.07, 0.30), EISEN)
		hof._teil(tritt - Vector3(0, 0.015, 0.139), Vector3(1.24, 0.038, 0.032), OCKER, hof.NAH)
	for s: float in [-1, 1]:
		var seite := p + Vector3.RIGHT * 0.645 * s
		hof._box(seite + Vector3(0, 1.19, 1.56), Vector3(0.075, 2.38, 3.08))
		hof._teil(seite + Vector3(0, 0.265, 1.63), Vector3(0.10, 0.12, 2.94), LACK)
		_stab(hof, seite + Vector3(0, 0.12, 0.15), seite + Vector3(0, HOEHE - 0.075, 1.95), 0.10, LACK)
		_stab(hof, seite + Vector3(0, 0.32, 1.95), seite + Vector3(0, 1.28, 3.05), 0.059, PATINA)
		for z: float in [0.43, 2.92]:
			_rolle(hof, seite + Vector3.BACK * z, 0.105)
		for z: float in [0.15, 1.95, 3.05]:
			_stab(hof, seite + Vector3(0, 0.21, z), seite + Vector3(0, 1.20 if z < 1 else HOEHE + 1.005, z), 0.064, OCKER)
		for h: float in [0.51, 1.005]:
			var ecke := seite + Vector3(0, HOEHE + h, 1.95)
			_stab(hof, seite + Vector3(0, 0.195 + h, 0.15), ecke, 0.052, OCKER)
			_stab(hof, ecke, seite + Vector3(0, HOEHE + h, 3.05), 0.052, OCKER)
	for h: float in [0.065, 0.51, 1.005]:
		hof._teil(p + Vector3(0, HOEHE + h, 3.05), Vector3(1.29, 0.12 if h < 0.1 else 0.052, 0.052), OCKER)
	hof._box(p + Vector3(0, HOEHE + 0.50, 3.05), Vector3(1.29, 1.0, 0.06), false)


static func _werkzeugwagen(hof, p: Vector3, farbe: Color) -> void:
	hof._box(p + Vector3(0, 0.55, -0.07), Vector3(0.80, 1.10, 1.40))
	hof._teil(p + Vector3.UP * 0.60, Vector3(0.72, 0.87, 1.23), farbe)
	hof._teil(p + Vector3.UP * 1.06, Vector3(0.78, 0.07, 1.26), EISEN)
	for i in 5:
		hof._teil(p + Vector3(0.37, 0.30 + 0.156 * i, 0), Vector3(0.035, 0.045, 1.13), EISEN, hof.NAH)
		hof._teil(p + Vector3(0.395, 0.31 + 0.156 * i, 0), Vector3(0.038, 0.022, 0.72), KALK, hof.NAH)
	for s: float in [-1, 1]:
		for t: float in [-1, 1]:
			_rolle(hof, p + Vector3(s * 0.27, 0, t * 0.50), 0.08)
		hof._teil(p + Vector3(s * 0.28, 0.94, -0.706), Vector3(0.048, 0.048, 0.23), EISEN, hof.NAH)
	hof._teil(p + Vector3(0, 0.94, -0.82), Vector3(0.60, 0.048, 0.048), EISEN, hof.NAH)
	# Tragkasten mit Bügel und eine Reihe Stecknüsse auf der Arbeitsplatte.
	hof._teil(p + Vector3(-0.09, 1.185, 0.28), Vector3(0.41, 0.18, 0.51), LACK, hof.NAH)
	for z: float in [0.09, 0.47]:
		hof._teil(p + Vector3(-0.09, 1.33, z), Vector3(0.03, 0.12, 0.03), EISEN, hof.NAH)
	hof._teil(p + Vector3(-0.09, 1.39, 0.28), Vector3(0.03, 0.03, 0.41), HOLZ, hof.NAH)
	for i in 5:
		var d := 0.054 + 0.009 * i
		hof._teil(p + Vector3(0.23, 1.095 + 0.5 * d, -0.52 + 0.106 * i), Vector3.ONE * d, KALK, hof.NAH)


static func _werkbank(hof) -> void:
	hof._box(Vector3(-132.91, 1.39, -8.35), Vector3(1.05, 0.98, 5.75))
	hof._teil(Vector3(-132.91, 1.83, -8.35), Vector3(1.05, 0.11, 5.75), HOLZ)
	for z: float in [-10.98, -8.35, -5.72]:
		for x: float in [-133.28, -132.55]:
			hof._teil(Vector3(x, 1.34, z), Vector3(0.12, 0.88, 0.12), EISEN)
	hof._teil(Vector3(-132.92, 1.16, -8.35), Vector3(0.85, 0.08, 5.52), LACK)
	hof._teil(Vector3(-133.41, 2.65, -8.35), Vector3(0.14, 1.24, 5.76), EISEN)
	for i in 8:
		var z := -10.95 + i * 0.25
		var h := 0.21 + 0.044 * i
		hof._teil(Vector3(-133.31, 2.93 - h * 0.5, z), Vector3(0.04, h, 0.05), KALK, hof.NAH)
		for s: float in [-1, 1]:
			_stab(hof, Vector3(-133.31, 2.93, z), Vector3(-133.31, 3.02, z + s * 0.056), 0.043, KALK, true)
	for i in 5:
		var z := -8.51 + i * 0.61
		hof._teil(Vector3(-133.13, 2.2, z), Vector3(0.43, 0.26, 0.55), LACK if i % 2 == 1 else ZINNOBER, hof.NAH)
		hof._teil(Vector3(-132.90, 2.2, z), Vector3(0.02, 0.079, 0.23), KALK, hof.NAH)
	# Schraubstock an der Tischkante.
	hof._teil(Vector3(-132.59, 2.01, -10.58), Vector3(0.46, 0.24, 0.25), LACK)
	for x: float in [-132.72, -132.46]:
		hof._teil(Vector3(x, 2.16, -10.58), Vector3(0.078, 0.19, 0.27), EISEN, hof.NAH)
	hof._teil(Vector3(-132.33, 2.03, -10.58), Vector3(0.23, 0.05, 0.05), KALK, hof.NAH)
	hof._teil(Vector3(-132.23, 2.02, -10.58), Vector3(0.03, 0.32, 0.03), EISEN, hof.NAH)
	hof._teil(Vector3(-133.13, 3.42, -8.35), Vector3(0.84, 0.13, 5.73), LACK)
	hof._teil(Vector3(-132.97, 3.34, -8.35), Vector3(0.25, 0.05, 5.33), LAMPE, hof.LICHTER)


static func _regal(hof, x: float, z: float) -> void:
	hof._box(Vector3(x, 2.26, z), Vector3(1.00, 2.72, 3.14))
	for s: float in [-1, 1]:
		for t: float in [-1, 1]:
			hof._teil(Vector3(x + s * 0.46, 2.26, z + t * 1.53), Vector3(0.08, 2.72, 0.08), LACK)
	for i in 4:
		var y := 1.01 + 0.80 * i
		hof._teil(Vector3(x, y, z), Vector3(1.0, 0.085, 3.1), OCKER)
		if i == 3:
			break
		for k in 4:
			var h := 0.33 + 0.09 * posmod(i + k + int(z), 4)
			var p := Vector3(x, y + 0.04 + h * 0.5, z - 1.08 + 0.72 * k)
			hof._teil(p, Vector3(0.80, h, 0.63), HOLZ if (i + k) % 3 != 0 else PATINA)
			hof._teil(p + Vector3.RIGHT * 0.41, Vector3(0.025, 0.135, 0.29), KALK, hof.NAH)
