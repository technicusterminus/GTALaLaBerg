extends Node3D

var farben := {}

func _mat(c: String) -> StandardMaterial3D:
	if not farben.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c)
		m.roughness = 0.74
		if c == "cc984e" or c == "d3ae6d":
			m.metallic = 0.43
			m.roughness = 0.33
		farben[c] = m
	return farben[c]

func _form(n: Node3D, g: PrimitiveMesh, p: Vector3, c: String) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = g
	i.material_override = _mat(c)
	n.add_child(i)
	i.position = p
	return i

func _box(n: Node3D,p: Vector3,s: Vector3,c: String) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	return _form(n,b,p,c)

func _rund(n: Node3D,p: Vector3,r: float,h: float,c: String) -> MeshInstance3D:
	var g := CylinderMesh.new()
	g.top_radius = r
	g.bottom_radius = r
	g.height = h
	g.radial_segments = 24
	return _form(n,g,p,c)

func _henkel(n: Node3D,p: Vector3,r: float,c: String) -> MeshInstance3D:
	var g := TorusMesh.new()
	g.inner_radius = r*0.68
	g.outer_radius = r
	g.rings = 24
	g.ring_segments = 8
	var ring := _form(n,g,p,c)
	ring.rotation.x = PI/2
	return ring

func _text(n: Node3D,p: Vector3,t: String,groesse: float,c: String) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = 56
	l.pixel_size = groesse/56.0
	l.modulate = Color(c)
	l.outline_size = 0
	l.double_sided = false
	n.add_child(l)
	l.position = p
	return l
