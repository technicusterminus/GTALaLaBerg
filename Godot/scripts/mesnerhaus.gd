extends HauptplatzFronten
## Katharinenstraße 13. Frontachse und Tiefe aus LoD2, Aufriss nach Ortsfoto.
const NORDOST := Vector2(-372.54, 359.46)
const NORDWEST := Vector2(-381.70, 364.36)
const TIEFE := 8.83
const TRAUFE := 2.72
const FIRST := 6.91
const TUER := 1.00

func stelle(sektor: Node3D) -> void:
	var haus := Node3D.new()
	haus.name = "Altes Mesnerhaus"
	var ort := (NORDOST + NORDWEST) * 0.5
	haus.position = Vector3(ort.x, 8.77, ort.y)
	haus.rotation.y = -NORDOST.direction_to(NORDWEST).angle()
	sektor.add_child(haus)
	_haus = haus
	var breite := NORDOST.distance_to(NORDWEST)
	var halb := breite * 0.5
	var putz := _putz("#d9c9af")
	_modell._quader(haus, Vector3(0, TRAUFE * 0.5 - 0.18, -TIEFE * 0.5),
			Vector3(breite + 0.10, TRAUFE + 0.36, TIEFE + 0.12), putz)
	var koerper := StaticBody3D.new()
	haus.add_child(koerper)
	var form := BoxShape3D.new()
	form.size = Vector3(breite, TRAUFE, TIEFE)
	var kollision := CollisionShape3D.new()
	kollision.shape = form
	kollision.position = Vector3(0, TRAUFE * 0.5, -TIEFE * 0.5)
	koerper.add_child(kollision)
	_modell._quader(haus, Vector3(0, TRAUFE * 0.5 - 0.16, 0.185),
			Vector3(breite + 0.10, TRAUFE + 0.32, 0.31), putz)
	_polygon(PackedVector2Array([Vector2(-halb - 0.045, TRAUFE - 0.025),
			Vector2(halb + 0.045, TRAUFE - 0.025), Vector2(0, FIRST)]), 0.34, putz)
	var rueck := SurfaceTool.new()
	rueck.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [Vector3(halb,TRAUFE,-TIEFE), Vector3(-halb,TRAUFE,-TIEFE), Vector3(0,FIRST,-TIEFE)]:
		rueck.add_vertex(p)
	rueck.generate_normals()
	_modell._modell(haus, rueck.commit(), putz)
	_dach(halb)
	_leiste(0.0, 0.09, breite, 0.30, 0.40, "#a08b76")
	for x: float in [-3.62, -1.59, 3.26]:
		_ladenfenster(x, 1.29, 0.90, 1.12)
	_ladenfenster(-1.48, 3.83, 0.87, 0.98)
	_ladenfenster(1.48, 3.83, 0.87, 0.98)
	_ladenfenster(0.0, 5.53, 0.84, 0.87)
	_haustuer()
	for farbe: String in _teile:
		_modell._sammelnetz(haus, _teile[farbe],
				_fenstermaterial() if farbe == "Wohnfenster" else _ton(farbe))
	_hof(sektor, haus, halb)

func _ladenfenster(x: float, y: float, breite: float, hoehe: float) -> void:
	# Die Fenstermechanik des Hauptplatzes sitzt auf einer tieferen Fassadenebene.
	_fenster(x, y, breite, hoehe, "#c1b19c", 3, "#e3dbcc")
	for s: float in [-1.0, 1.0]:
		var mitte := x + s * (breite * 0.5 + 0.27)
		_kasten(Vector3(mitte, y, 0.52), Vector3(0.43, hoehe + 0.06, 0.042), "#294439")
		for v: float in [-0.12, 0.0, 0.12]:
			_kasten(Vector3(mitte + v, y, 0.545), Vector3(0.012, hoehe + 0.05, 0.008), "#21392f")
		for v: float in [-0.36, 0.36]:
			_kasten(Vector3(mitte, y + hoehe * v, 0.555), Vector3(0.42, 0.073, 0.023), "#354b3f")

func _haustuer() -> void:
	_kasten(Vector3(TUER, 1.05, 0.36), Vector3(1.14, 2.14, 0.20), "#bba995")
	_kasten(Vector3(TUER, 1.04, 0.482), Vector3(0.98, 2.06, 0.055), "#283b32")
	var raute := _modell._quader(_haus, Vector3(TUER, 1.49, 0.526), Vector3(0.31, 0.31, 0.025), _ton("#5c6659"))
	raute.rotation.z = PI * 0.25
	_kasten(Vector3(TUER - 0.39, 1.02, 0.527), Vector3(0.045, 0.17, 0.043), "#96784e")
	_modell._quader(_haus, Vector3(TUER, 0.057, 0.31), Vector3(1.19, 0.11, 0.47), _ton("#a69a86"))

func _dach(halb: float) -> void:
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kanten: Array[Transform3D] = []
	for s: float in [-1.0, 1.0]:
		var traufe := Vector3(s * (halb + 0.22), TRAUFE - 0.10, 0.36)
		var first := Vector3(0, FIRST + 0.064, 0.36)
		var tiefe := Vector3(0, 0, -TIEFE - 0.58)
		if s < 0:
			_modell._viereck(netz, traufe, first, first + tiefe, traufe + tiefe)
		else:
			_modell._viereck(netz, first, traufe, traufe + tiefe, first + tiefe)
		kanten.append(_modell._stab(traufe, first, 0.12, 0.09))
	netz.generate_normals()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shader/stadt.gdshader")
	material.set_shader_parameter("stil", 4)
	material.set_shader_parameter("farbe", Vector3(0.54, 0.27, 0.18))
	_modell._modell(_haus, netz.commit(), material)
	_modell._sammelnetz(_haus, kanten, _ton("#7f6757"))

static func _hof(sektor: Node3D, haus: Node3D, halb: float) -> void:
	# Den leicht schrägen Vorhof aus den tatsächlichen Bodenhöhen abnehmen.
	# Das Haus wurde im selben Sektor registriert; seine Kollision braucht zwei Takte.
	var baum := haus.get_tree()
	await baum.physics_frame
	await baum.physics_frame
	if not is_instance_valid(haus) or not haus.is_inside_tree() or sektor.is_queued_for_deletion():
		return
	_belag(sektor, haus, Rect2(-halb, 0.38, halb * 2.0, 3.75), "Kieshof", false)
	_belag(sektor, haus, Rect2(TUER - 0.53, 0.38, 1.06, 3.75), "Roter Ziegelweg", true)


static func _belag(sektor: Node3D, haus: Node3D, flaeche: Rect2, titel: String, ziegel: bool) -> void:
	var raum := haus.get_world_3d().direct_space_state
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var modell := Brueckenmodell.new()
	var zellen := Vector2i(ceili(flaeche.size.x / 0.65), ceili(flaeche.size.y / 0.55))
	var schritt := flaeche.size / Vector2(zellen)
	var anzahl := 0
	for z in zellen.y:
		for x in zellen.x:
			var ecken := PackedVector3Array()
			for v: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var p := flaeche.position + (Vector2(x, z) + v) * schritt
				var ort := haus.to_global(Vector3(p.x, 0.0, p.y))
				var strahl := PhysicsRayQueryParameters3D.create(ort + Vector3.UP * 1.2, ort - Vector3.UP * 1.2, 1)
				var hit := raum.intersect_ray(strahl)
				if hit.is_empty() or Gras.auf_fahrbahn(sektor, hit.position):
					break
				ecken.append(haus.to_local(hit.position + Vector3.UP * (0.076 if ziegel else 0.049)))
			if ecken.size() == 4:
				modell._viereck(netz, ecken[0], ecken[1], ecken[2], ecken[3])
				anzahl += 1
	if anzahl == 0:
		return
	netz.generate_normals()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shader/mesnerhof.gdshader")
	material.set_shader_parameter("ziegel", ziegel)
	var belag := modell._modell(haus, netz.commit(), material)
	belag.name = titel
	belag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
