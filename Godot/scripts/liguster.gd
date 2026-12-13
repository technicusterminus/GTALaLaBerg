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
	var phase := zufall.randf()*TAU
	var schnitt := zufall.randf_range(0.035,0.091)
	for i in n + 1:
		var t := float(i) / n
		var fuss := a.lerp(b, t)
		var ende := smoothstep(0.0,2.8,mini(i,n-i))
		var wuchs := 0.63*sin(phase+i*0.73)+0.37*sin(2.6*phase+i*1.83)
		var h := hoehe*(0.78+0.22*ende+wuchs*schnitt)
		fuss += quer*(0.035*sin(phase+i*0.42))
		var weite := breite*(0.51+0.49*ende+wuchs*0.12)
		st.set_uv(Vector2(1,0))
		var ring := PackedVector3Array()
		for e: Vector2 in [Vector2(-0.41,-0.08), Vector2(-0.50,0.32), Vector2(-0.46,0.75),
				Vector2(-0.34,0.97), Vector2(0,1), Vector2(0.34,0.97),
				Vector2(0.46,0.75), Vector2(0.5,0.32), Vector2(0.41,-0.08)]:
			ring.append(fuss + quer * (e.x * weite + zufall.randf_range(-0.028,0.028))
					+ Vector3.UP * (e.y * h + zufall.randf_range(-0.034,0.034)))
		if i == 0 or i == n:
			var mitte := fuss+Vector3.UP*h*0.46
			var normal := rechts if i==n else -rechts
			mitte += normal*minf(0.105,weite*0.29)
			for k in range(ring.size()-1):
				st.set_uv(Vector2(1,0))
				st.set_color(farbe*0.88)
				_blatt(st,mitte,ring[k],ring[k+1],normal)
				for j in 10:
					_trieb(st,zufall,mitte.lerp(ring[k].lerp(ring[k+1],zufall.randf()),sqrt(zufall.randf())),normal,quer,farbe)
		if i > 0:
			for k in ring.size() - 1:
				var normal := (ring[k+1] - ring[k]).cross(rechts).normalized()
				st.set_uv(Vector2(1,0))
				st.set_color(farbe*(0.51 if k in [0,7] else 0.83+0.13*wuchs))
				_blatt(st, vorher[k], ring[k], ring[k+1], normal)
				_blatt(st, vorher[k], ring[k+1], vorher[k+1], normal)
				for j in (5 if k in [0,7] else 8):
					var entlang := zufall.randf()
					var p := vorher[k].lerp(ring[k],entlang).lerp(
							vorher[k+1].lerp(ring[k+1],entlang),zufall.randf())
					_trieb(st,zufall,p,normal,rechts,farbe)
		vorher = ring
	var laub := ShaderMaterial.new()
	laub.shader = preload("res://shader/schnitthecke.gdshader")
	laub.set_shader_parameter("liguster",true)
	laub.set_shader_parameter("kleinlaub", preload("res://texturen/laub.jpg"))
	laub.set_shader_parameter("breitlaub", preload("res://texturen/laub2.jpg"))
	var hecke := MeshInstance3D.new()
	hecke.name = "Liguster"
	hecke.mesh = st.commit()
	hecke.material_override = laub
	hecke.visibility_range_end = 145.0
	eltern.add_child(hecke)


static func _trieb(st: SurfaceTool, rng: RandomNumberGenerator, p: Vector3, normal: Vector3, rechts: Vector3, farbe: Color) -> void:
	var a := normal*rng.randf_range(0.022,0.086)+Vector3.UP*rng.randf_range(0.01,0.063)
	a += rechts*rng.randf_range(-0.065,0.065)
	var b := rechts*rng.randf_range(0.012,0.029)
	var mitte := p+a*0.55
	var n := (normal+Vector3.UP*rng.randf_range(0.24,0.91)+rechts*rng.randf_range(-0.37,0.37)).normalized()
	st.set_color(farbe.lerp(Color(0.28,0.39,0.044),rng.randf()*0.34)*rng.randf_range(0.75,1.22))
	st.set_uv(Vector2(1,1))
	_blatt(st,p,mitte+b,mitte-b,n)
	_blatt(st,mitte-b,mitte+b,p+a,n)


static func _blatt(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	st.set_normal(normal)
	st.add_vertex(a)
	var umdrehen := (b-a).cross(c-a).dot(normal) > 0.0
	st.add_vertex(c if umdrehen else b)
	st.add_vertex(b if umdrehen else c)
