class_name Einschuss
extends RefCounted
## Treffer an Fahrzeugen: ein Einschussloch (dunkler Kern, blank gerissener Blechkrater,
## abgeplatzter Lack ringsum) als Decal am Wagen, dazu ein Funkenregen. Die Loecher fahren
## mit und bleiben; je Fahrzeug hoechstens MAX, die aeltesten gehen zuerst.
## rauch(): ein zerschossener Wagen qualmt aus dem Motorraum.
## Funken und Qualm kommen aus Effekseer (effekte.gd), die Partikel hier sind der Ersatz ohne die Erweiterung.

const MAX := 36
const Effekte := preload("res://scripts/effekte.gd")
const Klaenge := preload("res://scripts/klaenge.gd")
static var _textur: ImageTexture
static var _funken_mat: StandardMaterial3D
static var _rauch_mat: StandardMaterial3D


static func setze(ziel: Node3D, ort: Vector3, normale: Vector3) -> void:
	var d := Decal.new()
	var g := randf_range(0.06, 0.10)
	# Tief genug projizieren: der Treffer liegt auf der Kollisionsbox, die Karosserie
	# sitzt bis zu 25 cm dahinter.
	d.size = Vector3(g, 0.6, g)
	d.texture_albedo = _hole_textur()
	d.cull_mask = 1
	d.normal_fade = 0.3
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	ziel.add_child(d)
	var hoch := normale.normalized()
	var quer := Vector3.RIGHT if absf(hoch.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := hoch.cross(quer).normalized()
	var z := x.cross(hoch).normalized()
	d.global_transform = Transform3D(Basis(x, hoch, z), ort + hoch * 0.01)
	d.rotate(hoch, randf() * TAU)
	d.add_to_group("einschuss_%d" % ziel.get_instance_id())
	var alle := ziel.get_tree().get_nodes_in_group("einschuss_%d" % ziel.get_instance_id())
	if alle.size() > MAX:
		alle[0].queue_free()
	_funken(ziel, ort, hoch)


static func _funken(ziel: Node3D, ort: Vector3, hoch: Vector3) -> void:
	var blech := ziel is RigidBody3D or ziel is AnimatableBody3D
	Klaenge.spiele(ziel.get_tree(),"Treffer_Blech" if blech else "Treffer_Stein",ort,-2.0 if blech else -4.0,7.0,110.0,0.09,5)
	if not blech and randf() < 0.13: Klaenge.spiele(ziel.get_tree(),"Querschlaeger",ort,-7.0,7.0,90.0,0.12,1)
	if Effekte.treffer(ziel, ort, hoch): return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 14
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.direction = hoch
	p.spread = 55.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.012
	p.scale_amount_max = 0.03
	var m := QuadMesh.new()
	m.size = Vector2(1, 1)
	if _funken_mat == null:
		_funken_mat = StandardMaterial3D.new()
		_funken_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_funken_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_funken_mat.albedo_color = Color(1.0, 0.75, 0.35)
		_funken_mat.emission_enabled = true
		_funken_mat.emission = Color(1.0, 0.6, 0.2)
		_funken_mat.emission_energy_multiplier = 4.0
	m.material = _funken_mat
	p.mesh = m
	ziel.get_tree().current_scene.add_child(p)
	p.global_position = ort
	p.emitting = true
	ziel.get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Qualm aus dem Motorraum (vorn ist +X im Wagenmodell der KI, -Z beim Spielerauto).
static func rauch(wagen: Node3D, vorn: Vector3) -> void:
	if wagen.has_node("Qualm"):
		return
	if Effekte.haenge(wagen, "Qualm", "qualm", vorn * 1.5 + Vector3(0, 0.75, 0), true) != null:
		return
	var p := CPUParticles3D.new()
	p.name = "Qualm"
	p.amount = 40
	p.lifetime = 3.5
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0.3, 0.5, 0.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	var kurve := Curve.new()
	kurve.add_point(Vector2(0, 0.4))
	kurve.add_point(Vector2(1, 1.8))
	p.scale_amount_curve = kurve
	var farben := Gradient.new()
	farben.set_color(0, Color(0.30, 0.30, 0.31, 0.55))
	farben.set_color(1, Color(0.62, 0.62, 0.64, 0.0))
	p.color_ramp = farben
	var m := QuadMesh.new()
	if _rauch_mat == null:
		_rauch_mat = StandardMaterial3D.new()
		_rauch_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_rauch_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_rauch_mat.vertex_color_use_as_albedo = true
		_rauch_mat.albedo_texture = _wolke()
		_rauch_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = _rauch_mat
	p.mesh = m
	wagen.add_child(p)
	p.position = vorn * 1.5 + Vector3(0, 1.0, 0)


static func _wolke() -> ImageTexture:
	var bild := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var r := FastNoiseLite.new()
	r.frequency = 0.07
	for y in 64:
		for x in 64:
			var d := Vector2(x - 32, y - 32).length() / 32.0
			var a := clampf((1.0 - d) * (0.6 + 0.5 * r.get_noise_2d(x, y)), 0.0, 1.0)
			bild.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(bild)


## Das Loch: dunkler Kern, gezackter Kraterrand aus blankem Blech, abgeplatzter Lack (grauer
## Grundierungsring), feine Risse. Alles gerechnet, 64 x 64.
static func _hole_textur() -> ImageTexture:
	if _textur != null:
		return _textur
	const G := 64
	var bild := Image.create(G, G, true, Image.FORMAT_RGBA8)
	var r := FastNoiseLite.new()
	r.frequency = 0.25
	for y in G:
		for x in G:
			var v := Vector2(x - G / 2.0, y - G / 2.0) / (G / 2.0)
			var d := v.length()
			var w := atan2(v.y, v.x)
			var zacken := 0.06 * r.get_noise_2d(cos(w) * 40.0, sin(w) * 40.0)
			var c := Color(0, 0, 0, 0)
			if d < 0.22 + zacken:
				c = Color(0.02, 0.02, 0.02, 1.0)                          # Loch
			elif d < 0.36 + zacken:
				var blech := 0.55 + 0.35 * (1.0 - (d - 0.22) / 0.14)
				c = Color(blech, blech * 0.98, blech * 0.95, 1.0)         # blankes Blech
			elif d < 0.62 + zacken * 2.0:
				var t := (d - 0.36) / 0.26
				c = Color(0.45, 0.46, 0.46, 0.9 * (1.0 - t * 0.6))        # Grundierung
			# Feine Risse im Lack
			var riss := absf(sin(w * 7.0 + r.get_noise_2d(x, y) * 3.0))
			if d > 0.3 and d < 0.95 and riss < 0.04:
				c = Color(0.08, 0.08, 0.08, 0.7 * (1.0 - d))
			bild.set_pixel(x, y, c)
	bild.generate_mipmaps()
	_textur = ImageTexture.create_from_image(bild)
	return _textur
