extends RefCounted
## Flussbett unter dem Lech und den anderen Gewaessern: Unter der Wasserflaeche lag bisher
## nichts, wer hineinschaute, sah ins Leere. Unter jede Wasserflaeche kommt ein Kiesgrund,
## am Ufer 0,6 m tief, zur Mitte hin bis 3 m; die Raender schliesst eine Uferwand.
## Aufgerufen von kamerafuehrung.gd, wenn ihre Weltsuche eine Wasserflaeche findet; gerechnet
## wird in einem Arbeitsfaden, damit das Bild nicht stockt.

const UFER := 0.6        ## Tiefe an der Uferlinie
const TIEFE := 3.0       ## groesste Tiefe
const GEFAELLE := 0.35   ## so schnell wird es vom Ufer weg tiefer (m je m)
const RECHENGRENZE := 3000000   ## Punkte mal Uferpunkte; darueber gleichmaessig tief

static var _stoff: StandardMaterial3D


static func ist_wasser(mi: MeshInstance3D) -> bool:
	if mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return false
	var m := mi.get_active_material(0)
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null \
			and (m as ShaderMaterial).shader.resource_path.ends_with("stadtwasser.gdshader")


## Im Hauptfaden: die Flaechen der Wasserflaeche holen.
static func daten(wasser: MeshInstance3D) -> Array:
	var flaechen := []
	for f in wasser.mesh.get_surface_count():
		flaechen.append(wasser.mesh.surface_get_arrays(f))
	return flaechen


## Im Hauptfaden: das fertige Netz unter die Wasserflaeche haengen.
static func setze(wasser: MeshInstance3D, netz: ArrayMesh) -> void:
	if netz == null or not is_instance_valid(wasser) or not wasser.is_inside_tree():
		return
	netz.surface_set_material(0, _material())
	var bett := MeshInstance3D.new()
	bett.name = "Flussbett"
	bett.mesh = netz
	bett.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bett.visibility_range_end = wasser.visibility_range_end
	wasser.add_child(bett)


## In einem Arbeitsfaden: Grund und Uferwand rechnen.
static func rechne(flaechen: Array) -> ArrayMesh:
	var punkte := PackedVector3Array()
	var dreiecke := PackedInt32Array()
	for felder in flaechen:
		var p: PackedVector3Array = felder[Mesh.ARRAY_VERTEX]
		var idx = felder[Mesh.ARRAY_INDEX]
		var basis := punkte.size()
		punkte.append_array(p)
		if idx == null or (idx as PackedInt32Array).is_empty():
			for i in p.size():
				dreiecke.append(basis + i)
		else:
			for i: int in idx:
				dreiecke.append(basis + i)
	if dreiecke.size() < 3:
		return null
	# Gleiche Punkte zusammenfassen, damit Kanten zwischen Dreiecken erkannt werden.
	var nummer := {}
	var eindeutig := PackedVector3Array()
	var zu := PackedInt32Array()
	zu.resize(punkte.size())
	for i in punkte.size():
		var schluessel := Vector3i((punkte[i] * 50.0).round())
		if not nummer.has(schluessel):
			nummer[schluessel] = eindeutig.size()
			eindeutig.append(punkte[i])
		zu[i] = nummer[schluessel]
	# Uferkanten gehoeren nur zu einem Dreieck.
	var kanten := {}
	for t in range(0, dreiecke.size() - 2, 3):
		for k in 3:
			var a := zu[dreiecke[t + k]]
			var b := zu[dreiecke[t + (k + 1) % 3]]
			var schluessel := Vector2i(mini(a, b), maxi(a, b))
			kanten[schluessel] = kanten.get(schluessel, 0) + 1
	var ufer := {}
	var uferkanten: Array[Vector2i] = []
	for kante: Vector2i in kanten:
		if kanten[kante] == 1:
			uferkanten.append(kante)
			ufer[kante.x] = true
			ufer[kante.y] = true
	# Tiefe je Punkt: vom naechsten Uferpunkt aus waechst sie.
	var tiefe := PackedFloat32Array()
	tiefe.resize(eindeutig.size())
	var uferpunkte := PackedVector2Array()
	for i: int in ufer:
		uferpunkte.append(Vector2(eindeutig[i].x, eindeutig[i].z))
	var genau := eindeutig.size() * uferpunkte.size() <= RECHENGRENZE
	for i in eindeutig.size():
		if ufer.has(i):
			tiefe[i] = UFER
			continue
		if not genau:
			tiefe[i] = TIEFE * 0.7
			continue
		var p := Vector2(eindeutig[i].x, eindeutig[i].z)
		var nah := INF
		for u in uferpunkte:
			nah = minf(nah, p.distance_squared_to(u))
		tiefe[i] = clampf(UFER + sqrt(nah) * GEFAELLE, UFER, TIEFE)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Der Grund: dieselben Dreiecke, abgesenkt.
	for t in range(0, dreiecke.size() - 2, 3):
		for k in 3:
			var i := zu[dreiecke[t + k]]
			st.set_normal(Vector3.UP)
			st.add_vertex(eindeutig[i] - Vector3(0, tiefe[i], 0))
	# Die Uferwand von der Wasserlinie bis zum Grund.
	for kante in uferkanten:
		var a := eindeutig[kante.x]
		var b := eindeutig[kante.y]
		var a2 := a - Vector3(0, tiefe[kante.x] + 0.05, 0)
		var b2 := b - Vector3(0, tiefe[kante.y] + 0.05, 0)
		var n := (b - a).cross(Vector3.UP).normalized()
		for v in [a, b, b2, a, b2, a2]:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()


## Kies mit Algenschimmer: zwei Rauschfelder, Weltkoordinaten von oben und von der Seite.
static func _material() -> StandardMaterial3D:
	if _stoff != null:
		return _stoff
	var kies := FastNoiseLite.new()
	kies.noise_type = FastNoiseLite.TYPE_CELLULAR
	kies.frequency = 0.09
	kies.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var bild := NoiseTexture2D.new()
	bild.width = 256
	bild.height = 256
	bild.seamless = true
	bild.noise = kies
	var farben := Gradient.new()
	farben.set_color(0, Color(0.10, 0.11, 0.08))
	farben.set_color(1, Color(0.36, 0.33, 0.26))
	farben.add_point(0.55, Color(0.21, 0.22, 0.15))
	bild.color_ramp = farben
	var relief := NoiseTexture2D.new()
	relief.width = 256
	relief.height = 256
	relief.seamless = true
	relief.as_normal_map = true
	relief.bump_strength = 6.0
	relief.noise = kies
	_stoff = StandardMaterial3D.new()
	_stoff.albedo_texture = bild
	_stoff.normal_enabled = true
	_stoff.normal_texture = relief
	_stoff.roughness = 0.95
	_stoff.uv1_triplanar = true
	_stoff.uv1_world_triplanar = true
	_stoff.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_stoff.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _stoff
