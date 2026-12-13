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
	var putz := preload("res://scripts/katharinengarten.gd").kalk(haus,"#e8d7bd",FIRST)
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
	# Ortsaufnahme Nr. 13–15: große Birke hinter der Mauer und Hofbaum links.
	var garten := preload("res://scripts/katharinengarten.gd").new()
	garten.baum(haus,6.72,-3.7,13.4,"Baum_Birke")
	garten.baum(haus,-6.68,1.7,9.25,"Baum_Ahorn")
	garten.beet(haus,-5.53,-4.79,0.97,1.23,"")
	garten.beet(haus,-4.12,-1.48,0.72,0.24,"#ecd6b4")
	garten.stelle(sektor)

func _ladenfenster(x: float, y: float, breite: float, hoehe: float) -> void:
	# Die Fenstermechanik des Hauptplatzes sitzt auf einer tieferen Fassadenebene.
	_fenster(x, y, breite, hoehe, "#c1b19c", 3, "#e3dbcc")
	for s: float in [-1.0, 1.0]:
		var mitte := x + s * (breite * 0.5 + 0.27)
		_kasten(Vector3(mitte, y, 0.52), Vector3(0.43, hoehe + 0.06, 0.042), "#345744")
		for v: float in [-0.12, 0.0, 0.12]:
			_kasten(Vector3(mitte + v, y, 0.545), Vector3(0.012, hoehe + 0.05, 0.008), "#21392f")
		for v: float in [-0.36, 0.36]:
			_kasten(Vector3(mitte, y + hoehe * v, 0.555), Vector3(0.42, 0.073, 0.023), "#354b3f")

func _haustuer() -> void:
	_kasten(Vector3(TUER, 1.05, 0.36), Vector3(1.14, 2.14, 0.20), "#bba995")
	_kasten(Vector3(TUER, 1.04, 0.482), Vector3(0.98, 2.06, 0.055), "#395344")
	_kasten(Vector3(TUER-1.01,1.31,0.42),Vector3(0.41,0.31,0.125),"#c0af8c")
	_kasten(Vector3(TUER-1.01,1.376,0.49),Vector3(0.29,0.024,0.032),"#514b41")
	_schrift("13",Vector3(TUER-0.96,1.94,0.374),0.0032,"#493c31")
	for s: float in [-1.0,1.0]:
		var ort := Vector3(TUER+s*0.845,0.23,0.76)
		_kasten(ort,Vector3(0.35,0.42,0.36),"#785b47")
		_kasten(ort+Vector3.UP*0.18,Vector3(0.39,0.07,0.39),"#a97858")
		var strauch := Moebel.modell("Strauch")
		if strauch:
			var busch := _modell._modell(_haus,strauch,null)
			var box := strauch.get_aabb()
			busch.scale = Vector3(0.54,0.48,0.51)/box.size
			busch.position = ort+Vector3.UP*0.155-(box.get_center()-Vector3.UP*box.size.y*0.5)*busch.scale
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
	if DisplayServer.get_name() != "headless":
		var modell := Brueckenmodell.new()
		_metallzaun(haus, modell)
		_bank(haus, modell)
		_mauerbeet(sektor, haus, modell)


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

static func _tiefe_am_boden(haus: Node3D, punkt: Vector2) -> float:
	var ort := haus.to_global(Vector3(punkt.x, 0.0, punkt.y))
	var frage := PhysicsRayQueryParameters3D.create(ort + Vector3.UP * 1.0, ort - Vector3.UP * 1.3, 1)
	var treffer := haus.get_world_3d().direct_space_state.intersect_ray(frage)
	return haus.to_local(treffer.position).y if not treffer.is_empty() else NAN


static func _metallzaun(haus: Node3D, modell: Brueckenmodell) -> void:
	var gruppe := Node3D.new()
	gruppe.name = "Niedriger Metallzaun"
	haus.add_child(gruppe)
	const Z := 3.43
	const HOEHE := 0.77
	var eisen := Brueckenmodell._material("#3e4540", 0.62, 0.35)
	var draht := Brueckenmodell._material("#545c52", 0.67, 0.30)
	var sockel := Brueckenmodell._material("#706c60")
	var pfosten: Array[Transform3D] = []
	var gitter: Array[Transform3D] = []
	var leisten: Array[Transform3D] = []
	# Der Zaun auf der Kapellenseite beginnt rechts vom roten Weg.
	# Links steht, wie auf dem Foto, ein einzelner Pfosten an der Einfahrt.
	var links := TUER - 0.67
	var y_links := _tiefe_am_boden(haus, Vector2(links, Z))
	if is_finite(y_links):
		pfosten.append(modell._stab(Vector3(links,y_links,Z), Vector3(links,y_links+HOEHE,Z), 0.057, 0.057))
	var vorher := Vector3.ZERO
	for i in 4:
		var x := TUER + 0.67 + i * 1.39
		var y := _tiefe_am_boden(haus, Vector2(x, Z))
		if not is_finite(y):
			break
		var fuss := Vector3(x, y, Z)
		pfosten.append(modell._stab(fuss, fuss + Vector3.UP * HOEHE, 0.066, 0.066))
		if i > 0:
			leisten.append(modell._stab(vorher + Vector3.UP * 0.043, fuss + Vector3.UP * 0.043, 0.12, 0.086))
			for h: float in [0.12, 0.29, 0.48, 0.68]:
				gitter.append(modell._stab(vorher + Vector3.UP * h, fuss + Vector3.UP * h, 0.012, 0.012))
			for j in range(1, 18):
				var ort := vorher.lerp(fuss, j / 18.0)
				gitter.append(modell._stab(ort + Vector3.UP * 0.09, ort + Vector3.UP * 0.69, 0.010, 0.010))
			var koerper := StaticBody3D.new()
			var form := BoxShape3D.new()
			form.size = Vector3(fuss.x - vorher.x, 0.70, 0.085)
			var kollision := CollisionShape3D.new()
			kollision.shape = form
			kollision.position = (vorher + fuss) * 0.5 + Vector3.UP * 0.35
			koerper.add_child(kollision)
			gruppe.add_child(koerper)
		vorher = fuss
	if not pfosten.is_empty():
		modell._sammelnetz(gruppe, pfosten, eisen)
	if not gitter.is_empty():
		modell._sammelnetz(gruppe, gitter, draht)
		modell._sammelnetz(gruppe, leisten, sockel)


static func _bank(haus: Node3D, modell: Brueckenmodell) -> void:
	var ort := Vector2(4.04, 0.83)
	var hoehe := _tiefe_am_boden(haus, ort)
	if not is_finite(hoehe):
		return
	var bank := StaticBody3D.new()
	bank.name = "Holzbank am Mesnerhaus"
	bank.position = Vector3(ort.x, hoehe, ort.y)
	haus.add_child(bank)
	var holz := Brueckenmodell._material("#694e3b")
	var eisen := Brueckenmodell._material("#41413a", 0.78, 0.2)
	for i in 4:
		modell._quader(bank, Vector3(0, 0.445, -0.19 + i * 0.10), Vector3(1.46, 0.053, 0.085), holz)
	for i in 3:
		modell._quader(bank, Vector3(0, 0.61 + i * 0.10, -0.23), Vector3(1.46, 0.078, 0.046), holz)
	for x: float in [-0.56,0.56]:
		modell._quader(bank, Vector3(x, 0.225, 0.12), Vector3(0.051, 0.45, 0.066), eisen)
		modell._quader(bank, Vector3(x, 0.46, -0.23), Vector3(0.055, 0.92, 0.063), eisen)
	var form := BoxShape3D.new()
	form.size = Vector3(1.46, 0.56, 0.43)
	var kollision := CollisionShape3D.new()
	kollision.shape = form
	kollision.position.y = 0.28
	bank.add_child(kollision)


static func _mauerbeet(sektor: Node3D, haus: Node3D, modell: Brueckenmodell) -> void:
	var strauch := Moebel.modell("Strauch")
	if strauch == null:
		return
	var gruppe := Node3D.new()
	gruppe.name = "Pflanzen an der Kapellenmauer"
	haus.add_child(gruppe)
	var blattbox := strauch.get_aabb()
	var blume := SphereMesh.new()
	blume.radial_segments = 6
	blume.rings = 3
	var farben := [Brueckenmodell._material("#b85461"), Brueckenmodell._material("#e2d9ba")]
	for i in 14:
		var x := -380.55 - i * 0.74
		var z := 363.10 + (x + 379.0) * -0.484 - 0.61 - (i % 2) * 0.24
		var lokal := haus.to_local(Vector3(x, haus.global_position.y, z))
		var y := _tiefe_am_boden(haus, Vector2(lokal.x, lokal.z))
		var aussen := Vector3(x, haus.global_position.y + y, z)
		if not is_finite(y) or Gras.auf_fahrbahn(sektor, aussen):
			continue
		var fuss := Vector3(lokal.x, y + 0.01, lokal.z)
		var mass := Vector3(0.71 + (i % 3) * 0.17, 0.57 + (i % 4) * 0.21, 0.53 + (i % 2) * 0.20)
		var pflanze := modell._modell(gruppe, strauch, null)
		pflanze.scale = mass / blattbox.size
		pflanze.position = fuss - Vector3(blattbox.get_center().x, blattbox.position.y, blattbox.get_center().z) * pflanze.scale
		pflanze.rotation.y = i * 1.14
		if i % 2 == 0:
			for j in 5:
				var pos := fuss + Vector3(sin(j * 2.4) * 0.19, mass.y * (0.67 + j * 0.043), cos(j * 2.4) * 0.21)
				var bluete := modell._modell(gruppe, blume, farben[(i / 2) % farben.size()])
				bluete.position = pos
				bluete.scale = Vector3(0.066, 0.045, 0.066)
