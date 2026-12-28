extends Node3D
## Gemeinsame, kurzlebige Requisiten. Nur fliegende Teile fragen die Welt
## ab. Es entstehen keine Starrkörper, an denen die Figur hängen bleibt.
const MAXIMUM := 48
const DAUER := 9.0
const SCHWERKRAFT := Vector3.DOWN * 9.81
const SEGMENTE := 14
var teile: Array[Dictionary] = []
var anzahl := 0
var kontakte := 0
var klang := preload("res://scripts/huelsenklang.gd").new()
var _bilder: Dictionary = {}
var _zufall := RandomNumberGenerator.new()
var _strahl := PhysicsRayQueryParameters3D.new()
var _wasser
var _schatten: MultiMesh

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_child(klang)
	_schatten = _bodenschatten()
	_strahl.collision_mask = 1 | Verkehr.PARK_EBENE
	set_physics_process(false)


func auswurf(art: int, ort: Vector3, blick: Vector3, halter: Node3D) -> void:
	if art == Waffe.Art.RAKETENWERFER:
		return
	if halter is Spieler:
		_wasser = halter.wasser
		_strahl.exclude = [halter.get_rid()]
	var quer := blick.cross(Vector3.UP)
	quer = quer.normalized() if quer.length_squared() > 0.001 else Vector3.RIGHT
	var rot := art == Waffe.Art.SCHROTFLINTE
	var gross := art in [Waffe.Art.PRAEZISION, Waffe.Art.KARABINER]
	var kurz := art == Waffe.Art.REVOLVER
	var typ := 2 if rot else (1 if gross else 0)
	if not _bilder.has(typ):
		_bilder[typ] = _vorrat(typ)
	var bewegung := quer * _zufall.randf_range(1.45, 2.45) + Vector3.UP * _zufall.randf_range(1.48, 2.39)
	bewegung += blick * _zufall.randf_range(-0.74, 0.14)
	if kurz:
		bewegung = quer * _zufall.randf_range(0.35, 1.35) + blick * _zufall.randf_range(-0.55, 0.49)
	if halter is CharacterBody3D:
		bewegung += halter.velocity
	var spin := (blick + Vector3.UP * _zufall.randf_range(-0.85, 0.85) + quer * 0.4).normalized()
	var basis := Basis(quer, _zufall.randf_range(-1.6, 1.6))
	if teile.size() == MAXIMUM:
		teile.pop_front()
	teile.append({"art":art, "typ":typ, "start":ort, "ort":ort, "basis":basis, "v":bewegung,
		"spin":spin, "tempo":_zufall.randf_range(12.0, 29.0), "alter":0.0, "ruht":false,
		"weich":false, "normal":Vector3.UP, "kontakte":0, "radius":0.012 if rot else 0.0085})
	anzahl += 1
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	var raum := get_world_3d().direct_space_state
	var sichtbar := [0,0,0]
	var ruhend := 0
	for i in range(teile.size()-1, -1, -1):
		var h := teile[i]
		h.alter += dt
		if h.alter >= DAUER or (not h.ruht and not _flug(h, dt, raum)):
			teile.remove_at(i)
			continue
		var bild: MultiMesh = _bilder[h.typ]
		var basis: Basis = h.basis
		if h.alter > DAUER - 0.45:
			basis = basis.scaled(Vector3.ONE * maxf(0.001, (DAUER-h.alter)/0.45))
		bild.set_instance_transform(sichtbar[h.typ], Transform3D(basis, h.ort))
		sichtbar[h.typ] += 1
		if h.ruht and not h.weich:
			var schmal: float = h.radius * 4.1
			var lang := 0.058 if h.typ == 0 else 0.108
			var form := Basis(basis.z * schmal, basis.x, basis.y * lang)
			_schatten.set_instance_transform(ruhend, Transform3D(form, h.ort - h.normal * (h.radius - 0.0007)))
			ruhend += 1
	if _schatten.visible_instance_count != ruhend:
		_schatten.visible_instance_count = ruhend
	for typ in _bilder:
		var bild: MultiMesh = _bilder[typ]
		if bild.visible_instance_count != sichtbar[typ]:
			bild.visible_instance_count = sichtbar[typ]
	if teile.is_empty():
		set_physics_process(false)


func _flug(h: Dictionary, dt: float, raum: PhysicsDirectSpaceState3D) -> bool:
	var v: Vector3 = h.v + SCHWERKRAFT * dt
	var ziel: Vector3 = h.ort + (v + h.v) * (0.5 * dt)
	h.basis = h.basis.rotated(h.spin, h.tempo * dt)
	_strahl.from = h.ort
	_strahl.to = ziel + v.normalized() * h.radius
	var hit := raum.intersect_ray(_strahl)
	# Die Wasserhaut hat keine starre Kollision. Nur auf dem Weg nach
	# unten prüfen, damit auch unter Brücken kein Metall in der Luft bleibt.
	var ende: Vector3 = ziel if hit.is_empty() else hit.position
	if v.y < 0 and _wasser != null and ende.y <= _wasser.pegel(ende):
		return false
	if hit.is_empty():
		h.ort = ziel
		h.v = v
		return h.alter < 4.0
	var n: Vector3 = hit.normal
	var ort: Vector3 = hit.position
	h.ort = ort + n * (h.radius + 0.001)
	h.normal = n
	h.kontakte += 1
	kontakte += 1
	var kraft := maxf(-v.dot(n), 0.0)
	h.weich = n.y > 0.6 and _wiese(ort, hit.collider)
	if kraft > 0.52 and h.kontakte <= 3:
		klang.klirr(ort, minf(kraft * 0.22, 1.0), h.weich, h.typ > 0)
	if n.y > 0.55 and (h.weich or kraft < 1.05 or h.kontakte >= 4):
		var achse: Vector3 = h.basis.y.slide(n)
		if achse.length_squared() < 0.001:
			achse = Vector3.RIGHT.slide(n)
		achse = achse.normalized()
		h.basis = Basis(n, achse, n.cross(achse))
		h.ruht = true
		h.v = Vector3.ZERO
	else:
		h.v = v.slide(n) * 0.56 + n * kraft * (0.31 if h.typ == 2 else 0.42)
		h.tempo *= -0.61
	return true


func _wiese(ort: Vector3, boden: Node) -> bool:
	var sektor := boden.get_parent()
	if not sektor.has_meta(&"wiesenraster"):
		return false
	var p := Vector2(ort.x, ort.z)
	var feld := Vector2i((p / Gras.ZELLE).floor())
	var wiese = Gras._hoehe(sektor.get_meta(&"wiesenraster").get(feld, []), p)
	if wiese == null or absf(wiese[0]-ort.y) > 0.09:
		return false
	var hart = Gras._hoehe(sektor.get_meta(&"harte_bodenflaechen", {}).get(feld, []), p)
	if hart != null and absf(hart[0]-ort.y) < 0.16:
		return false
	var welt = get_tree().current_scene
	return not ("gras" in welt and welt.gras._gemalt_hart(p))


## Vierzehn Segmente tragen Rand, schmale Rille, Wand und dunkle Innenseite.
## Ein gemeinsamer Zeichenaufruf je Form, selbst wenn eine ganze Serie fällt.
func _vorrat(typ: int) -> MultiMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.012 if typ == 2 else 0.0085
	var l := [0.018, 0.038, 0.035][typ] as float
	var profil := [Vector2(0,-1),Vector2(0.95,-1),Vector2(1,-0.96),Vector2(1,-0.89),
		Vector2(0.79,-0.86),Vector2(0.79,-0.80),Vector2(0.95,-0.77),Vector2(0.95,-0.48),
		Vector2(0.90,0.65),Vector2(0.65 if typ == 1 else 0.90,0.79),
		Vector2(0.65 if typ == 1 else 0.90,1),Vector2(0.52 if typ == 1 else 0.77,1),
		Vector2(0.52 if typ == 1 else 0.77,0.68),Vector2(0,0.65)]
	var farben := ["bb7727","ffe196","d7a348","835820","805323","f0c77b","d89d39",
		"e4b458","f7ce75","dba749","ffe8a5","654321","211406"]
	for j in profil.size() - 1:
		var farbe := Color(farben[j])
		if typ == 2 and j in [7,8,9]:
			farbe = Color("ac3025")
		st.set_color(farbe)
		var delta: Vector2 = profil[j+1] - profil[j]
		var folge := [0,3,2] if j == 0 else ([0,1,3] if j == profil.size()-2 else [0,1,3,0,3,2])
		for i in SEGMENTE:
			for index: int in folge:
				var winkel := TAU * float(i + index % 2) / SEGMENTE
				var p: Vector2 = profil[j + (index >> 1)]
				st.set_normal(Vector3(cos(winkel)*l*delta.y, -r*delta.x, sin(winkel)*l*delta.y).normalized())
				st.add_vertex(Vector3(cos(winkel)*r*p.x, l*p.y, sin(winkel)*r*p.x))
	var gold := StandardMaterial3D.new()
	gold.vertex_color_use_as_albedo = true
	gold.metallic = 0.62 if typ != 2 else 0.28
	gold.roughness = 0.29
	st.set_material(gold)
	var gruppe := MultiMesh.new()
	gruppe.transform_format = MultiMesh.TRANSFORM_3D
	gruppe.mesh = st.commit()
	gruppe.instance_count = MAXIMUM
	gruppe.visible_instance_count = 0
	var bild := MultiMeshInstance3D.new()
	bild.multimesh = gruppe
	add_child(bild)
	return gruppe


## Kleiner Kontaktfleck direkt unter ruhenden Teilen. Er folgt der gemessenen
## Bodenneigung. Der Stadtschatten allein löst diese Größe nicht mehr auf.
func _bodenschatten() -> MultiMesh:
	var verlauf := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var abstand := (Vector2(x,y) - Vector2(15.5,15.5)) / 15.5
			verlauf.set_pixel(x,y,Color(0.06,0.04,0.02,0.68*(1.0-smoothstep(0.05,1.0,abstand.length()))))
	var stoff := StandardMaterial3D.new()
	stoff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stoff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stoff.albedo_texture = ImageTexture.create_from_image(verlauf)
	var flaeche := PlaneMesh.new()
	flaeche.size = Vector2.ONE
	flaeche.material = stoff
	var gruppe := MultiMesh.new()
	gruppe.transform_format = MultiMesh.TRANSFORM_3D
	gruppe.mesh = flaeche
	gruppe.instance_count = MAXIMUM
	gruppe.visible_instance_count = 0
	var bild := MultiMeshInstance3D.new()
	bild.multimesh = gruppe
	bild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bild)
	return gruppe
