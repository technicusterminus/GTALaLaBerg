extends RefCounted
## Die Uferdaten enthalten pro 100-m-Zelle vier fertige MultiMesh-Puffer.
## Fugen, Mauern und Wege bleiben frei. Alle Pflanzen sind rein optisch.

const PFAD := "res://strecke/lechrand.bin"
const SICHT := [190.0, 105.0, 175.0, 230.0]
const NAMEN := ["Lechkiesel", "Seggen", "Röhricht", "Uferweiden"]
static var _netze: Array[Mesh] = []


static func baue(sektor: Node3D, k: Vector2i) -> int:
	if k.x < -1 or k.x > 0 or k.y < -3 or k.y > 4:
		return 0
	var datei := FileAccess.open(PFAD, FileAccess.READ)
	if datei == null:
		push_error("Lechufer fehlen, bitte Tools/erzeuge_lechrand.py ausführen")
		return 0
	for i in datei.get_32():
		var koord := datei.get_buffer(8).to_int32_array()
		var ende := datei.get_32()
		if Vector2i(koord[0], koord[1]) != k:
			datei.seek(ende)
			continue
		if _netze.is_empty():
			var zufall := RandomNumberGenerator.new()
			zufall.seed = 190303
			_netze.append(_stein(zufall))
			_netze.append(_halme(zufall, false))
			_netze.append(_halme(zufall, true))
			_netze.append(_weide(zufall))
		if k == Vector2i(-1, 0):
			preload("res://scripts/lechkante.gd").baue(sektor, _netze[0])
		var anzahl := 0
		for zelle in datei.get_32():
			for art in 4:
				var n := datei.get_32()
				if n == 0:
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.mesh = _netze[art]
				mm.instance_count = n
				mm.buffer = datei.get_buffer(n * 64).to_float32_array()
				var gruppe := MultiMeshInstance3D.new()
				gruppe.name = NAMEN[art] + str(zelle)
				gruppe.multimesh = mm
				gruppe.visibility_range_end = SICHT[art]
				gruppe.visibility_range_end_margin = 12.0
				gruppe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				sektor.add_child(gruppe)
				anzahl += n
		return anzahl
	return 0


static func _abschliessen(st: SurfaceTool) -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.87
	st.set_material(mat)
	st.index()
	return st.commit()


static func _stein(r: RandomNumberGenerator) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Flach gespülte, unregelmäßige Kiesel mit einem dunkleren Feuchtigkeitssaum.
	var ecken := PackedVector3Array()
	for i in 8:
		var winkel := TAU*i/8.0
		var d := Vector3(cos(winkel), 0, sin(winkel))
		ecken.append(d*r.randf_range(0.75,1.08)+Vector3.UP*r.randf_range(-0.2,0.17))
		ecken.append(d*r.randf_range(0.41,0.75)+Vector3.UP*r.randf_range(0.5,0.85))
	ecken.append(Vector3(0.06,0.94,-0.1))
	ecken.append(Vector3(-0.1,-0.77,0.15))
	for i in 8:
		var a := i*2
		var b := (a+2)%16
		for j: int in [a,17,b, a,b,b+1, a,b+1,a+1, a+1,b+1,16]:
			var p := ecken[j]
			var ton := clampf(0.68+p.y*0.55,0.32,1.15)
			st.set_color(Color(ton,ton,ton))
			st.set_normal(p.normalized())
			st.add_vertex(p)
	return _abschliessen(st)


static func _blatt(st: SurfaceTool, wurzel: Vector3, spitze: Vector3, bogen: Vector3,
		breite: Vector3, norm: Vector3, gruen: Color) -> void:
	var mitte := wurzel.lerp(spitze, 0.52) + bogen
	var links := mitte - breite
	var rechts := mitte + breite
	st.set_normal(norm)
	for p: Vector3 in [wurzel,links,rechts, links,spitze,rechts]:
		var licht := 0.4 if p == wurzel else (1.35 if p == spitze else 0.92)
		st.set_color(Color(gruen.r*licht,gruen.g*licht,gruen.b*licht))
		st.add_vertex(p)


static func _halme(r: RandomNumberGenerator, hoch: bool) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (38 if hoch else 28):
		var seite := Vector3.RIGHT.rotated(Vector3.UP, r.randf_range(0.0, TAU))
		var fuss := seite*r.randf_range(0.0,0.35)
		var kopf := fuss+Vector3.UP*r.randf_range(0.55,1.03)+seite*r.randf_range(0.1,0.52)
		var breite := seite.cross(Vector3.UP)*r.randf_range(0.009,0.028)
		var gruen := Color(0.038,0.076,0.012).lerp(Color(0.29,0.34,0.069),r.randf())
		if i%6 == 0:
			gruen = Color(0.35,0.25,0.084)
		_blatt(st, fuss, kopf, Vector3.UP*0.12-seite*0.08, breite, (Vector3.UP+seite).normalized(), gruen)
		if hoch and i%4 == 0:
			_blatt(st,kopf-Vector3.UP*0.05,kopf+Vector3.UP*0.14,Vector3.ZERO,breite,
					(Vector3.UP+seite).normalized(),Color(0.24,0.125,0.048))
	return _abschliessen(st)


static func _weide(r: RandomNumberGenerator) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var seite := Vector3.RIGHT.rotated(Vector3.UP, i*2.39996)
		var quer := seite.cross(Vector3.UP)
		var ast := seite*r.randf_range(0.15,0.73)+Vector3.UP*r.randf_range(0.58,1.09)
		var gruen := Color(0.027,0.069,0.019).lerp(Color(0.129,0.222,0.052),r.randf())
		_blatt(st,Vector3.ZERO,ast,Vector3.ZERO,quer*0.019,seite,Color(0.12,0.079,0.031))
		for j in 10:
			var start := ast*(0.15+0.094*j)
			var seitlich := quer*(0.25 if j%2 == 0 else -0.25)
			var ende := start+seitlich+seite*0.13+Vector3.UP*r.randf_range(-0.14,0.19)
			_blatt(st,start,ende,Vector3.UP*0.085,seite*0.09,(Vector3.UP+seite*0.68).normalized(),gruen)
	return _abschliessen(st)
