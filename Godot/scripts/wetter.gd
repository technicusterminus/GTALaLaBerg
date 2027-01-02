class_name Wetter
extends Node
## Tageszeit und Wetter fuer Landsberg am Lech.
##
## Die Sonne steht, wo sie Ende August in Landsberg steht (48 Grad Nord, Mittag um 13:20
## Sommerzeit): morgens im Osten, abends tief im Westen ueber dem Lech. Je tiefer, desto
## waermer und schwaecher das Licht, desto laenger die Schatten; nach Sonnenuntergang
## Daemmerung, dann Mondlicht, und in der Stadt gehen die Fenster an (Shader-Wert nacht).
## Regen zieht ab und zu auf: der Himmel wird grau, es rauscht, Strassen und Daecher werden
## nass und spiegeln (Shader-Wert naesse), danach trocknet alles langsam ab.
##
## Tasten: T eine Stunde weiter, N Regen an/aus.
## Kommandozeile: --zeit=19.5 (Uhrzeit, steht dann still), --regen, --nass=0.8

const BREITE := 48.05
const DEKLINATION := 9.0        ## Ende August
const MITTAG := 13.33           ## wahrer Mittag in Sommerzeit (10,9 Grad Ost)
const MOND := Vector3(0.35, 0.62, 0.45)

## Uhrzeit 0..24 und wie schnell sie laeuft: eine Spielminute je Sekunde, ein Tag in 24 min.
var stunde := 16.0
## Wie dunkel es ist (0 Tag .. 1 Nacht), fuer Laternen und Scheinwerfer.
static var nachtwert := 0.0
var minuten_je_sekunde := 1.0
var regen := 0.0                ## Regenstaerke jetzt 0..1
var naesse := 0.0               ## wie nass die Stadt ist 0..1
var _regen_ziel := 0.0
var _regen_uhr := 0.0           ## Spielstunden bis zur naechsten Wetteraenderung
var _zufall := RandomNumberGenerator.new()

var sonne: DirectionalLight3D
var env: Environment
var himmel: ShaderMaterial
const Strassenspiegel := preload("res://scripts/strassenspiegel.gd")
var strassenspiegel: Strassenspiegel
var _tropfen: GPUParticles3D
var _regenort := Vector3.INF
var _regenversatz := Vector3.ZERO
var _fensterregen := ShaderMaterial.new()
var _klang: AudioStreamPlayer
var _schatten := true
# Beim ersten SSR-Bild lädt Forward+ die erweiterten Shader für die ganze Szene.
# Das während des Stadtstarts erledigen, lange bevor die Kamera den Lech erreicht.
var _startbild := 0
var _lichttakt := 0.0
var _wolkenzeit := 0.0
var boee := 0.0
var wolkenfeld := 0.0


func richte_ein(s: DirectionalLight3D, e: Environment, h: ShaderMaterial) -> void:
	sonne = s
	env = e
	himmel = h
	_schatten = s.shadow_enabled
	if DisplayServer.get_name() != "headless":
		_startbild = Engine.get_frames_drawn()+2
		if _schatten and RenderingServer.get_current_rendering_method() == "forward_plus":
			strassenspiegel = Strassenspiegel.new()
			add_child(strassenspiegel)
	_zufall.seed = 20260801
	_regen_uhr = _zufall.randf_range(1.5, 4.0)
	var args := OS.get_cmdline_user_args()
	# Rauchtest und Fotos: feste Zeit, damit Bilder vergleichbar bleiben.
	if "--rauchtest" in args or "--foto" in args or "--fpsmessung" in args:
		minuten_je_sekunde = 0.0
	for a: String in args:
		if a.begins_with("--zeit="):
			stunde = fposmod(a.substr(7).to_float(), 24.0)
			minuten_je_sekunde = 0.0
		elif a == "--regen":
			regen = 1.0
			_regen_ziel = 1.0
			naesse = 1.0
		elif a.begins_with("--nass="):
			naesse = clampf(a.substr(7).to_float(), 0.0, 1.0)
	if minuten_je_sekunde == 0.0:
		_regen_uhr = INF
	_baue_regen()
	_stelle()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match (event as InputEventKey).physical_keycode:
		KEY_T:
			stunde = fposmod(stunde + 1.0, 24.0)
			_meldung("%02d:%02d Uhr" % [int(stunde), int(fmod(stunde, 1.0) * 60.0)])
		KEY_N:
			_regen_ziel = 0.0 if _regen_ziel > 0.5 else 1.0
			_meldung("Regen zieht auf" if _regen_ziel > 0.5 else "Regen hoert auf")


func _meldung(text: String) -> void:
	for h in get_tree().get_nodes_in_group("hud"):
		if h.has_method("zeige_rueckmeldung"):
			h.zeige_rueckmeldung(text)
			return


func _process(delta: float) -> void:
	var spielstunden := delta * minuten_je_sekunde / 60.0
	stunde = fposmod(stunde + spielstunden, 24.0)
	# Wetter: alle paar Spielstunden eine Aenderung; Regen dauert ein bis zweieinhalb Stunden.
	_regen_uhr -= spielstunden
	if _regen_uhr <= 0.0:
		if _regen_ziel > 0.5:
			_regen_ziel = 0.0
			_regen_uhr = _zufall.randf_range(3.0, 9.0)
		else:
			_regen_ziel = _zufall.randf_range(0.5, 1.0)
			_regen_uhr = _zufall.randf_range(1.0, 2.5)
	regen = move_toward(regen, _regen_ziel, delta * 0.06)
	# Regenstaerke und Uhr fuer die Tropfenringe in Pfuetzen (naesse.gdshaderinc), jedes Bild.
	RenderingServer.global_shader_parameter_set("regenring",
			Vector2(regen, fmod(Time.get_ticks_msec() * 0.001, 1000.0)))
	# Nass wird es schnell (eine knappe Minute), trocken langsam (gut vier Minuten).
	if regen > 0.05:
		naesse = minf(1.0, naesse + delta * 0.02 * regen)
	else:
		naesse = maxf(0.0, naesse - delta * 0.004)
	# Der Wind frischt vor dem Regen auf. Auch trockene Wolkenfelder
	# ziehen langsam durch, bei festen Fotouhrzeiten bleibt das Licht stabil.
	if minuten_je_sekunde>0.0:
		boee = 0.5+0.31*sin(_wolkenzeit*0.22)+0.19*sin(_wolkenzeit*0.49)
		wolkenfeld = smoothstep(0.08,0.94,0.65*sin(_wolkenzeit*0.049)+0.35*sin(_wolkenzeit*0.083))
	_wolkenzeit += delta*(1.0+boee*0.35+maxf(_regen_ziel,regen)*0.55)
	_lichttakt += delta
	# Schatten, Umgebungslicht und Reflexionshimmel ändern sich viel langsamer
	# als das Fahrzeug. Regentropfen folgen der Kamera weiterhin in jedem Bild.
	if _lichttakt >= 0.25:
		_lichttakt = fmod(_lichttakt,0.25)
		_stelle()
	_regen_folgen(delta)


## Richtung zur Sonne (x Ost, -z Nord) und ihre Hoehe in Grad.
func sonnenstand() -> Array:
	var phi := deg_to_rad(BREITE)
	var dek := deg_to_rad(DEKLINATION)
	var hw := deg_to_rad((stunde - MITTAG) * 15.0)
	var sin_e := sin(phi) * sin(dek) + cos(phi) * cos(dek) * cos(hw)
	var e := asin(clampf(sin_e, -1.0, 1.0))
	var cos_a := (sin(dek) - sin(e) * sin(phi)) / maxf(cos(e) * cos(phi), 1e-4)
	var a := acos(clampf(cos_a, -1.0, 1.0))
	if hw > 0.0:
		a = TAU - a
	var richtung := Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))
	return [richtung, rad_to_deg(e)]


func _stelle() -> void:
	if sonne == null:
		return
	himmel.set_shader_parameter("wolkenzeit", _wolkenzeit)
	var stand := sonnenstand()
	var zur_sonne: Vector3 = stand[0]
	var hoehe: float = stand[1]
	var grau := clampf(regen * 1.2+wolkenfeld*0.28, 0.0, 1.0)           # Bewoelkung durch Regen
	var tag := smoothstep(-6.0, 8.0, hoehe)               # 0 Nacht .. 1 Tag (mit Daemmerung)
	var gold := smoothstep(25.0, 4.0, hoehe) * smoothstep(-5.0, 1.0, hoehe)   # Abend-/Morgenlicht

	# Licht: ueber dem Horizont die Sonne, darunter der Mond.
	var licht_dir := zur_sonne if hoehe > -3.0 else MOND.normalized()
	if absf(licht_dir.y) > 0.999:
		licht_dir = (licht_dir + Vector3(0.01, 0, 0)).normalized()
	sonne.global_basis = Basis.looking_at(-licht_dir, Vector3.UP)
	var farbe := Color(1.0, 0.945, 0.855)
	farbe = farbe.lerp(Color(1.0, 0.80, 0.58), smoothstep(30.0, 10.0, hoehe))
	farbe = farbe.lerp(Color(1.0, 0.52, 0.26), smoothstep(8.0, 0.0, hoehe))
	var kraft := 1.96 * pow(smoothstep(-3.0, 22.0, hoehe), 0.7)
	if hoehe <= -3.0:
		farbe = Color(0.55, 0.66, 0.95)
		kraft = 0.265 * smoothstep(-3.0, -9.0, hoehe)
	sonne.light_color = farbe
	sonne.light_energy = kraft * (1.0 - 0.82 * grau)
	sonne.shadow_enabled = _schatten and sonne.light_energy > 0.05

	# Himmel: Tagesblau, Abendglut am Horizont, Daemmerungsblau, Nacht; Regen macht ihn grau.
	var zenit := Color(0.054, 0.237, 0.615)
	var horizont := Color(0.51, 0.675, 0.88)
	zenit = zenit.lerp(Color(0.16, 0.28, 0.60), gold)
	horizont = horizont.lerp(Color(1.0, 0.60, 0.36), gold * 0.85)
	var nacht_z := Color(0.006, 0.012, 0.035)
	var nacht_h := Color(0.065, 0.082, 0.128)
	var daemmer := smoothstep(2.0, -8.0, hoehe)
	zenit = zenit.lerp(nacht_z, daemmer)
	horizont = horizont.lerp(nacht_h.lerp(Color(0.30, 0.22, 0.32), smoothstep(-10.0, -2.0, hoehe) * 0.6), daemmer)
	var grau_z := Color(0.36, 0.38, 0.41).lerp(Color(0.02, 0.025, 0.03), 1.0 - tag)
	var grau_h := Color(0.52, 0.54, 0.57).lerp(Color(0.035, 0.04, 0.05), 1.0 - tag)
	zenit = zenit.lerp(grau_z, grau)
	horizont = horizont.lerp(grau_h, grau)
	if himmel != null:
		himmel.set_shader_parameter("sonnenweg",zur_sonne)
		himmel.set_shader_parameter("sternzeit",stunde*TAU/24.0)
		himmel.set_shader_parameter("zenit", Vector3(zenit.r, zenit.g, zenit.b))
		himmel.set_shader_parameter("horizont", Vector3(horizont.r, horizont.g, horizont.b))
		himmel.set_shader_parameter("wolken_menge", lerpf(0.45, 1.0, grau))
		himmel.set_shader_parameter("wolken_licht", lerpf(1.0, 0.45, grau) * lerpf(0.032, 1.0, tag))

	# Umgebung: nachts kuehl und dunkel, aber spielbar (das Auge gewoehnt sich: Belichtung).
	# Warmes indirektes Licht aus den Häuserzeilen, kühlere offene Schatten.
	var klar := smoothstep(9.0,32.0,hoehe)*(1.0-grau)
	env.ambient_light_sky_contribution = lerpf(0.28,0.55-0.12*klar,tag)
	env.ambient_light_energy = lerpf(0.34, 0.63+0.055*klar, tag) * lerpf(1.0, 1.08, grau)
	env.ambient_light_color = Color(0.36, 0.43, 0.56).lerp(Color(0.57, 0.57, 0.56).lerp(Color(0.695,0.621,0.54),klar), tag).lerp(Color(0.5, 0.52, 0.55), grau * tag)
	env.tonemap_exposure = lerpf(1.56, 0.9-0.154*klar, tag) * lerpf(1.0, 1.15, grau)
	env.fog_light_color = Color(0.05, 0.06, 0.10).lerp(Color(0.66, 0.76, 0.90).lerp(Color(0.95, 0.70, 0.50), gold), tag).lerp(Color(0.55, 0.57, 0.60) * lerpf(0.1, 1.0, tag), grau)
	# Feuchtigkeit streut das Licht auf langen Sichtachsen stärker.
	env.adjustment_contrast = 1.06 + 0.038*klar
	env.fog_density = lerpf(0.00049 - 0.000235*klar + 0.00085 * gold, 0.0034, grau)
	env.fog_sun_scatter = tag * (0.14 + 0.24 * gold) * (1.0 - grau)
	env.adjustment_saturation = lerpf(1.0, 0.976 + 0.136*klar - 0.10 * grau, tag)
	var wind := 0.68 + 0.59 * boee + 0.57 * maxf(regen, _regen_ziel)
	RenderingServer.global_shader_parameter_set("sonnenwind",
			Vector4(zur_sonne.x, zur_sonne.y, zur_sonne.z, wind))
	# Auch bei trockenem Wetter spiegeln sich sichtbare Uferpartien im Lech.
	var kamera := get_viewport().get_camera_3d()
	# Der Himmelswürfel braucht die Kameraposition nur für das nächtliche
	# Streulicht. Im Wettertakt auswerten, damit die Fahrt ihn nicht in
	# jedem Bild ungültig macht.
	if kamera != null and hoehe < 1.0:
		var ort := kamera.global_position
		himmel.set_shader_parameter("stadtglanz", 1.0-smoothstep(180.0,1750.0,Vector2(ort.x,ort.z+25.0).length()))
	var am_fluss := kamera != null and absf(kamera.global_position.x + 170.0) < 430.0
	env.ssr_enabled = _schatten and (Engine.get_frames_drawn() < _startbild or am_fluss or naesse > 0.12)
	if strassenspiegel != null:
		strassenspiegel.verfolge(kamera,stunde,naesse)
	RenderingServer.global_shader_parameter_set("naesse", naesse)
	# Fenster gehen in der Daemmerung an, bei dunklem Regenwetter auch tagsueber ein paar.
	var licht := maxf(smoothstep(4.0, -4.0, hoehe), grau * 0.3)
	nachtwert = smoothstep(3.0, -5.0, hoehe)
	RenderingServer.global_shader_parameter_set("nacht", licht)


# Eine eigene Ebene, damit Regenvolumen andere Partikeleffekte und
# insbesondere die Spielerkollision unberührt lassen.
const REGENEBENE:=1<<18

static func regenschutz(gebaeude:Node3D,mitte:Vector3,ausmass:Vector3) -> void:
	var dach:=GPUParticlesCollisionBox3D.new()
	dach.name="Regenschutz"
	dach.size=ausmass
	dach.cull_mask=REGENEBENE
	dach.position=mitte
	gebaeude.add_child(dach)

func _baue_regen() -> void:
	_fensterregen.shader = preload("res://shader/regenfenster.gdshader")
	_tropfen = GPUParticles3D.new()
	_tropfen.name = "Regen"
	_tropfen.layers |= REGENEBENE
	_tropfen.amount = 9000
	_tropfen.lifetime = 1.1
	_tropfen.local_coords = false
	_tropfen.emitting = false
	_tropfen.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var pm := ParticleProcessMaterial.new()
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 22)
	pm.direction = Vector3(0.08, -1, 0.03)
	pm.spread = 2.0
	pm.initial_velocity_min = 13.0
	pm.initial_velocity_max = 16.0
	pm.gravity = Vector3(0, -6, 0)
	_tropfen.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.01, 0.38)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.70, 0.74, 0.80, 0.13)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	_tropfen.draw_pass_1 = q
	_tropfen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tropfen)
	var s := Ton.strom("SFX_Regen", true)
	if s != null:
		_klang = AudioStreamPlayer.new()
		_klang.stream = s
		_klang.volume_db = -60.0
		add_child(_klang)


func _wagenregen() -> void:
	# Die Partikelphysik folgt festen Zeitschritten, die Zugdarstellung
	# kann zwischen zwei Schritten schon mehrere Meter weiter sein.
	var welt := get_tree().current_scene
	var schutz: GPUParticlesCollisionBox3D
	if regen > 0.03 and welt and "zugtuer" in welt:
		var wagen := welt.zugtuer.get("wagen") as Node3D
		if is_instance_valid(wagen):
			schutz = wagen.get_node_or_null("Regenschutz") as GPUParticlesCollisionBox3D
	if schutz:
		_fensterregen.set_shader_parameter("welt_in_wagen",schutz.global_transform.affine_inverse())
		_fensterregen.set_shader_parameter("halbe_groesse",schutz.size*0.5)
		if _tropfen.material_override != _fensterregen:
			_tropfen.material_override = _fensterregen
	elif _tropfen.material_override != null:
		_tropfen.material_override = null


func _regen_folgen(delta: float) -> void:
	var kam := get_viewport().get_camera_3d()
	if _tropfen != null:
		if regen > 0.03 or _tropfen.material_override != null:
			_wagenregen()
		_tropfen.emitting = regen > 0.03
		_tropfen.amount_ratio = clampf(regen, 0.05, 1.0)
		if kam != null:
			var v := kam.global_position
			# Bis auf Augenhöhe fallen die Tropfen rund 0,72 Sekunden.
			# Bei 144 km/h liegen fast 29 m Gleis zwischen Start und Auftreffen.
			# Nur die Quelle vorziehen. Bereits gefallene Tropfen bleiben ortsfest.
			if regen > 0.03 and _regenort.is_finite() and delta > 0.0:
				var bewegung := (v-_regenort).slide(Vector3.UP)
				if bewegung.length_squared() <= 100.0*100.0*delta*delta:
					var vorhalt := bewegung.limit_length(40.0*delta)*(0.72/delta)
					_regenversatz = _regenversatz.lerp(vorhalt,1.0-exp(-delta*6.0))
				else:
					_regenversatz = Vector3.ZERO
			else:
				_regenversatz = Vector3.ZERO
			_regenort = v
			_tropfen.global_position = Vector3(v.x, v.y + 12.0, v.z)+_regenversatz
	if _klang != null:
		if regen > 0.02 and not _klang.playing:
			_klang.play(randf() * 5.0)
		elif regen <= 0.02 and _klang.playing:
			_klang.stop()
		_klang.volume_db = linear_to_db(maxf(regen, 0.001)) - 6.0
