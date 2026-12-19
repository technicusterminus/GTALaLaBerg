class_name Strassendunst
extends Node3D
## Luft, die man sieht: Dunst mit Lichtstrahlen zwischen den Haeusern, schwebender Staub im
## Gegenlicht und Fahnen hinter fahrenden Wagen (trocken Staub, bei Naesse Gischt).
##
## Mittags an klaren Tagen bleibt die Stadt klar; dicht wird die Luft morgens, abends, bei
## Regen und nachts um die Laternen. Das Wetter (wetter.gd) liefert Tageszeit und Naesse.
## Dazu die Farbstimmung des Bildes: warmes Sonnenlicht, olivgruenes Laub, erdiges Ziegelrot.
## Kommandozeile: --ohnedunst schaltet alles ab (Vergleichsbilder, Messungen).

const REICHWEITE := 110.0       ## so weit reicht der raeumliche Dunst (m), dahinter der einfache
const FAHNEN_WEIT := 55.0       ## nur Wagen in diesem Umkreis ziehen eine Fahne
const FAHNEN_MAX := 7
const FAHNEN_TAKT := 0.08

var wetter: Wetter
var spieler: CharacterBody3D
var _staub: GPUParticles3D
var _staub_mat: ShaderMaterial
var _fahnen: GPUParticles3D
var _takt := 0.0
var _fahnen_takt := 0.0
var _suche := 0.0
var _wagen: Array[Node3D] = []
var _spur := {}                 ## letzter Ort je Wagen (Instanznummer)
var _fahnen_mat: ShaderMaterial
var _zufall := RandomNumberGenerator.new()


func richte_ein(w: Wetter) -> void:
	wetter = w
	name = "Strassendunst"
	if DisplayServer.get_name() == "headless" or "--ohnedunst" in OS.get_cmdline_user_args():
		set_process(false)
		return
	_zufall.seed = 4711
	var env := wetter.env
	env.volumetric_fog_length = REICHWEITE
	env.volumetric_fog_detail_spread = 1.8
	env.volumetric_fog_anisotropy = 0.42
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.adjustment_color_correction = _filmfarben()
	_baue_staub()
	_baue_fahnen()
	_stelle()


func _process(delta: float) -> void:
	var kam := get_viewport().get_camera_3d()
	if kam == null:
		return
	# Der Staub haengt in der Luft, das Feld folgt der Kamera nur in Spruengen.
	_staub.global_position = (kam.global_position / 4.0).round() * 4.0
	_fahnen.global_position = kam.global_position
	_takt += delta
	if _takt >= 0.25:
		_takt = 0.0
		_stelle()
	_suche -= delta
	if _suche <= 0.0:
		_suche = 0.4
		_suche_wagen(kam.global_position)
	_fahnen_takt += delta
	if _fahnen_takt >= FAHNEN_TAKT:
		_fahnen_takt = 0.0
		for w in _wagen:
			if is_instance_valid(w):
				_fahne(w)
		_schritte()


## Wer rennt, wirbelt Staub auf (nur trocken, nicht im Wagen).
func _schritte() -> void:
	if spieler == null or not spieler.is_visible_in_tree() or wetter.naesse > 0.2:
		return
	var v := spieler.velocity
	if not spieler.is_on_floor() or Vector2(v.x, v.z).length() < 3.2 or _zufall.randf() > 0.45:
		return
	var seite := Vector3(_zufall.randf_range(-0.16, 0.16), 0.05, _zufall.randf_range(-0.16, 0.16))
	_wolke(spieler.global_position + seite - v.normalized() * 0.2, v * 0.12 + Vector3(0, 0.3, 0))


## Farbtafel nach dem Tonemapping: Lichter cremig statt weiss, Laub oliv, Ziegel und Himmel
## weniger bunt, Schatten eine Spur kuehler und offen.
static func _filmfarben() -> ImageTexture3D:
	const N := 24
	var ebenen: Array[Image] = []
	for b in N:
		var bild := Image.create(N, N, false, Image.FORMAT_RGB8)
		for g in N:
			for r in N:
				var c := Vector3(r, g, b) / float(N - 1)
				var gruen := maxf(0.0, c.y - maxf(c.x, c.z))
				c += Vector3(0.50, -0.16, -0.06) * gruen
				var rot := maxf(0.0, c.x - maxf(c.y, c.z))
				# Ziegel: dunkler und erdig statt lachsfarben.
				c = (c + Vector3(-0.06, 0.02, 0.0) * rot) * (1.0 - 0.62 * rot)
				var blau := maxf(0.0, c.z - maxf(c.x, c.y))
				c += Vector3(0.10, 0.03, -0.07) * blau
				var hell := c.dot(Vector3(0.30, 0.59, 0.11))
				c = c * Vector3.ONE.lerp(Vector3(1.025, 1.0, 0.945), smoothstep(0.25, 0.85, hell))
				c += Vector3(-0.006, 0.0, 0.010) * smoothstep(0.0, 0.10, hell) * (1.0 - smoothstep(0.10, 0.35, hell))
				bild.set_pixel(r, g, Color(clampf(c.x, 0, 1), clampf(c.y, 0, 1), clampf(c.z, 0, 1)))
		ebenen.append(bild)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, N, N, N, false, ebenen)
	return t


func _stelle() -> void:
	var hoehe: float = wetter.sonnenstand()[1]
	var tag := smoothstep(-6.0, 8.0, hoehe)
	var gold := smoothstep(28.0, 6.0, hoehe) * smoothstep(-5.0, 1.0, hoehe)
	var grau := clampf(wetter.regen * 1.2 + wetter.wolkenfeld * 0.28, 0.0, 1.0)
	var nacht := 1.0 - tag
	# Nach dem Regen dampft die Stadt noch eine Weile.
	var dampf := wetter.naesse * (1.0 - wetter.regen)
	var dichte := 0.0011 * tag + 0.0030 * gold * (1.0 - 0.5 * grau) + 0.0070 * wetter.regen \
			+ 0.0025 * dampf + 0.0050 * nacht
	var env := wetter.env
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = dichte
	env.volumetric_fog_albedo = Color(0.93, 0.95, 1.0).lerp(Color(1.0, 0.90, 0.77), gold * (1.0 - grau))
	# Tagsueber fuellt der Himmel die Schatten im Dunst, nachts leuchten nur die Lampen.
	env.volumetric_fog_ambient_inject = lerpf(0.02, 0.45, tag)
	wetter.sonne.light_volumetric_fog_energy = lerpf(0.25, 1.0, tag)
	var trocken := 1.0 - smoothstep(0.05, 0.35, maxf(wetter.naesse, wetter.regen))
	# Trocken heller Strassenstaub, nass graue Gischt.
	var farbe := Color(0.42, 0.39, 0.34, 0.10).lerp(Color(0.50, 0.53, 0.57, 0.13), 1.0 - trocken)
	_fahnen_mat.set_shader_parameter("farbe", farbe)
	_staub.emitting = trocken > 0.05
	_staub_mat.set_shader_parameter("menge", trocken * lerpf(0.25, 1.0, tag) * lerpf(0.65, 1.0, gold))


func _suche_wagen(ort: Vector3) -> void:
	var liste: Array = []
	for gruppe: String in ["auto", "verkehrsauto"]:
		for w: Node3D in get_tree().get_nodes_in_group(gruppe):
			var d := w.global_position.distance_squared_to(ort)
			if d < FAHNEN_WEIT * FAHNEN_WEIT and w.is_visible_in_tree() and float(w.get("tempo_ms")) > 4.0:
				liste.append([d, w])
	liste.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_wagen.clear()
	var alt := _spur
	_spur = {}
	for e: Array in liste.slice(0, FAHNEN_MAX):
		_wagen.append(e[1])
		var nr: int = e[1].get_instance_id()
		if alt.has(nr):
			_spur[nr] = alt[nr]


## Schwaden entlang der gefahrenen Strecke, abwechselnd hinter beiden Hinterraedern.
func _fahne(w: Node3D) -> void:
	var tempo := float(w.get("tempo_ms"))
	var jetzt := w.global_position
	var zuvor: Vector3 = _spur.get(w.get_instance_id(), jetzt)
	_spur[w.get_instance_id()] = jetzt
	var strecke := zuvor.distance_to(jetzt)
	if tempo < 4.0 or strecke < 0.05 or strecke > 12.0:
		return
	var basis_w := w.global_basis.orthonormalized()
	# Das Spielerauto faehrt nach -Z, die KI-Wagen nach +X.
	var vorn := basis_w.x if w is Verkehrsauto else -basis_w.z
	var quer := vorn.cross(Vector3.UP).normalized()
	var stark := smoothstep(4.0, 17.0, tempo)
	var nass := smoothstep(0.25, 0.7, wetter.naesse)
	for k in clampi(ceili(strecke / 0.45), 1, 8):
		if _zufall.randf() > stark:
			continue
		var ort := zuvor.lerp(jetzt, _zufall.randf()) - vorn * 1.7 \
				+ quer * (0.72 if _zufall.randf() < 0.5 else -0.72) * _zufall.randf_range(0.6, 1.1)
		ort.y += 0.15 if w is Verkehrsauto else -0.10
		var v := vorn * tempo * lerpf(0.12, 0.26, nass) + quer * _zufall.randf_range(-0.6, 0.6) \
				+ Vector3(0, _zufall.randf_range(0.2, 0.7) + nass * 0.9, 0)
		_wolke(ort, v)


func _wolke(ort: Vector3, v: Vector3) -> void:
	# Farbe und Deckkraft stehen im Material: ParticleProcessMaterial ueberschreibt sie je Teilchen.
	_fahnen.emit_particle(Transform3D(Basis(), ort), v, Color(), Color(),
			GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY)


func _baue_staub() -> void:
	_staub = GPUParticles3D.new()
	_staub.name = "Schwebstaub"
	_staub.amount = 420
	_staub.lifetime = 9.0
	_staub.preprocess = 9.0
	_staub.local_coords = false
	_staub.visibility_aabb = AABB(Vector3(-20, -10, -20), Vector3(40, 20, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(13, 4.5, 13)
	pm.direction = Vector3(1, 0.15, 0.4)
	pm.spread = 60.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.35
	pm.gravity = Vector3(0.015, -0.006, 0.01)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.35
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.07
	pm.scale_min = 0.35
	pm.scale_max = 1.0
	pm.color_ramp = _verlauf([0.0, 0.2, 0.8, 1.0], [0.0, 1.0, 1.0, 0.0])
	_staub.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.016, 0.016)
	_staub_mat = ShaderMaterial.new()
	_staub_mat.shader = preload("res://shader/schwebstaub.gdshader")
	q.material = _staub_mat
	_staub.draw_pass_1 = q
	_staub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_staub)


func _baue_fahnen() -> void:
	_fahnen = GPUParticles3D.new()
	_fahnen.name = "Fahnen"
	_fahnen.amount = 640
	_fahnen.lifetime = 2.4
	_fahnen.emitting = false
	_fahnen.local_coords = false
	_fahnen.visibility_aabb = AABB(Vector3(-70, -30, -70), Vector3(140, 60, 140))
	var pm := ParticleProcessMaterial.new()
	pm.gravity = Vector3(0.25, 0.10, 0.12)
	pm.damping_min = 1.6
	pm.damping_max = 2.6
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.scale_min = 0.8
	pm.scale_max = 1.5
	var kurve := Curve.new()
	kurve.max_value = 3.0
	kurve.add_point(Vector2(0.0, 0.35))
	kurve.add_point(Vector2(0.35, 1.5))
	kurve.add_point(Vector2(1.0, 2.8))
	var kt := CurveTexture.new()
	kt.curve = kurve
	pm.scale_curve = kt
	pm.color_ramp = _verlauf([0.0, 0.10, 0.40, 1.0], [0.0, 1.0, 0.45, 0.0])
	_fahnen.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.75)
	_fahnen_mat = ShaderMaterial.new()
	_fahnen_mat.shader = preload("res://shader/staubfahne.gdshader")
	q.material = _fahnen_mat
	_fahnen.draw_pass_1 = q
	_fahnen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fahnen)


static func _verlauf(orte: Array, deckung: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(orte)
	var farben := PackedColorArray()
	for a: float in deckung:
		farben.append(Color(1, 1, 1, a))
	g.colors = farben
	var t := GradientTexture1D.new()
	t.gradient = g
	return t
