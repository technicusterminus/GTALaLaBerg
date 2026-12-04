class_name Gras
extends Node
## Echtes Gras um die Kamera: Bueschel aus einzelnen Halmen auf den Wiesenflaechen.
##
## Wiese ist, was die Shader als Rasen malen: Gelaendeflaechen (stil 1) in gruener Farbe,
## in der Innenstadt wie am Stadtrand. Beim Laden eines Sektors merkt sich dieses Skript
## deren Dreiecke in einem Raster aus 12-m-Zellen, dazu die harten Flaechen (Strasse, Platz,
## Gehweg, Wasser), unter denen nichts waechst. Um die Kamera werden bis 45 m Zellen mit
## Buescheln gefuellt (hoechstens drei je Bild), entfernte wieder geraeumt. Die Hoehe kommt
## aus dem Dreieck selbst - kein Strahl noetig.

const ZELLE := 12.0
const WEIT := 36.0
const DICHTE := 10.0                 ## Bueschel je Quadratmeter Wiese
const JE_BILD := 3                   ## neue Zellen je Bild (Ruckeln beim Fahren vermeiden)

var stadt: Stadt
var bueschel_zahl := 0               ## gerade stehende Bueschel, fuer Rauchtest und Messung
var _wiese := {}                     ## Sektorwurzel -> {Vector2i: Array [a, b, c, farbe]}
var _hart := {}                      ## Sektorwurzel -> {Vector2i: Array [a, b, c]}
var _zellen := {}                    ## Vector2i -> MultiMeshInstance3D
var _netz: ArrayMesh
var _fernnetz: ArrayMesh
var _material: ShaderMaterial
var _uhr := 0.0


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shader/gras.gdshader")
	_netz = _baue_bueschel()
	_fernnetz = _baue_bueschel(true)
	stadt.sektor_bereit.connect(_sektor_bereit)


func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel == null:
		return
	var wiese: Dictionary = wurzel.get_meta(&"wiesenraster", {})
	var hart: Dictionary = wurzel.get_meta(&"harte_bodenflaechen", {})
	# Die Straßenmöbel nutzen dasselbe Höhenraster wie die Grashalme.
	var fronten := wurzel.get_node_or_null("Strassenfronten")
	if fronten!=null:
		for e: PackedVector3Array in fronten.get_meta("gartenbelaege",[]):
			_eintragen(hart,e[0],e[1],e[2],Vector3.ZERO)
			_eintragen(hart,e[0],e[2],e[3],Vector3.ZERO)
	if not wiese.is_empty():
		# Eine Zelle kann während der Anfahrt schon vor ihrem Gelände geprüft worden sein.
		for zelle: Vector2i in _zellen.keys():
			if _zellen[zelle] == null and wiese.has(zelle):
				_zellen.erase(zelle)
		_wiese[wurzel] = wiese
		_hart[wurzel] = hart


## Materialeigenschaften werden auf dem Hauptthread gelesen. Der Ladethread
## bekommt ausschließlich Werte und die endgültigen, zugeschnittenen Dreiecke.
static func bodenauftrag(m: ShaderMaterial, pos: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var stil = m.get_shader_parameter("stil")
	var stil_i := 0 if stil == null else int(stil)
	var farbe = m.get_shader_parameter("farbe")
	var rand := m.shader.resource_path.ends_with("stadtrand.gdshader")
	var ist_wiese := false
	var basis := Vector3.ZERO
	if stil_i == 1 and farbe is Vector3:
		# stadt.gdshader rechnet sRGB -> linear, stadtrand.gdshader nimmt die Farbe linear.
		var f: Vector3 = farbe
		var lin := f if rand else Vector3(pow(f.x, 2.2), pow(f.y, 2.2), pow(f.z, 2.2))
		ist_wiese = lin.y > lin.x * 1.05 and lin.y > lin.z
		basis = lin
	# Hart: Wasser, Pflaster, Strasse (Innenstadt); am Stadtrand alles Waagerechte ausser Gelaende.
	var ist_hart: bool = stil_i in [2, 5, 6] if not rand else (m.get_shader_parameter("oben") == true and stil_i != 1)
	if not ist_wiese and not ist_hart:
		return []
	var fahrbahn: bool = m.get_shader_parameter("streckenfahrbahn") == true
	return [pos, idx, ist_wiese, basis, fahrbahn]


static func rastere(auftraege: Array) -> Dictionary:
	var wiese := {}
	var hart := {}
	for abschnitt: Array in auftraege:
		var pos: PackedVector3Array = abschnitt[0]
		var idx: PackedInt32Array = abschnitt[1]
		var ist_wiese: bool = abschnitt[2]
		var basis: Vector3 = abschnitt[3]
		var fahrbahn: bool = abschnitt[4]
		for i in range(0, idx.size() - 2, 3):
			var p0 := pos[idx[i]]
			var p1 := pos[idx[i + 1]]
			var p2 := pos[idx[i + 2]]
			var n := (p1 - p0).cross(p2 - p0)
			if n.length_squared() < 1e-6:
				continue
			if ist_wiese and absf(n.normalized().y) < 0.85:
				continue          # steile Boeschung: keine Halme
			var ziel := wiese if ist_wiese else hart
			_eintragen(ziel,p0,p1,p2,basis,fahrbahn)
	return {"wiese": wiese, "hart": hart}


static func _eintragen(ziel: Dictionary,p0: Vector3,p1: Vector3,p2: Vector3,basis: Vector3,fahrbahn := false) -> void:
	# Inverse Projektion einmal je Dreieck; pro Halm genügen danach zwei Skalarprodukte.
	var a := Vector2(p0.x, p0.z)
	var ab := Vector2(p1.x-p0.x, p1.z-p0.z)
	var ac := Vector2(p2.x-p0.x, p2.z-p0.z)
	var det := ab.cross(ac)
	if absf(det) < 0.000001:
		return
	var koeff_b := Vector2(ac.y, -ac.x) / det
	var koeff_c := Vector2(-ab.y, ab.x) / det
	var eintrag := [a, koeff_b, koeff_c, basis, fahrbahn, Vector3(p0.y, p1.y-p0.y, p2.y-p0.y)]
	var lo := Vector2i(floori(minf(p0.x, minf(p1.x, p2.x)) / ZELLE), floori(minf(p0.z, minf(p1.z, p2.z)) / ZELLE))
	var hi := Vector2i(floori(maxf(p0.x, maxf(p1.x, p2.x)) / ZELLE), floori(maxf(p0.z, maxf(p1.z, p2.z)) / ZELLE))
	if (hi.x - lo.x + 1) * (hi.y - lo.y + 1) > 400:
		return            # riesige Dreiecke (Gelaendeplatte am Rand): auslassen
	for zx in range(lo.x, hi.x + 1):
		for zz in range(lo.y, hi.y + 1):
			var k := Vector2i(zx, zz)
			if not ziel.has(k):
				ziel[k] = []
			(ziel[k] as Array).append(eintrag)


func _process(_delta: float) -> void:
	var kam := get_viewport().get_camera_3d()
	if kam == null:
		return
	var hier := kam.global_position
	# Entladene Sektoren vergessen.
	for w in _wiese.keys():
		if not is_instance_valid(w):
			_wiese.erase(w)
			_hart.erase(w)
	var mitte := Vector2i(floori(hier.x / ZELLE), floori(hier.z / ZELLE))
	var r := int(ceil(WEIT / ZELLE))
	# Zu weit weg: raeumen.
	for k: Vector2i in _zellen.keys():
		var zm := (Vector2(k) + Vector2(0.5, 0.5)) * ZELLE
		var abstand := zm.distance_to(Vector2(hier.x, hier.z))
		var mi: MultiMeshInstance3D = _zellen[k]
		if abstand > WEIT + ZELLE:
			if is_instance_valid(mi):
				bueschel_zahl -= mi.multimesh.instance_count
				mi.queue_free()
			_zellen.erase(k)
		elif is_instance_valid(mi):
			# Aus der Ferne bleibt die Silhouette jedes einzelnen Halms erhalten.
			# Getrennte Schwellen verhindern ein Flackern beim Vorbeifahren.
			if abstand > 17.0 and mi.multimesh.mesh != _fernnetz:
				mi.multimesh.mesh = _fernnetz
			elif abstand < 14.0 and mi.multimesh.mesh != _netz:
				mi.multimesh.mesh = _netz
	# Fehlende Zellen in der Naehe fuellen, die naechsten zuerst.
	var neu: Array = []
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var k := mitte + Vector2i(dx, dz)
			if _zellen.has(k):
				continue
			var zm := (Vector2(k) + Vector2(0.5, 0.5)) * ZELLE
			var d := zm.distance_to(Vector2(hier.x, hier.z))
			if d <= WEIT + ZELLE * 0.5:
				neu.append([d, k])
	neu.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(JE_BILD, neu.size()):
		_fuelle(neu[i][1])


func _fuelle(k: Vector2i) -> void:
	var tris: Array = []
	var harte: Array = []
	for w in _wiese:
		var z: Dictionary = _wiese[w]
		if z.has(k):
			tris.append_array(z[k])
		var h: Dictionary = _hart[w]
		if h.has(k):
			harte.append_array(h[k])
	if tris.is_empty():
		_zellen[k] = null          # keine Wiese: merken, nicht wieder pruefen
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var lagen: Array[Transform3D] = []
	var farben: Array[Color] = []
	var n := int(ZELLE * ZELLE * DICHTE)
	var x0 := k.x * ZELLE
	var z0 := k.y * ZELLE
	const Hof := preload("res://scripts/frieda_weber.gd")
	var am_hof := Hof.HOFBEREICH.intersects(Rect2(x0,z0,ZELLE,ZELLE))
	# 60-m-Mähfelder enthalten exakt fünf unserer 12-m-Zellen.
	var maehfaktor := 0.75 + 0.5 * _wiesenhoehe(Vector2(x0+ZELLE*0.5,z0+ZELLE*0.5))
	for i in n:
		var p := Vector2(x0 + rng.randf() * ZELLE, z0 + rng.randf() * ZELLE)
		if am_hof and Hof.in_der_fahrgasse(p):
			continue
		var treffer = _hoehe(tris, p)
		if treffer == null:
			continue
		var y: float = treffer[0]
		# Unter Strasse, Platz oder Weg (die etwas hoeher liegen) waechst nichts.
		var hart = _hoehe(harte, p)
		if hart != null and float(hart[0]) > y - 0.3:
			continue
		var hoch := rng.randf_range(0.55, 1.25) * maehfaktor
		var breit := rng.randf_range(0.8, 1.3)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(breit, hoch, breit))
		lagen.append(Transform3D(b, Vector3(p.x, y - 0.02, p.y)))
		var f: Vector3 = treffer[1]
		farben.append(Color(f.x, f.y, f.z, 0.0))
	if lagen.is_empty():
		_zellen[k] = null
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _netz
	mm.instance_count = lagen.size()
	for i in lagen.size():
		mm.set_instance_transform(i, lagen[i])
		mm.set_instance_custom_data(i, farben[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_zellen[k] = mi
	bueschel_zahl += lagen.size()


## Hoehe und Grundfarbe der Flaeche bei p (x, z), oder null.
static func _hoehe(tris: Array, p: Vector2, fahrbahn_y := NAN):
	for t: Array in tris:
		if is_finite(fahrbahn_y) and not t[4]:
			continue
		var rel: Vector2 = p - t[0]
		var b := rel.dot(t[1])
		var c := rel.dot(t[2])
		if b < 0.0 or c < 0.0 or b+c > 1.0:
			continue
		var h: Vector3 = t[5]
		var y := h.x + b*h.y + c*h.z
		if is_finite(fahrbahn_y) and absf(y - fahrbahn_y) > 0.50:
			continue
		return [y, t[3]]
	return null


## Ausschließlich Asphalt in der Höhe des vorgeschlagenen Standorts zählt.
## So bleiben Grünflächen unter einer Brücke oder über einem Tunnel frei nutzbar.
static func auf_fahrbahn(wurzel: Node3D, boden: Vector3) -> bool:
	var zelle := Vector2i(floori(boden.x / ZELLE), floori(boden.z / ZELLE))
	var raster: Dictionary = wurzel.get_meta("harte_bodenflaechen", {})
	var tris: Array = raster.get(zelle, [])
	return _hoehe(tris, Vector2(boden.x, boden.z), boden.y) != null


## Gemaeht oder hoch gewachsen: grosse Flecken, wie die Maehfelder im Rasenshader.
func _wiesenhoehe(p: Vector2) -> float:
	var f := Vector2i(floori(p.x / 60.0), floori(p.y / 60.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(f) + 77
	return 0.2 if rng.randf() > 0.45 else 1.0


## Ein Bueschel: zehn Halme, schmal zulaufend, nach aussen gebogen. Vertexfarbe r: 0 unten,
## 1 an der Spitze (fuer Farbverlauf und Wind im Shader). Hoehe um 0,18 m.
func _baue_bueschel(fern := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for i in 16:
		var w := rng.randf() * TAU
		var r := rng.randf() * 0.14
		var fuss := Vector3(cos(w) * r, 0, sin(w) * r)
		var richtung := Vector3(cos(w), 0, sin(w))
		var quer := Vector3(-sin(w + 0.4), 0, cos(w + 0.4))
		var h := rng.randf_range(0.07, 0.17)
		var neig := rng.randf_range(0.15, 0.55)
		var breite := rng.randf_range(0.008, 0.014)
		if fern:
			var spitze := fuss + Vector3.UP * h + richtung * neig * h
			_dreieck(st, fuss - quer * breite, fuss + quer * breite, spitze,
					0.0, 0.0, 1.0, quer.cross(Vector3.UP).normalized())
			continue
		var punkte: Array[Vector3] = []
		var t_werte := [0.0, 0.45, 0.8, 1.0]
		for t: float in t_werte:
			var bogen := richtung * neig * h * t * t
			punkte.append(fuss + Vector3(0, h * t, 0) + bogen)
		var links: Array[Vector3] = []
		var rechts: Array[Vector3] = []
		for j in 3:
			var b: float = breite * (1.0 - float(t_werte[j]) * 0.85)
			links.append(punkte[j] - quer * b)
			rechts.append(punkte[j] + quer * b)
		var nrm := quer.cross(Vector3.UP).normalized()
		for j in 2:
			_dreieck(st, links[j], rechts[j], links[j + 1], t_werte[j], t_werte[j], t_werte[j + 1], nrm)
			_dreieck(st, rechts[j], rechts[j + 1], links[j + 1], t_werte[j], t_werte[j + 1], t_werte[j + 1], nrm)
		_dreieck(st, links[2], rechts[2], punkte[3], t_werte[2], t_werte[2], 1.0, nrm)
	return st.commit()


func _dreieck(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ta: float, tb: float, tc: float, n: Vector3) -> void:
	for p in [[a, ta], [b, tb], [c, tc]]:
		st.set_color(Color(p[1], 0, 0))
		st.set_normal(n)
		st.add_vertex(p[0])
