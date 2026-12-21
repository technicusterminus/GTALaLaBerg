extends RefCounted
## Eigene Instanz für Susn. Die Stadtbewohnerinnen behalten ihre Vorlagen.
static func gestalten(figur: Figur) -> void:
	if not figur.echt or figur.mensch_name != "Frau_jung":
		return
	figur.statur = Vector3(0.94,1.055,0.96)
	figur.passe_an()
	figur.setze_gefuehl("Laecheln",0.36)
	for teil: MeshInstance3D in figur._innen.find_children("*","MeshInstance3D",true,false):
		if teil.mesh == null:
			continue
		for i in teil.mesh.get_surface_count():
			var alt := teil.get_active_material(i) as BaseMaterial3D
			if alt == null:
				continue
			var mat := alt.duplicate() as BaseMaterial3D
			var name := teil.mesh.surface_get_material(i).resource_name
			if "body" in name:
				mat.albedo_color = Color(1.0,0.966,0.961)
				mat.roughness = 0.73
				if teil.mesh.get_surface_count() == 1 and teil.mesh is ArrayMesh:
					_gesicht(teil)
					mat.vertex_color_use_as_albedo = true
			elif "ponytail" in name:
				mat.albedo_color = Color(1.12,0.88,0.73)
				mat.roughness = 0.53
			elif "casualsuit" in name:
				mat.albedo_color = Color(0.92,1.07,1.23)
				mat.roughness = 0.85
			else:
				continue
			teil.set_surface_override_material(i,mat)
		for j in teil.get_blend_shape_count():
			if "Laecheln" in String(teil.mesh.get_blend_shape_name(j)):
				teil.set_blend_shape_value(j,0.36)

static func _gesicht(teil: MeshInstance3D) -> void:
	var basis := teil.mesh as ArrayMesh
	var daten := basis.surface_get_arrays(0)
	var punkte: PackedVector3Array = daten[Mesh.ARRAY_VERTEX]
	var farben := PackedColorArray()
	farben.resize(punkte.size())
	farben.fill(Color.WHITE)
	for i in punkte.size():
		var p := punkte[i]
		if p.y < 1.28 or p.z < 0.035:
			continue
		# Sanftes Kinn und leicht gerötete Wangen, in lokalen Modellmetern.
		var kinn := smoothstep(1.285,1.323,p.y)*(1.0-smoothstep(1.325,1.394,p.y))
		var wange := Vector2((absf(p.x)-0.043)/0.029,(p.y-1.383)/0.022)
		var rot := exp(-wange.length_squared())*smoothstep(0.055,0.10,p.z)
		var lippe := Vector2(p.x/0.024,(p.y-1.35)/0.008)
		var mund := exp(-lippe.length_squared())*smoothstep(0.10,0.122,p.z)
		farben[i] = Color.WHITE.lerp(Color(1.0,0.74,0.75),rot).lerp(Color(1.0,0.56,0.61),mund)
		p.x *= 1.0-0.058*kinn
		punkte[i] = p
	daten[Mesh.ARRAY_VERTEX] = punkte
	daten[Mesh.ARRAY_COLOR] = farben
	var neu := ArrayMesh.new()
	neu.blend_shape_mode = basis.blend_shape_mode
	for i in basis.get_blend_shape_count():
		neu.add_blend_shape(basis.get_blend_shape_name(i))
	neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten,basis.surface_get_blend_shape_arrays(0),{},basis.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	neu.surface_set_material(0,basis.surface_get_material(0))
	teil.mesh = neu
