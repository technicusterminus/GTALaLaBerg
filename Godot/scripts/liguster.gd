extends RefCounted
## Geschnittene Ligusterhecke. Koordinaten relativ zum jeweiligen Vorgarten.
## Ein gemeinsames Netz für den dichten Kern und die einzelnen äußeren Triebe.

static func pflanze(eltern: Node3D, a: Vector3, b: Vector3, hoehe: float, breite: float, ton: Color) -> void:
	var zufall := RandomNumberGenerator.new()
	zufall.seed = hash(a)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rechts := (b - a).slide(Vector3.UP).normalized()
	var quer := rechts.cross(Vector3.UP)
	var n := maxi(5, ceili(a.distance_to(b) * 6.0))
	var vorher := PackedVector3Array()
	var farbe := ton.srgb_to_linear()
	st.set_uv(Vector2(1, 0))
	for i in n + 1:
		var t := float(i) / n
		var fuss := a.lerp(b, t)
		var ende := minf(1.0, mini(i, n - i) * 0.48)
		var h := hoehe * (0.86 + 0.14 * ende) + 0.024 * sin(i * 0.82)
		var ring := PackedVector3Array()
		for e: Vector2 in [Vector2(-0.41,-0.08), Vector2(-0.50,0.32), Vector2(-0.48,0.82),
				Vector2(-0.34,0.97), Vector2(0,1), Vector2(0.34,0.97),
				Vector2(0.48,0.82), Vector2(0.5,0.32), Vector2(0.41,-0.08)]:
			ring.append(fuss + quer * (e.x * breite * (0.74 + 0.26 * ende) + zufall.randf_range(-0.028,0.028))
					+ Vector3.UP * (e.y * h + zufall.randf_range(-0.034,0.034)))
		if i == 0 or i == n:
			st.set_color(farbe)
			for k in range(1, ring.size() - 1):
				_blatt(st, ring[0], ring[k], ring[k+1], rechts if i == n else -rechts)
		if i > 0:
			for k in ring.size() - 1:
				var normal := (ring[k+1] - ring[k]).cross(rechts).normalized()
				st.set_color(farbe * (0.69 if k in [0,7] else 1.0))
				_blatt(st, vorher[k], ring[k], ring[k+1], normal)
				_blatt(st, vorher[k], ring[k+1], vorher[k+1], normal)
				for j in 9:
					var p := vorher[k].lerp(ring[k], zufall.randf()).lerp(
							vorher[k+1].lerp(ring[k+1], zufall.randf()), zufall.randf())
					var trieb := normal * zufall.randf_range(0.014, 0.048) + Vector3.UP * 0.01 + rechts * zufall.randf_range(-0.04, 0.04)
					var seite := rechts * zufall.randf_range(0.009, 0.022)
					st.set_color(farbe * zufall.randf_range(0.74, 1.23))
					_blatt(st, p - seite, p + seite, p + trieb, (normal + Vector3.UP * 0.5).normalized())
		vorher = ring
	var laub := ShaderMaterial.new()
	laub.shader = preload("res://shader/schnitthecke.gdshader")
	laub.set_shader_parameter("kleinlaub", preload("res://texturen/laub.jpg"))
	laub.set_shader_parameter("breitlaub", preload("res://texturen/laub2.jpg"))
	var hecke := MeshInstance3D.new()
	hecke.name = "Liguster"
	hecke.mesh = st.commit()
	hecke.material_override = laub
	hecke.visibility_range_end = 145.0
	eltern.add_child(hecke)


static func _blatt(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	st.set_normal(normal)
	st.add_vertex(a)
	var umdrehen := (b-a).cross(c-a).dot(normal) > 0.0
	st.add_vertex(c if umdrehen else b)
	st.add_vertex(b if umdrehen else c)
