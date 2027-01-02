extends Node
## Hauptplatz und Alte Bergstraße nach Ortsansichten: Belagsplan und Ausstattung.
## Der Belag selbst steht in shader/innenstadtbelag.gdshaderinc. Was herumsteht, steht neben
## der Fahrbahn: pruefung/strassen.gd fährt beide Straßen mit einem Wagenkasten ab.

const ACHSE := preload("res://strecke/gassenachse.json")
const KARTE := "res://strecke/gassenkarte.bin"
const SEKTOREN := ["S_N1_N1", "S_N1_P0", "S_P0_N1", "S_P0_P0"]
const BERGSTRASSE := preload("res://scripts/bergstrasse.gd")

## Poller auf der Fußgängerseite der gestreiften Kante, dahinter die Durchfahrt.
const POLLER := [
	Vector2(35.4,-26.1), Vector2(31.4,-25.0), Vector2(27.2,-27.5), Vector2(24.3,-28.6),
	Vector2(21.2,-28.9), Vector2(18.1,-28.5), Vector2(15.1,-27.3), Vector2(1.6,-20.6),
	Vector2(-1.6,-19.8), Vector2(-7.4,-19.4), Vector2(-11.4,-19.3),
]
const KUGELN := [   # Winkel auf der Granitstufe des Marienbrunnens in Grad, Durchmesser
	[18.0,0.62], [62.0,0.92], [150.0,0.62], [172.0,0.92], [232.0,0.62], [268.0,0.92], [335.0,0.62],
]
const KUEBEL := [   # Ort und Drehung
	[Vector2(33.2,-26.4),0.75], [Vector2(12.6,-26.8),-0.55], [Vector2(-14.6,-19.9),0.1],
	[Vector2(-18.0,-20.6),0.2], [Vector2(39.2,-26.4),1.2],
	[Vector2(-40.7,-24.8),1.57], [Vector2(-40.6,-33.8),1.57],
]
const STELEN := [[Vector2(29.0,-27.4),-0.75], [Vector2(-5.0,-20.1),-0.1]]
const BUEGEL := [[Vector2(33.6,-28.6),0.4,5], [Vector2(-26.2,-44.6),0.0,4]]   # Ort, Drehung, Zahl
const FAHNEN := [Vector2(-38.9,-24.2), Vector2(-38.9,-37.0)]
const SEILE := [   # Seilleuchten zwischen den Häusern, Höhe über dem Boden
	[Vector2(36.4,-32.0),Vector2(31.9,-6.6),9.2],
]

var stadt: Stadt
var gesetzt := {}
var fertig := false
var _wurzel: Node3D
var _koerper: StaticBody3D
var _zufall := RandomNumberGenerator.new()
var _leuchten: Array[OmniLight3D] = []
var _schirme: StandardMaterial3D
var _takt := 0.0


func _enter_tree() -> void:
	var feld: Array = ACHSE.data.feld
	var bild := Image.create_from_data(int(feld[2]), int(feld[3]), false, Image.FORMAT_RGBAH,
			FileAccess.get_file_as_bytes(KARTE))
	# Vorgabe am Shader statt am Material: gilt auch für die vorgebackenen Bodenpakete.
	preload("res://shader/stadtboden.gdshader").set_default_texture_parameter("gassenkarte",
			ImageTexture.create_from_image(bild))


func _ready() -> void:
	stadt.sektor_bereit.connect(_sektor_bereit)


func _sektor_bereit(id: String) -> void:
	if _wurzel != null or id not in SEKTOREN:
		return
	for s: String in SEKTOREN:
		if not stadt.ist_geladen(s):
			return
	_wurzel = Node3D.new()
	_wurzel.name = "Innenstadt"
	stadt.add_child(_wurzel)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_koerper = StaticBody3D.new()
	_koerper.name = "Kollision"
	_koerper.collision_layer = Verkehr.PARK_EBENE
	_koerper.collision_mask = 0
	_wurzel.add_child(_koerper)
	_zufall.seed = 1158
	# Über mehrere Bilder verteilt, damit das Nachladen nicht ruckelt.
	for schritt: Callable in [_poller, _kugeln, _pflanzkuebel, _stelen, _radbuegel, _fahnen, _seilleuchten,
			_gruen_am_haus, _holzkaesten]:
		schritt.call()
		await get_tree().process_frame
		if not is_inside_tree():
			return
	fertig = true
	print("LALABERG_INNENSTADT ", gesetzt)


func _process(delta: float) -> void:
	_takt -= delta
	if _takt > 0.0 or _leuchten.is_empty():
		return
	_takt = 0.3
	var nacht := smoothstep(0.37, 0.9, Wetter.nachtwert)
	_schirme.emission_energy_multiplier = nacht * 3.2
	var kamera := get_viewport().get_camera_3d()
	for l in _leuchten:
		var weit := 1e9 if kamera == null else l.global_position.distance_squared_to(kamera.global_position)
		l.visible = nacht > 0.0 and weit < 3600.0
		l.light_energy = 1.5 * nacht * (1.0 - smoothstep(1600.0, 3600.0, weit))


# --- Hilfen -------------------------------------------------------------------

func _boden(p: Vector2, von := 60.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, von, p.y), Vector3(p.x, 3.0, p.y), 1)
	var t := stadt.get_world_3d().direct_space_state.intersect_ray(q)
	return NAN if t.is_empty() or t["normal"].y < 0.7 else t["position"].y


func _lage(p: Vector2, winkel := 0.0, masse := Vector3.ONE, von := 18.0) -> Transform3D:
	var y := _boden(p, von)
	return Transform3D(Basis(Vector3.UP, winkel) * Basis.from_scale(masse), Vector3(p.x, y, p.y))


func _stelle(name: String, netz: Mesh, lagen: Array[Transform3D], sicht: float, stoff: Material = null) -> void:
	lagen = lagen.filter(func(t: Transform3D) -> bool: return is_finite(t.origin.y))
	gesetzt[name] = lagen.size()
	if lagen.is_empty():
		return
	# Je Feld von 60 m eine Gruppe, damit Sichtweite und Ausblenden greifen.
	var felder := {}
	for t in lagen:
		var k := Vector2i(floori(t.origin.x / 60.0), floori(t.origin.z / 60.0))
		if not felder.has(k):
			felder[k] = []
		felder[k].append(t)
	for k: Vector2i in felder:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = netz
		mm.instance_count = felder[k].size()
		for i in felder[k].size():
			mm.set_instance_transform(i, felder[k][i])
		var inst := MultiMeshInstance3D.new()
		inst.name = "%s_%d_%d" % [name, k.x, k.y]
		inst.multimesh = mm
		inst.material_override = stoff
		inst.visibility_range_end = sicht
		inst.visibility_range_end_margin = sicht * 0.08
		if sicht < 60.0:
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wurzel.add_child(inst)


func _sperre(t: Transform3D, form: Shape3D, hoehe: float) -> void:
	if not is_finite(t.origin.y):
		return
	var k := CollisionShape3D.new()
	k.shape = form
	k.transform = Transform3D(t.basis.orthonormalized(), t.origin + Vector3.UP * hoehe)
	_koerper.add_child(k)


static func _lack(rau := 0.7, metall := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rau
	m.metallic = metall
	return m


static func _dazu(st: SurfaceTool, netz: PrimitiveMesh, lage: Transform3D, farbe: Color) -> void:
	var a := netz.get_mesh_arrays()
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i: int in a[Mesh.ARRAY_INDEX]:
		st.set_color(farbe)
		st.set_normal((lage.basis.inverse().transposed() * n[i]).normalized())
		st.add_vertex(lage * p[i])


static func _kasten(st: SurfaceTool, mitte: Vector3, masse: Vector3, farbe: Color) -> void:
	var b := BoxMesh.new()
	b.size = masse
	_dazu(st, b, Transform3D(Basis.IDENTITY, mitte), farbe)


static func _rohr(st: SurfaceTool, a: Vector3, b: Vector3, r: float, farbe: Color, seiten := 8, r2 := -1.0) -> void:
	var z := CylinderMesh.new()
	z.height = a.distance_to(b)
	z.bottom_radius = r
	z.top_radius = r if r2 < 0.0 else r2
	z.radial_segments = seiten
	z.rings = 0
	var y := a.direction_to(b)
	var x := y.cross(Vector3.FORWARD if absf(y.y) > 0.9 else Vector3.UP).normalized()
	_dazu(st, z, Transform3D(Basis(x, y, x.cross(y)), a.lerp(b, 0.5)), farbe)


static func _anfang() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _ende(st: SurfaceTool, stoff: Material) -> ArrayMesh:
	st.set_material(stoff)
	return st.commit()


## Einzelne Blätter und Blüten in einem Ellipsoid, Normalen nach außen für weiches Licht.
func _busch(st: SurfaceTool, mitte: Vector3, radien: Vector3, blaetter: int, blueten: int, rot: Array, mass := 0.075) -> void:
	for i in blaetter + blueten:
		var r := Vector3(_zufall.randfn(), _zufall.randfn(), _zufall.randfn()).normalized()
		var bluete := i >= blaetter
		if bluete:
			r.y = absf(r.y) * 0.9 + 0.1
		var p := mitte + r * radien * (1.02 if bluete else _zufall.randf_range(0.55, 1.0))
		var quer := r.cross(Vector3(_zufall.randfn(), _zufall.randfn(), _zufall.randfn())).normalized()
		var hoch := (quer.cross(r) + r * _zufall.randf_range(-0.5, 0.9)).normalized()
		var g := mass * _zufall.randf_range(0.65, 1.25) * (0.78 if bluete else 1.0)
		var farbe: Color = rot[_zufall.randi() % rot.size()] if bluete else Color("#3d5a2a").lerp(Color("#7d9a48"), _zufall.randf())
		farbe = farbe.darkened(0.30 * (1.0 - clampf(r.y * 0.5 + 0.6, 0.0, 1.0)))
		var e := [p - quer * g * 0.5, p + hoch * g * 0.35 + r * g * 0.1, p + quer * g * 0.5, p - hoch * g * 0.55]
		if bluete:   # gefüllte Blüte: zweites, gekreuztes Blatt
			e.append_array([p - r * g * 0.4, p + hoch * g * 0.4, p + r * g * 0.4, p - hoch * g * 0.4])
		for j in range(0, e.size(), 4):
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(farbe)
				st.set_normal((r + Vector3.UP * 0.4).normalized())
				st.add_vertex(e[j + k])


static func _laub() -> StandardMaterial3D:
	var m := _lack(0.86)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# --- Hauptplatz ---------------------------------------------------------------

func _poller() -> void:
	var st := _anfang()
	var grau := Color("#2d3033")
	_rohr(st, Vector3.ZERO, Vector3.UP * 0.90, 0.056, grau, 14)
	_rohr(st, Vector3.UP * 0.90, Vector3.UP * 0.935, 0.056, grau, 14, 0.030)
	_rohr(st, Vector3.ZERO, Vector3.UP * 0.018, 0.092, Color("#4a4b4b"), 14, 0.085)
	_rohr(st, Vector3.UP * 0.75, Vector3.UP * 0.81, 0.0575, Color("#c9c8c2"), 14)
	var lagen: Array[Transform3D] = []
	var form := CylinderShape3D.new()
	form.radius = 0.06
	form.height = 0.94
	for p: Vector2 in POLLER:
		lagen.append(_lage(p))
		_sperre(lagen[-1], form, 0.47)
	_stelle("Poller", _ende(st, _lack(0.42, 0.35)), lagen, 120.0)


func _kugeln() -> void:
	var kugel := SphereMesh.new()
	kugel.radius = 0.5
	kugel.height = 0.96
	kugel.radial_segments = 32
	kugel.rings = 16
	var lagen: Array[Transform3D] = []
	for k: Array in KUGELN:
		var p := Vector2(0.3, -5.2) + Vector2.from_angle(deg_to_rad(k[0])) * 7.42 * Vector2(1.0, 0.92)
		var t := _lage(p, k[0], Vector3.ONE * float(k[1]))
		t.origin.y += float(k[1]) * 0.45
		lagen.append(t)
		var form := SphereShape3D.new()
		form.radius = float(k[1]) * 0.5
		_sperre(t, form, 0.0)
	var stein := ShaderMaterial.new()
	stein.shader = preload("res://shader/nagelfluh.gdshader")
	_stelle("Steinkugeln", kugel, lagen, 170.0, stein)


func _pflanzkuebel() -> void:
	var st := _anfang()
	var grau := Color("#3c3f42")
	_kasten(st, Vector3(0, 0.27, 0), Vector3(1.20, 0.46, 0.52), grau)
	_kasten(st, Vector3(0, 0.50, 0.245), Vector3(1.26, 0.06, 0.07), grau.lightened(0.08))
	_kasten(st, Vector3(0, 0.50, -0.245), Vector3(1.26, 0.06, 0.07), grau.lightened(0.08))
	for x: float in [-0.595, 0.595]:
		_kasten(st, Vector3(x, 0.50, 0), Vector3(0.07, 0.06, 0.42), grau.lightened(0.08))
		_kasten(st, Vector3(x * 0.75, 0.02, 0), Vector3(0.10, 0.04, 0.44), Color("#1f2021"))
	_kasten(st, Vector3(0, 0.487, 0), Vector3(1.12, 0.02, 0.42), Color("#3a2c20"))
	var netz := _ende(st, _lack(0.66))
	var gruen := _anfang()
	_busch(gruen, Vector3(-0.30, 0.60, 0), Vector3(0.34, 0.24, 0.27), 230, 46, [Color("#c4161d"), Color("#d8262a"), Color("#a80f1c")])
	_busch(gruen, Vector3(0.28, 0.61, 0), Vector3(0.36, 0.26, 0.27), 230, 46, [Color("#c4161d"), Color("#e2574f"), Color("#d8262a")])
	var pflanze := _ende(gruen, _laub())
	var lagen: Array[Transform3D] = []
	var form := BoxShape3D.new()
	form.size = Vector3(1.24, 0.56, 0.54)
	for k: Array in KUEBEL:
		lagen.append(_lage(k[0], k[1]))
		_sperre(lagen[-1], form, 0.28)
	_stelle("Kuebel", netz, lagen, 170.0)
	_stelle("Geranien", pflanze, lagen, 130.0)


func _stelen() -> void:
	var st := _anfang()
	_kasten(st, Vector3(0, 0.92, 0), Vector3(0.52, 1.84, 0.11), Color("#e6e6e2"))
	_kasten(st, Vector3(0, 0.05, 0), Vector3(0.56, 0.10, 0.15), Color("#5a5d60"))
	for z: float in [-0.057, 0.057]:
		_kasten(st, Vector3(0, 1.52, z), Vector3(0.42, 0.42, 0.006), Color("#1c56a6"))
		_kasten(st, Vector3(0, 1.17, z), Vector3(0.42, 0.012, 0.004), Color("#83868a"))
	var lagen: Array[Transform3D] = []
	var form := BoxShape3D.new()
	form.size = Vector3(0.52, 1.84, 0.12)
	for s: Array in STELEN:
		var t := _lage(s[0], s[1])
		lagen.append(t)
		_sperre(t, form, 0.92)
		if not is_finite(t.origin.y):
			continue
		for seite: float in [0.0, PI]:
			for zeile: Array in [["P", 1.52, 150, 0.0026, Color.WHITE], ["Altstadt", 1.09, 48, 0.0014, Color("#33373b")],
					["Parkhäuser Schlossberg\nund Lechstraße", 0.97, 40, 0.0010, Color("#33373b")]]:
				var l := Label3D.new()
				l.text = zeile[0]
				l.font_size = zeile[2]
				l.pixel_size = zeile[3]
				l.modulate = zeile[4]
				l.outline_size = 0
				l.double_sided = false
				l.transform = t * Transform3D(Basis(Vector3.UP, seite), Vector3(0, zeile[1], 0.062).rotated(Vector3.UP, seite))
				l.visibility_range_end = 48.0
				l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_wurzel.add_child(l)
	_stelle("Parkstelen", _ende(st, _lack(0.5)), lagen, 150.0)


func _radbuegel() -> void:
	var st := _anfang()
	var stahl := Color("#8f9496")
	var punkte := [Vector3(-0.40, 0, 0), Vector3(-0.40, 0.70, 0), Vector3(-0.33, 0.80, 0), Vector3(0.33, 0.80, 0),
			Vector3(0.40, 0.70, 0), Vector3(0.40, 0, 0)]
	for i in punkte.size() - 1:
		_rohr(st, punkte[i], punkte[i + 1], 0.024, stahl, 9)
	_rohr(st, Vector3(-0.40, 0.42, 0), Vector3(0.40, 0.42, 0), 0.014, stahl, 7)
	var lagen: Array[Transform3D] = []
	var form := BoxShape3D.new()
	form.size = Vector3(0.84, 0.82, 0.06)
	for b: Array in BUEGEL:
		for i in int(b[2]):
			var p: Vector2 = b[0] + Vector2(sin(b[1]), cos(b[1])) * 0.95 * (i - (int(b[2]) - 1) * 0.5)
			lagen.append(_lage(p, b[1]))
			_sperre(lagen[-1], form, 0.41)
	_stelle("Radbuegel", _ende(st, _lack(0.34, 0.75)), lagen, 90.0)


func _fahnen() -> void:
	var st := _anfang()
	_rohr(st, Vector3.ZERO, Vector3.UP * 8.6, 0.062, Color("#c6c9ca"), 14, 0.036)
	_rohr(st, Vector3.UP * 8.6, Vector3.UP * 8.7, 0.055, Color("#a89a62"), 12, 0.02)
	_rohr(st, Vector3.ZERO, Vector3.UP * 0.05, 0.15, Color("#6d7072"), 14)
	var tuch := PlaneMesh.new()
	tuch.orientation = PlaneMesh.FACE_Z
	tuch.size = Vector2(1.95, 1.25)
	tuch.subdivide_width = 18
	tuch.subdivide_depth = 6
	tuch.center_offset = Vector3(1.03, 7.85, 0)
	var stoff := ShaderMaterial.new()
	stoff.shader = preload("res://shader/fahne.gdshader")
	var lagen: Array[Transform3D] = []
	var form := CylinderShape3D.new()
	form.radius = 0.07
	form.height = 3.0
	for i in FAHNEN.size():
		lagen.append(_lage(FAHNEN[i], -0.35 + 0.2 * i))
		_sperre(lagen[-1], form, 1.5)
	_stelle("Fahnenmasten", _ende(st, _lack(0.35, 0.6)), lagen, 260.0)
	_stelle("Fahnen", tuch, lagen, 260.0, stoff)


## Leuchten an Stahlseilen quer über der Straße, in Landsberg an vielen Gassen zu sehen.
func _seilleuchten() -> void:
	var seile: Array = []
	for s: Array in SEILE:
		var m := _boden(s[0].lerp(s[1], 0.5), 30.0)
		if is_finite(m):
			seile.append([Vector3(s[0].x, m + float(s[2]) + 0.6, s[0].y), Vector3(s[1].x, m + float(s[2]) + 0.6, s[1].y)])
	var letzte := -20.0
	for s: Array in ACHSE.data.stationen:
		# Nur wo beidseits ein Haus steht, dort trägt die Wand das Seil.
		if s[0] - letzte < 27.0 or s[7] > 5.2 or s[8] > 5.2 or s[0] > 120.0 or s[0] < 8.0:
			continue
		letzte = s[0]
		var quer := Vector3(s[4], 0, s[5])
		var mitte := Vector3(s[1], s[3] + 6.3, s[2])
		seile.append([mitte + quer * float(s[7]), mitte - quer * float(s[8])])
	_schirme = _lack(0.4)
	_schirme.emission_enabled = true
	_schirme.emission = Color("#ffd9a0")
	_schirme.emission_energy_multiplier = 0.0
	var schwarz := Color("#26282a")
	var eisen := _lack(0.5, 0.4)
	for s: Array in seile:
		var seil := _anfang()
		var st := _anfang()
		var schirm := _anfang()
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var durchhang := a.distance_to(b) * 0.022
		var vor := a
		for i in range(1, 13):
			var t := i / 12.0
			var p := a.lerp(b, t) - Vector3.UP * durchhang * 4.0 * t * (1.0 - t)
			_rohr(seil, vor, p, 0.011, schwarz, 4)
			vor = p
		var m := a.lerp(b, 0.5) - Vector3.UP * durchhang
		_rohr(st, m, m - Vector3.UP * 0.14, 0.035, schwarz, 10)
		_rohr(st, m - Vector3.UP * 0.24, m - Vector3.UP * 0.14, 0.27, schwarz, 20, 0.07)
		_rohr(schirm, m - Vector3.UP * 0.265, m - Vector3.UP * 0.235, 0.21, Color("#f4e6c4"), 20, 0.23)
		var licht := OmniLight3D.new()
		licht.position = m - Vector3.UP * 0.5
		licht.omni_range = 12.0
		licht.light_color = Color("#ffd9a0")
		licht.visible = false
		_wurzel.add_child(licht)
		_leuchten.append(licht)
		# Das dünne Seil flimmert, sobald es schmaler als ein Bildpunkt wird: früher ausblenden.
		for teil: Array in [[_ende(seil, eisen), 26.0], [_ende(st, eisen), 130.0], [_ende(schirm, _schirme), 130.0]]:
			var inst := MeshInstance3D.new()
			inst.mesh = teil[0]
			inst.visibility_range_end = teil[1]
			inst.visibility_range_end_margin = 6.0
			inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_wurzel.add_child(inst)
	gesetzt["Seilleuchten"] = seile.size()


# --- Alte Bergstraße ----------------------------------------------------------

## Kletterrosen an den Hausgrenzen, Gras und Löwenzahn in der Fuge am Hausfuß.
func _gruen_am_haus() -> void:
	var rosen: Array[Transform3D] = []
	var stationen: Array = ACHSE.data.stationen
	for i: int in [2, 7, 11, 13, 17, 22]:
		var z: Array = BERGSTRASSE.ZEILEN[i]
		var a := Vector2(z[0].x, z[0].z)
		var b := Vector2(z[1].x, z[1].z)
		var rechts := b.direction_to(a)
		var aus := Vector2(-rechts.y, rechts.x)
		rosen.append(_lage(a + rechts * 0.10 + aus * 0.17, atan2(aus.x, aus.y), Vector3.ONE * _zufall.randf_range(0.88, 1.12), 40.0))
	var st := _anfang()
	var holz := Color("#4d3a29")
	var vor := Vector3(0, 0, 0)
	for i in range(1, 9):
		var p := Vector3(sin(i * 1.9) * 0.07, i * 0.34, 0.01 * (i % 2))
		_rohr(st, vor, p, 0.022 - i * 0.0015, holz, 6)
		vor = p
	var rot := [Color("#b3131f"), Color("#cf2233"), Color("#8f0d1c")]
	for k: Array in [[0.0, 1.35, 0.23, 0.42], [0.06, 1.95, 0.30, 0.45], [-0.07, 2.52, 0.34, 0.38], [0.10, 2.92, 0.26, 0.24]]:
		_busch(st, Vector3(k[0], k[1], 0.04), Vector3(k[2], k[3], 0.17), 150, 17, rot, 0.085)
	_stelle("Kletterrosen", _ende(st, _laub()), rosen, 95.0)

	var gras: Array[Transform3D] = []
	for s: Array in stationen:
		for seite: int in [7, 8]:
			if s[seite] > 6.2 or s[0] > 170.0 or _zufall.randf() < 0.45:
				continue
			var quer := Vector2(s[4], s[5]) * (1.0 if seite == 7 else -1.0)
			var p: Vector2 = Vector2(s[1], s[2]) + quer * (float(s[seite]) - 0.07) \
					+ Vector2(quer.y, -quer.x) * _zufall.randf_range(-0.45, 0.45)
			var t := _lage(p, _zufall.randf() * TAU, Vector3.ONE * _zufall.randf_range(0.6, 1.3), s[3] + 1.5)
			if is_finite(t.origin.y) and absf(t.origin.y - s[3]) < 0.7:
				gras.append(t)
	var halme := _anfang()
	for i in 22:
		var r := Vector2.from_angle(_zufall.randf() * TAU)
		var fuss := Vector3(r.x, 0, r.y) * _zufall.randf_range(0.0, 0.10)
		var hoch := _zufall.randf_range(0.07, 0.20)
		var spitze := fuss + Vector3(r.x * hoch * 0.6, hoch, r.y * hoch * 0.6)
		var quer3 := Vector3(-r.y, 0, r.x) * _zufall.randf_range(0.005, 0.012)
		var farbe := Color("#5d7434").lerp(Color("#93a152"), _zufall.randf())
		for e: Vector3 in [fuss - quer3, spitze, fuss + quer3]:
			halme.set_color(farbe.darkened(0.35) if e != spitze else farbe)
			halme.set_normal(Vector3.UP)
			halme.add_vertex(e)
	_stelle("Hausfussgras", _ende(halme, _laub()), gras, 38.0)


## Bepflanzte Holzkästen auf dem Gehweg, dicht an der Wand.
func _holzkaesten() -> void:
	var st := _anfang()
	for i in 4:
		var ton := Color("#9a6a3d").lerp(Color("#7d5531"), fposmod(i * 0.37, 1.0))
		for z: float in [-0.17, 0.17]:
			_kasten(st, Vector3(0, 0.075 + i * 0.095, z), Vector3(0.62, 0.086, 0.028), ton)
		for x: float in [-0.30, 0.30]:
			_kasten(st, Vector3(x, 0.075 + i * 0.095, 0), Vector3(0.028, 0.086, 0.33), ton.darkened(0.08))
	for x: float in [-0.29, 0.29]:
		for z: float in [-0.16, 0.16]:
			_kasten(st, Vector3(x, 0.20, z), Vector3(0.045, 0.42, 0.045), Color("#6c4a2b"))
	_kasten(st, Vector3(0, 0.37, 0), Vector3(0.58, 0.02, 0.32), Color("#38291d"))
	var gruen := _anfang()
	_busch(gruen, Vector3(-0.12, 0.50, 0), Vector3(0.22, 0.20, 0.17), 130, 26, [Color("#7a78c8"), Color("#a5a3e0"), Color("#e3e0f0")])
	_busch(gruen, Vector3(0.15, 0.53, 0), Vector3(0.20, 0.24, 0.17), 130, 26, [Color("#d2262f"), Color("#e8a02c"), Color("#c4161d")])
	var lagen: Array[Transform3D] = []
	var form := BoxShape3D.new()
	form.size = Vector3(0.64, 0.46, 0.36)
	for i: int in [4, 8, 14, 18, 24]:
		var z: Array = BERGSTRASSE.ZEILEN[i]
		var a := Vector2(z[0].x, z[0].z)
		var b := Vector2(z[1].x, z[1].z)
		var rechts := b.direction_to(a)
		var aus := Vector2(-rechts.y, rechts.x)
		lagen.append(_lage(b + rechts * 0.42 + aus * 0.31, atan2(aus.x, aus.y), Vector3.ONE, 40.0))
		_sperre(lagen[-1], form, 0.23)
	_stelle("Holzkaesten", _ende(st, _lack(0.82)), lagen, 80.0)
	_stelle("Kastenblumen", _ende(gruen, _laub()), lagen, 70.0)
