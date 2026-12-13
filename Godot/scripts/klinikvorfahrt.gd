extends RefCounted
## Ein Querschnitt für Fahrbahn, Rinnen, Rundbord und Gehweg der Klinikschleife.
## Die Fahrbahnkanten folgen den Geraden tangential um die Bauminsel.

const RADIUS := 6.95
const GERADE := 12.85
const BOGEN := PI * RADIUS
const STRASSE := 0.145
const BORD := 0.105
const PROFIL := [2.86, 3.32, 4.39, 4.56, 4.62, 4.67, 4.86, 6.95,
	9.04, 9.23, 9.28, 9.34, 9.51, 10.8, 11.85]


static func _querschnitt(mitte: Vector3, s: float) -> PackedVector3Array:
	var winkel := clampf(s / RADIUS, 0.0, PI)
	var normal := Vector3(cos(winkel), 0, sin(winkel))
	var gerade := maxf(maxf(-s, s - BOGEN), 0.0)
	var fuss := Vector3(mitte.x, 0, mitte.z - gerade)
	var anschluss := smoothstep(11.20, GERADE, gerade)
	# Abgesenkte Querung vor der Rampe, zweiter Übergang am Ausstieg.
	var abstand := minf(absf(s + 0.9), absf(s - 5.57))
	var hoehe := BORD * smoothstep(0.98, 2.15, abstand) * (1.0 - smoothstep(6.0, 8.6, gerade))
	var punkte := PackedVector3Array()
	for j in PROFIL.size():
		var r: float = PROFIL[j]
		var p := fuss + normal * r
		var y := STRASSE
		if j == 7:
			y += 0.015
		elif j in [4, 10]:
			y += hoehe * 0.72
		elif j <= 3 or j >= 11:
			y += hoehe
		# Sanfter Auslauf zur Baumscheibe und ebener Türvorplatz.
		if j < 2:
			y = lerpf(0.056, y, smoothstep(2.87, 4.39, r))
		if j >= 13:
			# Straßenseitig an die Hecken, im Bogen bis unter die Türschwelle.
			var aussen := minf(11.58 / maxf(absf(normal.x), 0.001),
					10.91 / maxf(normal.z, 0.001))
			p = fuss + normal * (aussen + (j-13)*0.40)
			y = 0.157 if j == 13 else -0.28
		if j == 0 and gerade > 0.0:
			y -= smoothstep(0.0, 1.5, gerade) * 0.24
		p.y = lerpf(y, -0.135, anschluss)
		punkte.append(p)
	return punkte


static func baue(eltern: Node3D, mitte: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strecke := PackedFloat32Array()
	for i in 32:
		strecke.append(-GERADE * (1.0 - i / 32.0))
	for i in 81:
		strecke.append(BOGEN * i / 80.0)
	for i in range(1, 33):
		strecke.append(BOGEN + GERADE * i / 32.0)
	var alt := _querschnitt(mitte, strecke[0])
	for i in range(1, strecke.size()):
		var neu := _querschnitt(mitte, strecke[i])
		for j in PROFIL.size() - 1:
			# UV entlang der Kurve in Metern, UV2 trennt Stein, Granit und Entwässerung.
			var art := 0
			if j in [6, 7]:
				art = 1
			elif j in [5, 9]:
				art = 2
			elif j in [2, 3, 4, 10, 11]:
				art = 3
			var normal := (neu[j]-alt[j]).cross(alt[j+1]-alt[j]).normalized()
			for e in [0, 1, 3, 0, 3, 2]:
				var k: int = j + (e & 1)
				var s := strecke[i-1 + (e >> 1)]
				st.set_normal(normal)
				st.set_uv(Vector2(s, PROFIL[k]))
				st.set_uv2(Vector2(art, 0))
				st.add_vertex(alt[k] if e < 2 else neu[k])
		alt = neu
	var netz := st.commit()
	var pflaster := MeshInstance3D.new()
	pflaster.name = "Klinikvorfahrt"
	pflaster.mesh = netz
	var stein := ShaderMaterial.new()
	stein.shader = preload("res://shader/klinikpflaster.gdshader")
	pflaster.material_override = stein
	pflaster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eltern.add_child(pflaster)
	pflaster.create_trimesh_collision()
