extends RefCounted
## Ein lokales Netz je Variante. +Z zeigt zur Strasse, Y nach oben.
## Farben im selben Vertexpuffer halten den Aufwand bei einer Oberflaeche.
const KALK := Color("e1d5bc")
const ZINK := Color("566568")
const GLAS := Color("608195")
const MESSING := Color("c9a465")
var _st := SurfaceTool.new()
var _box := BoxMesh.new()
## Stoffarten in shader/hausteil.gdshader.
enum {LACK, LASUR, STEIN, BLECH, SCHEIBE, MESSINGTEIL, GLATT}
var _kalk := STEIN                  ## am Erker ist die Kalkfarbe gestrichenes Holz
var _holz := LACK
var _nummer := 0


func _beginne(holz := LACK, kalk := STEIN) -> void:
	_holz = holz
	_kalk = kalk
	_nummer = 0
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)


func _stoff(farbe: Color, glas: bool) -> int:
	if glas or farbe.is_equal_approx(GLAS.lightened(0.24)):
		return SCHEIBE
	if farbe.is_equal_approx(KALK):
		return _kalk
	if farbe.is_equal_approx(ZINK) or farbe.is_equal_approx(ZINK.darkened(0.3)):
		return BLECH
	return MESSINGTEIL if farbe.is_equal_approx(MESSING) else (LASUR if _holz == LACK and farbe.r > farbe.b * 2.2 and farbe.g > farbe.r * 0.4 else _holz)


func _teil(mitte: Vector3, groesse: Vector3, farbe: Color, drehung := Basis.IDENTITY, glas := false) -> void:
	_box.size = groesse
	var a := _box.get_mesh_arrays()
	_nummer += 1
	var kennung := Vector2(_stoff(farbe, glas), fposmod(_nummer * 0.618, 1.0))
	for i in a[Mesh.ARRAY_INDEX]:
		var punkt: Vector3 = a[Mesh.ARRAY_VERTEX][i]
		var ton := farbe
		# Dunkler Innenraum unten, kuehler Himmelsanteil oben.
		if glas:
			var h := punkt.y / groesse.y + 0.5
			var rand := punkt.x / groesse.x
			ton = farbe.darkened(0.62).lerp(farbe.lightened(0.24), h * 0.91 + rand * 0.09)
		_st.set_color(ton.srgb_to_linear())
		# Die Faser laeuft auf jeder Seite in Richtung der laengeren Kante.
		var normale: Vector3 = a[Mesh.ARRAY_NORMAL][i]
		var quer := 1 if absf(normale.x) > 0.5 else 0
		var laengs := 1 if absf(normale.z) > 0.5 else 2
		# Bei Stein bleibt es senkrecht, dort laeuft das Wasser herunter.
		if groesse[quer] > groesse[laengs] and kennung.x != STEIN:
			var tausch := quer
			quer = laengs
			laengs = tausch
		_st.set_custom(0, Color(punkt[quer], punkt[laengs], groesse[quer] * 0.5, groesse[laengs] * 0.5))
		_st.set_uv(kennung)
		_st.set_normal(drehung * normale)
		_st.add_vertex(mitte + drehung * a[Mesh.ARRAY_VERTEX][i])


func _fertig(am_boden := false) -> ArrayMesh:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/hausteil.gdshader")
	mat.set_shader_parameter("fuss", 1.0 if am_boden else 0.0)
	_st.set_material(mat)
	_st.index()
	return _st.commit()


## Haustuer der Siedlung, 1,10 x 2,25 m: Rahmenhoelzer mit Fuellungen und Glasfeldern.
func haustuer(art: String, lack: Color) -> ArrayMesh:
	_beginne(LASUR if art == "tuer_braun" else LACK)
	var eisen := Color("2c2d2e")
	_teil(Vector3(0,1.125,0.027),Vector3(1.10,2.25,0.034),lack.darkened(0.16))
	for s in [-1,1]:
		_teil(Vector3(0.485*s,1.125,0.052),Vector3(0.13,2.25,0.04),lack)
	for y: float in [0.10,0.72,2.17]:
		_teil(Vector3(0,y,0.051),Vector3(0.84,0.20 if y<0.2 else 0.15,0.038),lack)
	# Untere Kassette mit aufgesetztem Spiegel.
	for x: float in [-0.21,0.21]:
		_teil(Vector3(x,0.422,0.050),Vector3(0.32,0.35,0.024),lack.lightened(0.05))
	_teil(Vector3(0,0.422,0.051),Vector3(0.07,0.45,0.036),lack)
	match art:
		"tuer_gruen":
			for y: float in [1.02,1.445,1.87]:
				_teil(Vector3(0,y,0.052),Vector3(0.78,0.33,0.018),GLAS,Basis.IDENTITY,true)
			for y: float in [1.2325,1.6575]:
				_teil(Vector3(0,y,0.053),Vector3(0.84,0.075,0.04),lack)
		"tuer_rot":
			_teil(Vector3(-0.25,1.445,0.052),Vector3(0.28,1.24,0.018),GLAS,Basis.IDENTITY,true)
			for i in 4:
				_teil(Vector3(-0.045+0.135*i,1.445,0.050),Vector3(0.122,1.29,0.026),lack.lightened(0.03))
		"tuer_weiss":
			_teil(Vector3(0,1.445,0.052),Vector3(0.80,1.24,0.018),GLAS,Basis.IDENTITY,true)
			_teil(Vector3(0,1.445,0.060),Vector3(0.05,1.30,0.032),lack)
			_teil(Vector3(0,1.70,0.060),Vector3(0.84,0.045,0.030),lack)
		_:
			_teil(Vector3(0,1.445,0.052),Vector3(0.36,1.14,0.018),GLAS,Basis.IDENTITY,true)
			for s in [-1,1]:
				_teil(Vector3(0.21*s,1.445,0.058),Vector3(0.06,1.29,0.034),lack)
				_teil(Vector3(0.33*s,1.445,0.050),Vector3(0.155,1.20,0.024),lack.lightened(0.04))
	_teil(Vector3(0,0.075,0.077),Vector3(1.0,0.15,0.012),ZINK)
	_holz = GLATT
	_teil(Vector3(0.485,1.05,0.078),Vector3(0.045,0.24,0.012),eisen)
	_teil(Vector3(0.425,1.09,0.112),Vector3(0.15,0.024,0.022),eisen)
	_teil(Vector3(0.485,1.09,0.096),Vector3(0.022,0.022,0.03),eisen)
	return _fertig(true)


## Futter der Haustuer, 1 m hoch, wird auf die Oeffnung gestreckt. Reicht von der Wand bis vor
## die 10 cm tiefe Sockelschale, damit die Tuer nicht hinter den Steinen steht.
func tuerfutter() -> ArrayMesh:
	_beginne()
	for s in [-1,1]:
		_teil(Vector3(0.61*s,0.5,0.10),Vector3(0.12,1.0,0.20),Color(0.86,0.85,0.81))
	return _fertig()


func tuersturz() -> ArrayMesh:
	_beginne()
	_teil(Vector3(0,0.045,0.105),Vector3(1.34,0.09,0.21),Color(0.86,0.85,0.81))
	_teil(Vector3(0,0.105,0.120),Vector3(1.42,0.035,0.24),ZINK)
	return _fertig()


## Oberlicht, 1 m hoch, wird gestreckt.
func oberlicht() -> ArrayMesh:
	_beginne()
	_teil(Vector3(0,0.5,0.025),Vector3(1.10,1.0,0.03),GLAS,Basis.IDENTITY,true)
	for x: float in [-0.53,0.0,0.53]:
		_teil(Vector3(x,0.5,0.045),Vector3(0.045,1.0,0.03),Color(0.80,0.79,0.75))
	return _fertig()


## Einfache Bauteile aus einem Stoff: je Eintrag Mitte, Groesse, Farbe und Stoffart.
func stuecke(liste: Array) -> ArrayMesh:
	_beginne()
	for s: Array in liste:
		_holz = s[3]
		_teil(s[0],s[1],s[2])
	return _fertig()


## Fensterladen, 48 cm breit: Rahmenhoelzer, schraege Lamellen, Baender aus Eisen.
func laden(lack: Color) -> ArrayMesh:
	_beginne()
	_teil(Vector3(0,0.775,0.014),Vector3(0.46,1.53,0.012),lack.darkened(0.45))
	for s in [-1,1]:
		_teil(Vector3(0.215*s,0.775,0.036),Vector3(0.05,1.55,0.036),lack)
	for y: float in [0.035,0.775,1.515]:
		_teil(Vector3(0,y,0.035),Vector3(0.38,0.07,0.034),lack)
	var schraeg := Basis(Vector3.RIGHT,-0.62)
	for feld in 2:
		for i in 9:
			_teil(Vector3(0,0.108+0.740*feld+0.0735*i,0.036),Vector3(0.385,0.062,0.011),lack.lightened(0.06),schraeg)
	_holz = GLATT
	for y: float in [0.22,1.33]:
		_teil(Vector3(0,y,0.0565),Vector3(0.44,0.026,0.005),Color("2c2d2e"))
	return _fertig()


## Balkon der Nachkriegszeit: Betonplatte mit Tropfkante, Felder aus Faserzement, Stahlrahmen.
func balkon(farbe: Color) -> ArrayMesh:
	_beginne(STEIN)
	var eisen := Color("3d4143")
	_teil(Vector3(0,-0.08,0.65),Vector3(2.60,0.16,1.30),Color(0.62,0.61,0.58))
	_teil(Vector3(0,-0.175,1.27),Vector3(2.60,0.03,0.04),Color(0.50,0.49,0.46))
	for i in 3:
		_teil(Vector3(0.855*(i-1),0.50,1.262),Vector3(0.825,0.80,0.022),farbe)
	for s in [-1,1]:
		for i in 2:
			_teil(Vector3(1.262*s,0.50,0.335+0.60*i),Vector3(0.022,0.80,0.565),farbe)
	_holz = GLATT
	for x: float in [-1.28,-0.4275,0.4275,1.28]:
		_teil(Vector3(x,0.49,1.262),Vector3(0.035,0.98,0.04),eisen)
	for s in [-1,1]:
		for z: float in [0.03,0.635]:
			_teil(Vector3(1.262*s,0.49,z),Vector3(0.04,0.98,0.032),eisen)
		_teil(Vector3(1.27*s,1.0,0.64),Vector3(0.055,0.035,1.28),eisen)
	_teil(Vector3(0,1.0,1.27),Vector3(2.62,0.035,0.06),eisen)
	for y: float in [0.085,0.915]:
		_teil(Vector3(0,y,1.262),Vector3(2.56,0.022,0.034),eisen)
	return _fertig()


func portal(stil: int) -> ArrayMesh:
	_beginne(LASUR if stil == 1 else LACK)
	var lack: Color = [Color("274c45"),Color("7a4131"),Color("385267")][stil]
	# Auf der .10 m tiefen Sockelschale. Gewaende mit Ruecksprung zum Tuerblatt.
	_teil(Vector3(0,1.31,0.054),Vector3(1.46,2.78,0.15),lack)
	for s in [-1,1]:
		_teil(Vector3(0.705*s,1.33,0.105),Vector3(0.16,2.78,0.24),KALK)
		_teil(Vector3(0.60*s,1.34,0.155),Vector3(0.06,2.68,0.066),lack.lightened(0.16))
	_teil(Vector3(0,0.01,0.13),Vector3(1.57,0.18,0.29),ZINK)
	_teil(Vector3(0,2.71,0.12),Vector3(1.65,0.125,0.28),KALK)
	_teil(Vector3(0,2.81,0.14),Vector3(1.74,0.08,0.34),ZINK)
	_teil(Vector3(0,2.46,0.14),Vector3(1.12,0.285,0.035),GLAS,Basis.IDENTITY,true)
	for i in [-1,0,1]:
		_teil(Vector3(0.27*i,2.46,0.166),Vector3(0.032,0.30,0.038),lack)
	var fluegel := 2 if stil==1 else 1
	for i in fluegel:
		var x := (i-0.5*(fluegel-1))*0.565
		var b := 1.03/fluegel
		_teil(Vector3(x,1.51,0.142),Vector3(b,1.31,0.026),GLAS if stil!=1 else lack.darkened(0.27),Basis.IDENTITY,stil!=1)
		_teil(Vector3(x,0.454,0.143),Vector3(b,0.523,0.03),lack.darkened(0.41))
		_teil(Vector3(x,0.454,0.164),Vector3(b-0.082,0.452,0.028),lack.lightened(0.09))
		_teil(Vector3(x,0.772,0.16),Vector3(b,0.037,0.062),MESSING)
		if stil!=2:
			_teil(Vector3(x,1.69,0.166),Vector3(b,0.053,0.04),lack)
			_teil(Vector3(x,1.51,0.166),Vector3(0.045,1.31,0.04),lack)
	_teil(Vector3(0.49 if stil!=1 else 0.078,1.08,0.20),Vector3(0.036,0.34,0.105),MESSING)
	return _fertig(true)


func erker(holz: bool) -> ArrayMesh:
	_beginne(LACK, LACK)
	var rahmen := Color("75452e") if holz else KALK
	var sockel := Color("38584e") if holz else Color("b79670")
	# Bruestung, Konsolen und nach vorne geneigte Blechabdeckung.
	_teil(Vector3(0,-0.195,0.272),Vector3(1.61,0.51,0.65),sockel)
	for s in [-1,1]:
		_teil(Vector3(0.55*s,-0.58,0.16),Vector3(0.156,0.35,0.46),rahmen,Basis(Vector3.RIGHT,-0.46))
		_teil(Vector3(0.395*s,-0.20,0.604),Vector3(0.674,0.34,0.043),rahmen)
		_teil(Vector3(0.395*s,-0.20,0.627),Vector3(0.593,0.27,0.03),sockel)
	_teil(Vector3(0,0.038,0.30),Vector3(1.74,0.092,0.706),rahmen)
	_teil(Vector3(0,1.62,0.286),Vector3(1.68,0.164,0.69),rahmen)
	_teil(Vector3(0,1.76,0.289),Vector3(1.79,0.128,0.80),ZINK,Basis(Vector3.RIGHT,0.19))
	for s in [-1,1]:
		_teil(Vector3(0.766*s,0.81,0.27),Vector3(0.076,1.5,0.61),GLAS.darkened(0.16),Basis.IDENTITY,true)
		_teil(Vector3(0.758*s,0.82,0.557),Vector3(0.105,1.52,0.111),rahmen)
		_teil(Vector3(0.76*s,0.82,0.024),Vector3(0.11,1.52,0.11),rahmen)
		_teil(Vector3(0.77*s,1.18,0.27),Vector3(0.09,0.064,0.56),rahmen)
	_teil(Vector3(0,0.81,0.55),Vector3(1.47,1.5,0.052),GLAS,Basis.IDENTITY,true)
	_teil(Vector3(0,1.36,0.58),Vector3(1.47,0.34,0.019),GLAS.lightened(0.24))
	_teil(Vector3(0,1.18,0.59),Vector3(1.49,0.067,0.07),rahmen)
	for x in [-0.26,0.26]:
		_teil(Vector3(x,0.82,0.587),Vector3(0.065,1.5,0.067),rahmen)
	return _fertig()


func schleppgaube(breit: bool) -> ArrayMesh:
	_beginne(LACK, LACK)
	var b := 1.91 if breit else 1.27
	var wange := ZINK if breit else Color("89614b")
	# Front auf der Dachhaut, Seiten nach hinten ins ansteigende Dach.
	_teil(Vector3(0,0.46,-0.045),Vector3(b,1.36,0.125),wange)
	_teil(Vector3(0,0.56,0.043),Vector3(b-0.23,0.894,0.075),KALK)
	_teil(Vector3(0,0.56,0.09),Vector3(b-0.365,0.76,0.043),GLAS,Basis.IDENTITY,true)
	if breit:
		for x in [-0.26,0.26]:
			_teil(Vector3(x,0.56,0.125),Vector3(0.065,0.80,0.042),KALK)
	else:
		_teil(Vector3(0,0.56,0.125),Vector3(0.065,0.80,0.042),KALK)
	_teil(Vector3(0,0.11,0.08),Vector3(b,0.059,0.18),ZINK)
	for s in [-1,1]:
		_teil(Vector3(s*(b-0.11)*0.5,0.55,-0.97),Vector3(0.11,1.36,1.94),wange,Basis(Vector3.RIGHT,0.113))
	_teil(Vector3(0,1.25,-0.914),Vector3(b+0.19,0.104,2.26),ZINK,Basis(Vector3.RIGHT,0.113))
	_teil(Vector3(0,1.088,0.214),Vector3(b+0.20,0.068,0.075),ZINK.darkened(0.3))
	return _fertig()


# Anbauteile vor der Torhaut des Wohnhofs, Ursprung an der Torachse.
func hoftor(stil: int) -> ArrayMesh:
	_beginne(GLATT, GLATT)
	var lack: Color = [Color("698381"),Color("ada697"),Color("727b88")][stil]
	var gummi := Color("343b3c")
	for seite in [-1,1]:
		_teil(Vector3(seite*1.165,1.08,0.266),Vector3(0.065,2.16,0.079),lack)
		_teil(Vector3(seite*1.123,1.08,0.28),Vector3(0.017,2.16,0.023),gummi)
	_teil(Vector3(0,0.061,0.283),Vector3(2.25,0.044,0.034),gummi)
	_teil(Vector3(0,0.83,0.29),Vector3(0.108,0.154,0.024),lack)
	_teil(Vector3(0,0.785,0.306),Vector3(0.023,0.03,0.014),gummi)
	if stil==0:
		# Drei schmale Oberlichter mit Gummidichtung.
		for x in [-0.65,0.0,0.65]:
			_teil(Vector3(x,1.668,0.285),Vector3(0.536,0.189,0.023),gummi)
			_teil(Vector3(x,1.668,0.299),Vector3(0.496,0.152,0.014),GLAS,Basis.IDENTITY,true)
	elif stil==1:
		for x in [-0.78,0.78]:
			for i in 4:
				_teil(Vector3(x,0.361+0.031*i,0.283),Vector3(0.38,0.016,0.024),ZINK)
	else:
		_teil(Vector3(-1.338,1.54,0.246),Vector3(0.16,0.24,0.104),ZINK)
		_teil(Vector3(-1.338,1.54,0.307),Vector3(0.125,0.184,0.033),KALK)
	return _fertig()

## Französisches Fenster. Das Gitter sitzt auf zwei Konsolen vor dem
## Fensterbrett. Offene Seiten und zurücklaufende Handläufe bleiben in
## der Schrägansicht sichtbar. Je Variante ein gemeinsames Netz.
func fenstergitter(alt: bool) -> ArrayMesh:
	_beginne()
	var eisen := Color("304441") if alt else Color("4a5155")
	var metall := Color("a58961") if alt else Color("8d9799")
	_teil(Vector3(0,-0.086,0.168),Vector3(1.24,0.066,0.355),KALK if alt else ZINK)
	for x: float in [-0.555,0.555]:
		_teil(Vector3(x,-0.17,0.114),Vector3(0.065,0.062,0.32),eisen,Basis(Vector3.RIGHT,-0.69))
		_teil(Vector3(x,0.296,0.302),Vector3(0.035,0.69,0.035),eisen)
		_teil(Vector3(x,0.641,0.18),Vector3(0.042,0.04,0.283),metall)
	_teil(Vector3(0,0.642,0.302),Vector3(1.16,0.042,0.047),metall)
	_teil(Vector3(0,0.057,0.302),Vector3(1.115,0.033,0.03),eisen)
	if alt:
		for i in range(-4,5):
			_teil(Vector3(i*0.113,0.35,0.302),Vector3(0.018,0.565,0.018),eisen)
		for i in [-3,0,3]:
			_teil(Vector3(i*0.113,0.36,0.315),Vector3(0.088,0.088,0.023),metall,Basis(Vector3.BACK,PI*0.25))
	else:
		for i in range(1,5):
			_teil(Vector3(0,0.059+i*0.116,0.302),Vector3(1.095,0.019,0.022),eisen)
	return _fertig()


## Seiten und vorspringender Sturz bilden eine Schale um die bestehende
## Auslage. Die Breite wird beim Instanzieren an die Geländestufe angepasst.
func ladenrahmen() -> ArrayMesh:
	_beginne(LASUR)
	var eiche := Color("694533")
	for x: float in [-0.482,0.482]:
		_teil(Vector3(x,1.14,0.064),Vector3(0.036,2.28,0.15),eiche)
		_teil(Vector3(x,1.14,0.151),Vector3(0.015,2.28,0.032),KALK)
		_teil(Vector3(x,0.099,0.12),Vector3(0.045,0.215,0.13),ZINK)
	_teil(Vector3(0,0.022,0.103),Vector3(0.96,0.074,0.224),ZINK)
	_teil(Vector3(0,2.272,0.088),Vector3(1,0.105,0.204),eiche)
	_teil(Vector3(0,2.232,0.199),Vector3(0.969,0.019,0.025),MESSING)
	_teil(Vector3(0,2.35,0.137),Vector3(1,0.057,0.302),KALK)
	_teil(Vector3(0,2.398,0.156),Vector3(1,0.027,0.345),ZINK,Basis(Vector3.RIGHT,0.082))
	return _fertig()
