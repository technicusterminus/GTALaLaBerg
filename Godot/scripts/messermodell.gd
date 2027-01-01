extends RefCounted
## Eigener Entwurf in Millimetern. Die Faust umschließt den Ursprung, die
## Spitze zeigt zum Daumen (+Y), die geschliffene Seite nach vorn (-Z).

const STAHL := Color("8c9ba9")
const LICHT := Color("dae2e7")
const RUECKEN := Color("526272")
const MESSING := Color("bf955e")
const NUSS := Color("703c29")
static var _netz: ArrayMesh
var _metall := SurfaceTool.new()
var _holz := SurfaceTool.new()


static func netz() -> ArrayMesh:
	if _netz == null:
		var form = new()
		_netz = form._bauen()
	return _netz


func _bauen() -> ArrayMesh:
	_metall.begin(Mesh.PRIMITIVE_TRIANGLES)
	_holz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_griff()
	_klinge()
	var ergebnis := ArrayMesh.new()
	for werkstoff: SurfaceTool in [_metall, _holz]:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.metallic = 0.67 if werkstoff == _metall else 0.02
		mat.roughness = 0.29 if werkstoff == _metall else 0.56
		werkstoff.set_material(mat)
		werkstoff.index()
		werkstoff.commit(ergebnis)
	return ergebnis


func _dreieck(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal((c - a).cross(b - a).normalized())
	st.add_vertex(a * 0.001)
	st.add_vertex(b * 0.001)
	st.add_vertex(c * 0.001)


## Ein Querschnitt je Höhe, ein Farbwert je Längsfacette.
func _mantel(st: SurfaceTool, unten: PackedVector3Array, oben: PackedVector3Array, farben: Array) -> void:
	for i in unten.size():
		var j := (i + 1) % unten.size()
		st.set_color(farben[i % farben.size()])
		_dreieck(st, unten[i], unten[j], oben[i])
		_dreieck(st, oben[i], unten[j], oben[j])


func _abschluss(st: SurfaceTool, ring: PackedVector3Array, oben: bool, farbe: Color) -> void:
	st.set_color(farbe)
	for i in range(1, ring.size() - 1):
		_dreieck(st, ring[0], ring[i if oben else i + 1], ring[i + 1 if oben else i])


func _oval(y: float, rx: float, rz: float, z := 0.0) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in 20:
		var winkel := TAU * i / 20.0
		ring.append(Vector3(rx * cos(winkel), y, z + rz * sin(winkel)))
	return ring


func _griff() -> void:
	# Abgesetzte Kappe, leicht bauchiger Nussbaumgriff und Messingzwingen.
	var a := _oval(-63, 9, 13, 1)
	_abschluss(_metall, a, false, RUECKEN)
	for p: Vector4 in [Vector4(-61, 13, 17, 1), Vector4(-56, 13, 17, 1),
			Vector4(-54, 12, 16, 1), Vector4(-38, 11, 14, 1), Vector4(-8, 13, 16, 0),
			Vector4(21, 12, 15, 0), Vector4(42, 10, 13, 1), Vector4(53, 12, 15, 0),
			Vector4(56, 12, 15, 0), Vector4(58, 13, 26, -6), Vector4(63, 13, 26, -6),
			Vector4(65, 11, 24, -6)]:
		var b := _oval(p.x, p.y, p.z, p.w)
		if p.x > -54 and p.x <= 53:
			_mantel(_holz, a, b, [NUSS, Color("7c442c"), Color("723c25"), Color("673522"), Color("814a30")])
		else:
			var ton := MESSING if p.x == -54 or p.x == 56 else (RUECKEN if p.x == -56 or p.x == 63 else STAHL)
			_mantel(_metall, a, b, [ton])
		a = b
	_abschluss(_metall, a, true, STAHL)
	# Zwei quer sitzende, leicht gewölbte Nieten.
	for paar: Vector2 in [Vector2(-38, 11), Vector2(21, 12)]:
		for seite: float in [-1.0, 1.0]:
			var achse := Transform3D(Basis(Vector3.BACK, -seite * PI / 2.0), Vector3(0, paar.x, 0))
			var kopf := achse * _oval(paar.y + 0.6, 2.3, 2.3)
			_mantel(_metall, achse * _oval(paar.y - 1.2, 3.2, 3.2), kopf, [MESSING])
			_abschluss(_metall, kopf, true, MESSING)


func _klinge() -> void:
	# Der Rücken fällt zur Spitze ab. Breite Flanken, feine Rückenfasen und
	# der zweite Schliff an der Schneide reflektieren das Licht getrennt.
	var a := PackedVector3Array()
	var farben := [STAHL, RUECKEN, LICHT, RUECKEN, STAHL, Color("b1c0c9"),
			LICHT, LICHT, Color("b1c0c9")]
	for p: Vector4 in [Vector4(64, -15, 14, 2.3), Vector4(76, -15, 14, 2.3),
			Vector4(80, -20, 14, 2.3), Vector4(143, -20, 14, 2.0),
			Vector4(173, -18, 13, 1.8), Vector4(196, -12, 10, 1.4),
			Vector4(214, -4, 6, 0.8), Vector4(222, 1, 3, 0.35)]:
		var b := PackedVector3Array()
		for f: Vector2 in [Vector2(1, 0.43), Vector2(1, 0.92), Vector2(0.65, 1), Vector2(-0.65, 1),
				Vector2(-1, 0.92), Vector2(-1, 0.43), Vector2(-0.25, 0.06), Vector2.ZERO, Vector2(0.25, 0.06)]:
			b.append(Vector3(f.x * p.w, p.x, lerpf(p.y, p.z, f.y)))
		if a.is_empty():
			_abschluss(_metall, b, false, STAHL)
		else:
			_mantel(_metall, a, b, farben)
		a = b
	for i in a.size():
		_metall.set_color(farben[i])
		_dreieck(_metall, a[i], a[(i + 1) % a.size()], Vector3(0, 224, 2))
