extends RefCounted
## Fassungen in Metern relativ zur Mitte des Augenpaares.
static var _rahmen := {}

static func aufsetzen(sk: Skeleton3D, kopf: int, mitte: Vector3, stil: int) -> void:
	if not _rahmen.has(stil):
		_rahmen[stil] = _bauen(stil)
	var halter := BoneAttachment3D.new()
	sk.add_child(halter)
	halter.bone_idx = kopf
	var rahmen := MeshInstance3D.new()
	rahmen.mesh = _rahmen[stil]
	rahmen.transform = sk.get_bone_global_rest(kopf).affine_inverse()*Transform3D(Basis.IDENTITY,mitte)
	rahmen.visibility_range_end = 18.0
	rahmen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halter.add_child(rahmen)

static func _steg(st: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
	var achse := a.direction_to(b)
	var u := achse.cross(Vector3.BACK if absf(achse.z)<0.95 else Vector3.UP).normalized()
	var v := achse.cross(u)
	for i in 6:
		var winkel := i*TAU/6.0
		var e := winkel+TAU/6.0
		var p := (u*cos(winkel)+v*sin(winkel))*r
		var q := (u*cos(e)+v*sin(e))*r
		for punkt in [a+p,b+p,b+q,a+p,b+q,a+q]: st.add_vertex(punkt)

static func _bauen(stil: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius := 0.00122 if stil==0 else 0.00175
	var form := 1.0 if stil==0 else 0.68
	for s: int in [-1,1]:
		var alt := Vector3.ZERO
		for i in 29:
			var w := i*TAU/28.0
			var x := signf(cos(w))*pow(absf(cos(w)),form)
			var y := signf(sin(w))*pow(absf(sin(w)),form)
			var p := Vector3(s*(0.033+0.025*x),0.002+y*(0.022 if stil==0 else 0.018),0.027-x*0.004)
			if i>0: _steg(st,alt,p,radius)
			alt=p
		var b := Vector3(0.066*s,0.005,0.02)
		_steg(st,Vector3(0.058*s,0.005,0.023),b,radius)
		_steg(st,b,Vector3(0.078*s,-0.003,-0.092),radius)
		_steg(st,Vector3(0.008*s,0.006,0.031),Vector3(0,0.01,0.036),radius)
	st.generate_normals()
	st.index()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("806345") if stil==0 else Color("302731")
	mat.metallic=0.5
	mat.roughness=0.38
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()
