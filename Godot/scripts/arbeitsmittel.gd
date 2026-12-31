extends Node3D
## Das Werkzeug folgt in Weltmetern der tatsächlichen Hand, unabhängig von
## der Skalierung des importierten Skeletts. Ein Netz pro Gegenstand.
var _bau := SurfaceTool.new()
var _brett: MeshInstance3D
var _stift: MeshInstance3D

func _teil(p: Vector3, mass: Vector3, ton: Color) -> void:
	var box := BoxMesh.new()
	box.size = mass
	var f := box.get_mesh_arrays()
	for i in f[Mesh.ARRAY_INDEX]:
		_bau.set_color(ton)
		_bau.set_normal(f[Mesh.ARRAY_NORMAL][i])
		_bau.add_vertex(f[Mesh.ARRAY_VERTEX][i]+p)

func _fertig() -> MeshInstance3D:
	var teil := MeshInstance3D.new()
	var lack := StandardMaterial3D.new()
	lack.vertex_color_use_as_albedo = true
	lack.vertex_color_is_srgb = true
	lack.roughness = 0.64
	_bau.set_material(lack)
	teil.mesh = _bau.commit()
	teil.visibility_range_end = 24
	teil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(teil)
	return teil

func einrichten(profil: int) -> void:
	top_level = true
	_bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	if profil == 0:
		_teil(Vector3(0,-0.04,0),Vector3(0.295,0.135,0.211),Color("b17a47"))
		_teil(Vector3(0,0.029,0),Vector3(0.042,0.005,0.212),Color("dfbd82"))
		_teil(Vector3(-0.066,0.031,0.022),Vector3(0.087,0.005,0.10),Color("fdecc9"))
	else:
		var tablet := profil == 2
		_teil(Vector3.ZERO,Vector3(0.217,0.017,0.295),Color("274450") if tablet else Color("764628"))
		_teil(Vector3(0,0.01,0),Vector3(0.198,0.005,0.269),Color("98c2bf") if tablet else Color("eee3cf"))
		_teil(Vector3(0,0.015,-0.115),Vector3(0.104,0.009,0.032),Color("477062"))
		for i in 6:
			_teil(Vector3(-0.01,0.014,-0.068+i*0.03),Vector3(0.137-0.017*(i%3),0.002,0.005),Color("5f7477"))
	_brett = _fertig()
	_bau = SurfaceTool.new()
	_bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	if profil == 0:
		_teil(Vector3.ZERO,Vector3(0.042,0.122,0.038),Color("29414a"))
		_teil(Vector3(0,0.055,0),Vector3(0.066,0.045,0.084),Color("ce5328"))
	else:
		_teil(Vector3.ZERO,Vector3(0.012,0.157,0.012),Color("175574") if profil == 3 else Color("e89223"))
		_teil(Vector3(0,-0.081,0),Vector3(0.008,0.009,0.008),Color("353338"))
	_stift = _fertig()
	_bau = null

func halte(links: Vector3, rechts: Vector3, vor: Vector3, profil: int) -> void:
	var basis := Basis.looking_at(vor)
	var mitte := links + basis.x*0.074 + Vector3.UP*(0.076 if profil==0 else 0.026)
	_brett.global_transform = Transform3D(basis.rotated(basis.x,0.04 if profil==0 else -0.26),mitte)
	_stift.global_transform = Transform3D(basis.rotated(vor,0.52),rechts)
