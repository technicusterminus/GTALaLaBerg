extends RefCounted
## Kurzer gefärbter Kamm. Die Wurzeln folgen der Kopfkontur des jeweiligen
## Modells. Nur die wenigen Grundformen werden als gemeinsame Netze gehalten.
static var _netze := {}
static var _radien := {}


## Zwei Modelle tragen den Kamm. Die Kontur der Haut nur einmal auslesen,
## möglichst schon während des Startbilds. Der normale Aufbau bleibt für
## einen übersprungenen Vorlauf und andere Modelle erhalten.
static func vorbereiten(szene: PackedScene, typ: String) -> void:
	var modell := szene.instantiate()
	var haut: Mesh
	var augen: Mesh
	for teil: MeshInstance3D in modell.find_children("*","MeshInstance3D",true,false):
		if teil.mesh == null:
			continue
		for i in teil.mesh.get_surface_count():
			var stoff := teil.mesh.surface_get_material(i)
			if stoff == null:
				continue
			if stoff.resource_name == "Human.body":
				haut = teil.mesh
			elif stoff.resource_name == "Human.low-poly":
				augen = teil.mesh
	if haut != null and augen != null:
		var farbe := Color("aa386e") if typ == "Punkerin" else Color("338565")
		for variante in 3:
			_netz(haut,augen.get_aabb().get_center(),farbe,variante)
	modell.free()


static func _netz(haut: Mesh, augen: Vector3, farbe: Color, variante: int) -> ArrayMesh:
	var key := [haut,augen,farbe,variante]
	if not _netze.has(key):
		_netze[key] = _formen(haut,augen,farbe,variante)
	return _netze[key]

static func aufsetzen(sk: Skeleton3D, kopf: int, haut: Mesh, augen: Vector3, farbe: Color, variante: int) -> void:
	var halter := BoneAttachment3D.new()
	sk.add_child(halter)
	halter.bone_idx = kopf
	var kamm := MeshInstance3D.new()
	kamm.mesh = _netz(haut,augen,farbe,variante)
	kamm.transform = sk.get_bone_global_rest(kopf).affine_inverse()
	halter.add_child(kamm)

static func _kontur(haut: Mesh, mitte: Vector3) -> PackedFloat32Array:
	var key := [haut,mitte]
	if _radien.has(key):
		return _radien[key]
	var radien := PackedFloat32Array()
	radien.resize(24)
	for v: Vector3 in haut.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var p := v-mitte
		if absf(p.x)>0.024 or p.y < -0.071: continue
		var winkel := atan2(p.y,p.z)
		if winkel<0.36: winkel+=TAU
		var idx := roundi((winkel-0.36)/0.15)
		if idx>=0 and idx<24:
			radien[idx]=maxf(radien[idx],Vector2(p.y,p.z).length())
	_radien[key] = radien
	return radien


static func _formen(haut: Mesh, augen: Vector3, farbe: Color, variante: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1183+variante
	var mitte := augen+Vector3(0,0.008,-0.082)
	var radien := _kontur(haut,mitte)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 45:
		var a := 0.49+i*0.071
		var index := clampi(roundi((a-0.36)/0.15),0,23)
		var r := radien[index] if radien[index]>0.06 else 0.093
		var hoch := Vector3(0,sin(a),cos(a))
		var quer := Vector3(0,cos(a),-sin(a))
		for j: int in [-1,0,1]:
			var wurzel := mitte+hoch*(r-0.016)+Vector3.RIGHT*(0.011*j)
			var h := 0.03+(0.052+0.008*variante)*sin(PI*i/45.0)
			var spitze := wurzel+hoch*(h*rng.randf_range(0.75,1.2)-absf(j)*0.014)
			spitze += quer*(0.014+rng.randf_range(-0.007,0.007))+Vector3.RIGHT*rng.randf_range(-0.007,0.007)
			var ton := farbe.srgb_to_linear()*rng.randf_range(0.38,0.87)
			for k in 4:
				var w := k*PI/2
				var u := wurzel+Vector3.RIGHT*0.009*sin(w)+quer*0.014*cos(w)
				var v := wurzel+Vector3.RIGHT*0.009*cos(w)-quer*0.014*sin(w)
				st.set_color(Color("251e28").srgb_to_linear())
				st.add_vertex(u)
				st.add_vertex(v)
				st.set_color(ton)
				st.add_vertex(spitze)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=0.79
	mat.metallic_specular=0.16
	st.set_material(mat)
	return st.commit()
