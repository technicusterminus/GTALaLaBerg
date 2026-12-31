extends RefCounted
## Turmkopf des Schmalzturms nach Fotos: Schaft bis zur Traufe auf 43,2 m, buntes Winkeldach,
## offene Glockenlaterne und Spitzhelm. Das LoD2 kennt nur eine gerade Pyramide ab 35 m; die
## Shader blenden sie ab SOCKEL aus (turmkopf_ersetzt in turmkopf.gdshaderinc).
## Ein einziges Netz, von Weitem sichtbar, deshalb nicht an einen Sektor gebunden.
const MITTE := Vector3(49.65, 0.0, -18.60)
const ACHSE := Vector3(0.9265, 0.0, 0.3763)
const SOCKEL := 33.2
const TRAUFE := 43.2
const HALB := 3.5

var _st := SurfaceTool.new()


func baue(eltern: Node3D) -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mantel([[HALB, SOCKEL], [HALB, TRAUFE]], 0)
	_mantel([[HALB + 0.10, TRAUFE - 0.42], [HALB + 0.16, TRAUFE - 0.02]], 4)
	_mantel([[HALB + 0.34, TRAUFE - 0.02], [HALB + 0.42, TRAUFE + 0.06]], 3)
	_deckel(HALB + 0.42, TRAUFE - 0.02)
	# Unten ausschwingendes Zeltdach.
	_mantel([[3.92, TRAUFE + 0.06], [3.36, TRAUFE + 0.62], [2.70, TRAUFE + 1.52],
			[2.02, TRAUFE + 2.75], [1.44, TRAUFE + 4.15]], 1)
	var laterne := TRAUFE + 4.15
	_mantel([[1.44, laterne], [1.68, laterne + 0.10], [1.68, laterne + 0.26], [1.30, laterne + 0.34]], 3)
	_deckel(1.68, laterne + 0.30)
	var kopf := laterne + 2.55
	for seite in 4:
		var dreh := Basis(Vector3.UP, seite * PI * 0.5)
		_quader(dreh * Vector3(1.26, 0, 1.26), Vector3(0.24, kopf - laterne - 0.2, 0.24), laterne + 0.3)
		for x: float in [-0.42, 0.42]:
			_quader(dreh * Vector3(x, 0, 1.28), Vector3(0.14, kopf - laterne - 0.2, 0.14), laterne + 0.3)
		for x: float in [-0.84, 0.0, 0.84]:
			_quader(dreh * Vector3(x, 0, 1.28), Vector3(0.74, 0.30, 0.12) if seite % 2 == 0
					else Vector3(0.12, 0.30, 0.74), kopf - 0.30)
	_glocke(laterne + 0.95)
	_mantel([[1.36, kopf], [1.56, kopf + 0.14], [1.80, kopf + 0.28]], 3)
	_deckel(1.36, kopf + 0.02)
	_mantel([[1.86, kopf + 0.26], [1.52, kopf + 0.62], [1.12, kopf + 1.75], [0.36, kopf + 5.10]], 2)
	var helm := kopf + 5.10
	_mantel([[0.36, helm - 0.05], [0.40, helm + 0.25], [0.52, helm + 0.42], [0.50, helm + 0.52],
			[0.24, helm + 0.72], [0.13, helm + 1.02], [0.13, helm + 1.16]], 3)
	_kugel(Vector3(0, helm + 1.46, 0), 0.34, 3)
	_quader(Vector3.ZERO, Vector3(0.05, 1.9, 0.05), helm + 1.7)
	_kugel(Vector3(0, helm + 2.2, 0), 0.10, 5)
	_quader(Vector3(0.36, 0, 0), Vector3(0.70, 0.34, 0.03), helm + 2.75, 5)
	_quader(Vector3(-0.24, 0, 0), Vector3(0.44, 0.06, 0.03), helm + 2.89, 5)
	_st.index()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/schmalzturm.gdshader")
	_st.set_material(mat)
	var netz := MeshInstance3D.new()
	netz.name = "Schmalzturmkopf"
	netz.mesh = _st.commit()
	netz.transform = Transform3D(Basis(ACHSE, Vector3.UP, ACHSE.cross(Vector3.UP)), MITTE)
	eltern.add_child(netz)
	var koerper := StaticBody3D.new()
	for teil: Array in [[HALB * 2.0, SOCKEL, TRAUFE], [4.6, TRAUFE, laterne], [2.8, laterne, kopf + 1.2]]:
		var kasten := BoxShape3D.new()
		kasten.size = Vector3(teil[0], teil[2] - teil[1], teil[0])
		var form := CollisionShape3D.new()
		form.shape = kasten
		form.position.y = (teil[1] + teil[2]) * 0.5
		koerper.add_child(form)
	netz.add_child(koerper)


func _ecke(p: Vector3, n: Vector3, uv: Vector2, teil: int, uhr := 0.0) -> void:
	_st.set_normal(n)
	_st.set_uv(uv)
	_st.set_uv2(Vector2(teil, uhr))
	_st.add_vertex(p)


## Vierseitiger Mantel aus Ringen [halbe Breite, Hoehe]; UV.y laeuft am Hang entlang.
func _mantel(ringe: Array, teil: int) -> void:
	for seite in 4:
		var aussen := Vector3.RIGHT.rotated(Vector3.UP, seite * PI * 0.5)
		var quer := aussen.cross(Vector3.UP)
		var lauf := 0.0
		for i in ringe.size() - 1:
			var b0: float = ringe[i][0]
			var h0: float = ringe[i][1]
			var b1: float = ringe[i + 1][0]
			var h1: float = ringe[i + 1][1]
			var hang := Vector2(b1 - b0, h1 - h0).length()
			var n := (aussen * (h1 - h0) + Vector3.UP * (b0 - b1)).normalized()
			var uhr := 1.0 if seite % 2 == 0 else 0.0
			var ecken := [[b0, h0, -1.0, lauf], [b0, h0, 1.0, lauf], [b1, h1, 1.0, lauf + hang], [b1, h1, -1.0, lauf + hang]]
			for j: int in [0, 1, 2, 0, 2, 3]:
				var e: Array = ecken[j]
				_ecke(aussen * float(e[0]) + quer * float(e[0]) * float(e[2]) + Vector3.UP * float(e[1]),
						n, Vector2(float(e[0]) * float(e[2]), e[3]), teil, uhr)
			lauf += hang


func _deckel(b: float, h: float) -> void:
	for p: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_ecke(Vector3(p.x * b, h, p.y * b), Vector3.DOWN, p, 3)


func _netz(netz: Mesh, ort: Vector3, teil: int) -> void:
	var a := netz.surface_get_arrays(0)
	for i: int in a[Mesh.ARRAY_INDEX]:
		_ecke(a[Mesh.ARRAY_VERTEX][i] + ort, a[Mesh.ARRAY_NORMAL][i], Vector2.ZERO, teil)


func _quader(ort: Vector3, mass: Vector3, unten: float, teil := 3) -> void:
	var kasten := BoxMesh.new()
	kasten.size = mass
	_netz(kasten, ort + Vector3.UP * (unten + mass.y * 0.5), teil)


func _kugel(ort: Vector3, r: float, teil: int) -> void:
	var kugel := SphereMesh.new()
	kugel.radius = r
	kugel.height = r * 1.8
	kugel.radial_segments = 14
	kugel.rings = 7
	_netz(kugel, ort, teil)


func _glocke(unten: float) -> void:
	for ring: Array in [[0.46, 0.38, 0.18, 0.0], [0.38, 0.27, 0.42, 0.18], [0.27, 0.10, 0.16, 0.60]]:
		var teil := CylinderMesh.new()
		teil.bottom_radius = ring[0]
		teil.top_radius = ring[1]
		teil.height = ring[2]
		teil.radial_segments = 14
		teil.rings = 1
		_netz(teil, Vector3.UP * (unten + float(ring[3]) + float(ring[2]) * 0.5), 3)
