class_name Platz
extends Node
## Hauptplatz in vier Sektoren. Erst nach dem Laden den Belag unter den Fronten abfragen.

const SEKTOREN := ["S_N1_N1", "S_N1_P0", "S_P0_N1", "S_P0_P0"]

const Vorlagen := preload("res://scripts/stadtvorlagen.gd")
const MODELLORDNER := "res://strecke/platzmodell"
const MODELLPFAD := MODELLORDNER + "/hauptplatz.res"
var _modell_angefragt := false
var stadt: Stadt
var gesetzt := {}
var schaufenster: Array[Dictionary] = []
var bistrositze: Array[Dictionary] = []
var sitzbaenke: Array[Transform3D] = []
var _netze := {}
var _fertig := false
var _raum: PhysicsDirectSpaceState3D
var _wurzel: Node3D
var _leuchten: Array[OmniLight3D] = []
var _takt := 0.0


func _ready() -> void:
	stadt.sektor_bereit.connect(_sektor_bereit)


func _exit_tree() -> void:
	# Eine Fahrt kann enden, bevor der zweite Platzsektor geladen wurde.
	if _modell_angefragt and ResourceLoader.load_threaded_get_status(MODELLPFAD)!=ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(MODELLPFAD)
	_modell_angefragt = false


func _sektor_bereit(id_neu: String) -> void:
	if _fertig or id_neu not in SEKTOREN:
		return
	if not _modell_angefragt and Vorlagen.verzeichnis(MODELLORDNER, Vorlagen.PLATZ).get("platz", false) and ResourceLoader.exists(MODELLPFAD):
		_modell_angefragt = ResourceLoader.load_threaded_request(MODELLPFAD) == OK
	for id: String in SEKTOREN:
		if not stadt.ist_geladen(id):
			return
	_fertig = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	_raum = stadt.get_world_3d().direct_space_state
	var gruppe := Node3D.new()
	gruppe.name = "Hauptplatz"
	# Beim Fernladen den unfertigen Platz nicht kurz einblenden.
	var kamera := get_viewport().get_camera_3d()
	if kamera != null:
		gruppe.visible = kamera.global_position.distance_squared_to(Vector3(-4,9,-12)) < 260.0 ** 2
	stadt.add_child(gruppe)
	var anzahl := 0
	if _modell_angefragt:
		while ResourceLoader.load_threaded_get_status(MODELLPFAD) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		if ResourceLoader.load_threaded_get_status(MODELLPFAD) == ResourceLoader.THREAD_LOAD_LOADED:
			var paket := ResourceLoader.load_threaded_get(MODELLPFAD)
			_modell_angefragt = false
			var beginn := Time.get_ticks_usec()
			for haus: PackedScene in paket.get_meta("teile"):
				gruppe.add_child(haus.instantiate())
				if Time.get_ticks_usec() - beginn >= 1300:
					await get_tree().process_frame
					beginn = Time.get_ticks_usec()
			schaufenster.assign(paket.get_meta("schaufenster"))
			anzahl = paket.get_meta("fronten")
	if anzahl == 0:
		var fronten := HauptplatzFronten.new()
		anzahl = await fronten.baue(gruppe, boden)
		schaufenster = fronten.schaufenster
	if anzahl == 0 or not is_inside_tree():
		return
	_wurzel = gruppe
	_fenstergewande()
	_ausstatten()
	for licht: OmniLight3D in _wurzel.find_children("*", "OmniLight3D", true, false):
		_leuchten.append(licht)
	_raum = null
	print("LALABERG_PLATZ Fronten=", anzahl, " Moebel=", gesetzt)


## Auch am vorberechneten Platz die originalen Fenstermaße übernehmen.
## Alle Profile werden zu einer Instanzgruppe zusammengefasst.
func _fenstergewande() -> void:
	var lagen: Array[Transform3D] = []
	for inst: MultiMeshInstance3D in _wurzel.find_children("*","MultiMeshInstance3D",true,false):
		var mat := inst.material_override as ShaderMaterial
		if mat==null or mat.shader!=preload("res://shader/wohnfenster.gdshader"):
			continue
		var basis := _wurzel.global_transform.affine_inverse()*inst.global_transform
		for i in inst.multimesh.instance_count:
			var t := basis*inst.multimesh.get_instance_transform(i)
			if t.basis.y.length()<0.74 or t.basis.x.length()<0.46:
				continue
			t.basis.z = t.basis.z.normalized()
			lagen.append(t)
	if lagen.is_empty():
		return
	var modell := SurfaceTool.new()
	modell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	for x: float in [-0.564,0.564]:
		box.size=Vector3(0.076,1.12,0.235)
		modell.append_from(box,0,Transform3D(Basis.IDENTITY,Vector3(x,0,-0.01)))
	box.size=Vector3(1.21,0.063,0.23)
	modell.append_from(box,0,Transform3D(Basis.IDENTITY,Vector3(0,0.55,-0.005)))
	box.size=Vector3(1.28,0.038,0.31)
	modell.append_from(box,0,Transform3D(Basis.IDENTITY,Vector3(0,-0.554,0.051)))
	var kalk := StandardMaterial3D.new()
	kalk.albedo_color=Color("cfc1a9")
	kalk.roughness=0.83
	modell.set_material(kalk)
	var netz := MultiMesh.new()
	netz.transform_format=MultiMesh.TRANSFORM_3D
	netz.mesh=modell.commit()
	netz.instance_count=lagen.size()
	for i in lagen.size():
		netz.set_instance_transform(i,lagen[i])
	var rahmen := MultiMeshInstance3D.new()
	rahmen.name="Platzgewaende"
	rahmen.multimesh=netz
	rahmen.visibility_range_end=145.0
	_wurzel.add_child(rahmen)


func boden(p: Vector2) -> float:
	var raum := _raum if _raum != null else stadt.get_world_3d().direct_space_state
	# Start niedrig genug für Arkaden und Überhänge, hoch genug für die Ostseite.
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 18, p.y), Vector3(p.x, 3, p.y), 1)
	var t := raum.intersect_ray(q)
	if t.is_empty() or t["normal"].y < 0.70:
		return NAN
	return t["position"].y


func _process(delta: float) -> void:
	if _wurzel == null:
		return
	_takt -= delta
	if _takt > 0.0:
		return
	_takt = 0.25
	var kamera := get_viewport().get_camera_3d()
	if kamera == null:
		return
	_wurzel.visible = kamera.global_position.distance_squared_to(Vector3(-4, 9, -12)) < 260.0 ** 2
	if not _wurzel.visible:
		return
	var nacht := smoothstep(0.37, 0.9, Wetter.nachtwert)
	for l in _leuchten:
		var abstand := l.global_position.distance_squared_to(kamera.global_position)
		var an := nacht > 0.0 and abstand < 2800.0
		if l.visible != an:
			l.visible = an
		if an:
			l.light_energy = float(l.get_meta("nachtstaerke", 0.8)) * nacht * 1.26 * (1.0 - smoothstep(900.0, 2800.0, abstand))


func _ausstatten() -> void:
	var lagen := {}
	for name: String in ["Sonnenschirm", "Bistrotisch", "Stuhl", "Bank"]:
		var pfad := "res://daten/modelle/Platz_%s.glb" % name
		var modell := load(pfad) as PackedScene if ResourceLoader.exists(pfad) else null
		if modell != null:
			var szene := modell.instantiate()
			var teile := szene.find_children("*", "MeshInstance3D", true, false)
			if not teile.is_empty():
				_netze[name] = (teile[0] as MeshInstance3D).mesh
			szene.free()
		lagen[name] = []
	var bauteil := Brueckenmodell.new()
	var terrassendetails := Node3D.new()
	terrassendetails.name = "Tassen und Speisekarten"
	_wurzel.add_child(terrassendetails)
	var tassen: Array[Transform3D] = []
	var karten: Array[Transform3D] = []
	var tasse := CylinderMesh.new()
	tasse.height = 0.09
	tasse.top_radius = 0.049
	tasse.bottom_radius = 0.039
	tasse.radial_segments = 9
	var keramik := Brueckenmodell._material("#eee1c6", 0.43)
	var speisekarte := Brueckenmodell._material("#7f6552")
	for t: Array in HauptplatzDaten.TERRASSEN:
		var p: Vector2 = t[0]
		var richtung := Vector2.from_angle(t[1])
		var h := boden(p)
		if is_nan(h):
			continue
		_schirm(p, h, t[1], t[2])
		for i in int(t[3]):
			var e: Vector2 = p + richtung * ((float(i) - (float(t[3]) - 1) * 0.5) * 1.47)
			var y := boden(e)
			if is_nan(y):
				continue
			_lage(lagen, "Bistrotisch", e, y, t[1] + i * 0.14)
			for winkel: float in [-1.57, 1.57]:
				var s: Vector2 = e + richtung.rotated(winkel + i * 0.10) * 0.58
				var sy := boden(s)
				if not is_nan(sy):
					var hinten := (s-e).normalized()
					_lage(lagen, "Stuhl", s, sy, atan2(hinten.x,hinten.y))
					# Nur die äußeren Tische haben einen freien Zugang vom Reihenende.
					if _netze.has("Stuhl") and (i==0 or i==int(t[3])-1):
						var zugang := s+richtung*(-0.62 if i==0 else 0.62)
						var boden_y := boden(zugang)
						if not is_nan(boden_y) and absf(boden_y-sy)<0.12:
							bistrositze.append({"art":"Bistro","blick":Vector3(s.x,sy+0.035,s.y),
								"zugang":Vector3(zugang.x,boden_y+0.035,zugang.y),
								"richtung":Vector3(-hinten.x,0,-hinten.y)})
			var tp := Vector3(e.x, y + 0.79, e.y)
			tassen.append(Transform3D(Basis.IDENTITY,tp + Vector3(0.21,0.04,0.11)))
			var dreh := Basis(Vector3.UP,i+0.17)*Basis.from_scale(Vector3(0.16,0.019,0.22))
			karten.append(Transform3D(dreh,tp - Vector3(0.12,0.02,0.10)))
	if not tassen.is_empty():
		bauteil._sammelnetz(terrassendetails,karten,speisekarte)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = tasse
		mm.instance_count = tassen.size()
		for i in tassen.size():
			mm.set_instance_transform(i,tassen[i])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = keramik
		terrassendetails.add_child(inst)
	for bank: Array in HauptplatzDaten.BAENKE:
		var p: Vector2 = bank[0]
		var y := boden(p)
		if not is_nan(y):
			_lage(lagen, "Bank", p, y, bank[1])
			if _netze.has("Bank"):
				sitzbaenke.append(lagen["Bank"].back())
			_moebelkollision(Vector3(p.x, y + 0.29, p.y), Vector3(1.73, 0.58, 0.48), bank[1])
	for p: Vector2 in [Vector2(-8.6, -16.9), Vector2(-7.0, -1.1), Vector2(6.8, -7.4),
			Vector2(15.1, -19.3), Vector2(-32.0, 17.0), Vector2(-31.0, -31.0), Vector2(31.3, -23.7)]:
		var y := boden(p)
		if not is_nan(y):
			_pflanzkuebel(bauteil, p, y)
	for name: String in ["Bistrotisch", "Stuhl", "Bank"]:
		var liste: Array = lagen[name]
		gesetzt[name] = liste.size()
		if liste.is_empty() or not _netze.has(name):
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _netze[name]
		mm.instance_count = liste.size()
		for i in liste.size():
			mm.set_instance_transform(i, liste[i])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.name = "Platz_" + name
		inst.visibility_range_end = 210.0
		_wurzel.add_child(inst)


func _lage(lagen: Dictionary, name: String, p: Vector2, y: float, winkel: float) -> void:
	lagen[name].append(Transform3D(Basis(Vector3.UP, winkel), Vector3(p.x, y, p.y)))


func _moebelkollision(pos: Vector3, groesse: Vector3, winkel: float) -> void:
	var koerper := StaticBody3D.new()
	koerper.position = pos
	koerper.rotation.y = winkel
	var kollision := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = groesse
	kollision.shape = form
	koerper.add_child(kollision)
	_wurzel.add_child(koerper)


func _pflanzkuebel(bauteil: Brueckenmodell, p: Vector2, y: float) -> void:
	var topf := Node3D.new()
	topf.name = "Pflanzkuebel"
	topf.position = Vector3(p.x, y, p.y)
	topf.rotation.y = p.angle() * 0.3
	_wurzel.add_child(topf)
	var wand := Brueckenmodell._material("#686864" if p.x > 0.0 else "#81715c")
	var erde := Brueckenmodell._material("#4e4437")
	_moebelkollision(topf.position + Vector3.UP * 0.24, Vector3(0.75, 0.48, 0.57), topf.rotation.y)
	bauteil._quader(topf, Vector3(0, 0.226, 0), Vector3(0.75, 0.452, 0.57), wand)
	bauteil._quader(topf, Vector3(0, 0.438, 0), Vector3(0.73, 0.085, 0.54), wand)
	bauteil._quader(topf, Vector3(0, 0.480, 0), Vector3(0.66, 0.025, 0.49), erde)
	var strauch := Moebel.modell("Strauch")
	if strauch != null:
		var aabb := strauch.get_aabb()
		for i in 3:
			var inst := MeshInstance3D.new()
			inst.mesh = strauch
			var hoehe := (0.46 + i * 0.07) / maxf(0.1, aabb.size.y)
			var breite := (0.45 + i * 0.045) / maxf(0.1, aabb.size.x)
			inst.scale = Vector3(breite, hoehe, breite)
			var mitte := aabb.get_center()
			inst.position = Vector3(-0.22 + i * 0.22 - mitte.x * breite,
					0.470 - aabb.position.y * hoehe, sin(i * 2.8) * 0.11 - mitte.z * breite)
			inst.rotation.y = i * 1.74
			topf.add_child(inst)
	gesetzt["Blumenkuebel"] = gesetzt.get("Blumenkuebel", 0) + 1


func _schirm(p: Vector2, y: float, winkel: float, farbe: String) -> void:
	if not _netze.has("Sonnenschirm"):
		return
	var inst := MeshInstance3D.new()
	inst.mesh = _netze["Sonnenschirm"]
	inst.name = "Marktschirm"
	inst.position = Vector3(p.x, y, p.y)
	inst.rotation.y = winkel
	inst.visibility_range_end = 210.0
	for i in inst.mesh.get_surface_count():
		var m := inst.mesh.surface_get_material(i)
		if m != null and m.resource_name.begins_with("Schirmstoff"):
			inst.set_surface_override_material(i, Brueckenmodell._material(farbe, 0.9))
	_wurzel.add_child(inst)
	gesetzt["Sonnenschirm"] = gesetzt.get("Sonnenschirm", 0) + 1
