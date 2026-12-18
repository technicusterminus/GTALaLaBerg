extends RefCounted
## Ein lokales Netz je Variante. +Z zeigt zur Strasse, Y nach oben.
## Farben im selben Vertexpuffer halten den Aufwand bei einer Oberflaeche.
const KALK := Color("e1d5bc")
const ZINK := Color("566568")
const GLAS := Color("608195")
const MESSING := Color("c9a465")
var _st := SurfaceTool.new()
var _box := BoxMesh.new()


func _teil(mitte: Vector3, groesse: Vector3, farbe: Color, drehung := Basis.IDENTITY, glas := false) -> void:
	_box.size = groesse
	var a := _box.get_mesh_arrays()
	for i in a[Mesh.ARRAY_INDEX]:
		var punkt: Vector3 = a[Mesh.ARRAY_VERTEX][i]
		var ton := farbe
		# Dunkler Innenraum unten, kuehler Himmelsanteil oben.
		if glas:
			var h := punkt.y / groesse.y + 0.5
			var rand := punkt.x / groesse.x
			ton = farbe.darkened(0.62).lerp(farbe.lightened(0.24), h * 0.91 + rand * 0.09)
		_st.set_color(ton.srgb_to_linear())
		_st.set_normal(drehung * a[Mesh.ARRAY_NORMAL][i])
		_st.add_vertex(mitte + drehung * a[Mesh.ARRAY_VERTEX][i])


func _fertig() -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.67
	_st.set_material(mat)
	_st.index()
	return _st.commit()


func portal(stil: int) -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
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
	return _fertig()


func erker(holz: bool) -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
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
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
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
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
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
