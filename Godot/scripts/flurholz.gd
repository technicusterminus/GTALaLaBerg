extends RefCounted
## Obstwiesen und Feldraine im Fuchstal. Kein Einfluss auf die Fahrbahnphysik.
const PFAD := "res://strecke/flurholz.bin"
const NAMEN := ["Obstwiesen","Feldhecken","Strohrollen"]
static var netze: Array[Mesh] = []


static func baue(gruppe: Node3D, e: Vector2i, bahn = null, dorf = null) -> int:
	var datei := FileAccess.open(PFAD,FileAccess.READ)
	if datei == null:
		push_error("Flurgehölze fehlen. Bitte Tools/erzeuge_flurholz.py ausführen.")
		return 0
	for k in datei.get_32():
		var koord := datei.get_buffer(8).to_int32_array()
		var ende := datei.get_32()
		if Vector2i(koord[0],koord[1]) != e:
			datei.seek(ende)
			continue
		if netze.is_empty():
			netze.append(_gehoelz(true))
			netze.append(_gehoelz(false))
			netze.append(_ballen())
		var anzahl := 0
		for art in 3:
			var n := datei.get_32()
			if n==0:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = netze[art]
			var daten := datei.get_buffer(n*64).to_float32_array()
			if bahn != null:
				daten = bahn.lichte_flur(e,daten)
			if dorf != null:
				daten = dorf.lichte_gehoelz(daten)
			const Ring := preload("res://scripts/kasernenring.gd")
			if Ring.RAND.intersects(Rect2(Vector2(e),Vector2(400,400))):
				var uebrig := PackedFloat32Array()
				for i in range(0,daten.size(),16):
					if not Ring.RAND.has_point(Vector2(daten[i+3],daten[i+11])):
						uebrig.append_array(daten.slice(i,i+16))
				daten = uebrig
			n = daten.size() >> 4
			if n == 0: continue
			mm.instance_count = n
			mm.buffer = daten
			var gruppe_art := MultiMeshInstance3D.new()
			gruppe_art.multimesh = mm
			gruppe_art.name = NAMEN[art]
			gruppe_art.visibility_range_end = 1070.0 if art==0 else 825.0
			gruppe_art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if art==0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gruppe.add_child(gruppe_art)
			anzahl += n
		return anzahl
	return 0


static func _abschliessen(st: SurfaceTool) -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.94
	st.set_material(mat)
	st.index()
	return st.commit()


static func _ast(st: SurfaceTool, fuss: Vector3, ende: Vector3, radius: float) -> void:
	st.set_color(Color(0.096,0.062,0.033))
	for k in 5:
		var a := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/5.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP,(k+1)*TAU/5.0)
		st.set_normal((a+b).normalized())
		for p: Vector3 in [fuss+a*radius,fuss+b*radius,ende+a*radius*0.52,
				ende+a*radius*0.52,fuss+b*radius,ende+b*radius*0.52]:
			st.add_vertex(p)


static func _laub(st: SurfaceTool, mitte: Vector3, masse: Vector3, r: RandomNumberGenerator) -> void:
	var gruen := Color(0.034,0.106,0.017).lerp(Color(0.157,0.222,0.032),r.randf())
	var v := PackedVector3Array()
	var farben := PackedColorArray()
	for i in 5:
		var w := i*TAU/5
		for h in 2:
			var p := Vector3(cos(w+h*0.47),h-0.5,sin(w+h*0.47))
			p *= r.randf_range(0.72,1.10)
			p.y += r.randf_range(-0.2,0.2)
			v.append(p)
			farben.append(gruen*(0.43+0.58*h+r.randf_range(-0.09,0.34)))
	v.append(Vector3(0,-1.03,0))
	v.append(Vector3(0.08,1.12,-0.09))
	farben.append(gruen*0.35)
	farben.append(gruen*1.52)
	for i in 5:
		var a := i*2
		var b := (a+2)%10
		for j: int in [a,10,b, a,b,b+1, a,b+1,a+1, a+1,b+1,11]:
			st.set_normal((v[j]+Vector3.UP*0.44).normalized())
			st.set_color(farben[j])
			st.add_vertex(mitte+v[j]*masse)


static func _gehoelz(baum: bool) -> Mesh:
	var r := RandomNumberGenerator.new()
	r.seed = 11023 if baum else 693
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if baum:
		_ast(st,Vector3.DOWN*0.32,Vector3(0.24,3.8,0.09),0.21)
		for j in 7:
			var d := Vector3.RIGHT.rotated(Vector3.UP,j*2.39996)
			var spitze := d*r.randf_range(1.0,1.42)+Vector3.UP*(3.52+0.29*j)
			_ast(st,Vector3(0.12,1.55+0.25*j,0),spitze,0.107)
			_laub(st,spitze,Vector3(1.47,1.45,1.38),r)
			_laub(st,spitze+d*0.89+Vector3.DOWN*0.43,Vector3(0.72,0.88,0.69),r)
		_laub(st,Vector3(0.15,5.75,-0.18),Vector3(1.57,1.36,1.59),r)
	else:
		for i in 4:
			var p := Vector3((i-1.5)*0.47,0.53,0.26*sin(i*2.4))
			_laub(st,p,Vector3(0.76,r.randf_range(0.75,1.37),0.82),r)
	return _abschliessen(st)


static func _ballen() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mitte := Vector3.UP*0.68
	for i in 16:
		var a := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/16)
		var b := Vector3.UP.rotated(Vector3.RIGHT,TAU*(i+1)/16)
		var x := Vector3.RIGHT*0.63
		var ton := Color(0.59,0.356,0.088)*(1.0+0.12*sin(2.4*i))
		st.set_color(ton)
		st.set_normal((a+b).normalized())
		for p: Vector3 in [a*0.71-x,a*0.71+x,b*0.71-x,b*0.71-x,a*0.71+x,b*0.71+x]:
			st.add_vertex(mitte+p)
		for s: float in [-1,1]:
			st.set_normal(Vector3.RIGHT*s)
			for j in 4:
				st.set_color(ton*(0.78 if j%2==0 else 1.15))
				var r0 := 0.1775*j
				var r1 := 0.1775*(j+1)
				for m: Vector3 in [a*r0,b*r0,a*r1,b*r0,b*r1,a*r1]:
					st.add_vertex(mitte+x*s+m)
	return _abschliessen(st)
