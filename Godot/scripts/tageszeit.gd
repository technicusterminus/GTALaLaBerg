class_name Tageszeit
extends Node
## Tageszeit und Wetter. Eine Spieluhr laeuft (ein Spieltag = 48 echte Minuten wie in GTA):
## die Sonne wandert, der Himmel faerbt sich ueber Morgen, Mittag, Abend und Nacht, nachts
## leuchten Mond und Sterne, die Strassenlampen gehen an (die naechsten mit echtem Licht)
## und die Autos fahren mit Licht. Das Wetter wechselt zwischen klar, wolkig und Regen;
## bei Regen fallen Tropfen um die Kamera, es rauscht, und die Strassen werden nass und
## spiegeln (globale Shaderparameter "nacht" und "naesse").

const MINUTEN_JE_SEKUNDE := 0.5    ## Spielminuten je echter Sekunde (24 h = 48 min)
const LAMPENLICHTER := 10          ## so viele Lampen bekommen nachts ein echtes Licht
const ZUSTAENDE := ["klar", "wolkig", "regen"]

## Uhrzeit in Stunden (0..24). Start am fruehen Abend: das goldene Licht des Konzepts.
var stunde := 18.0
var laeuft := true
var wetter := "klar"
var bedeckt := 0.0    ## 0 klar .. 1 dicht bedeckt (folgt dem Wetter langsam)
var regen := 0.0      ## Regenstaerke 0..1
var naesse := 0.0     ## Strassen 0 trocken .. 1 nass (trocknet langsam)
var nacht := 0.0      ## 0 Tag .. 1 Nacht

var env: Environment
var sonne: DirectionalLight3D
var himmel: ShaderMaterial
## Woher die Lampen kommen: Objekte mit lichtpunkte() und setze_nacht() (moebel.gd,
## strassenmoebel.gd).
var lampen: Array = []

var _mond := DirectionalLight3D.new()
var _tropfen := CPUParticles3D.new()
var _rauschen := AudioStreamPlayer.new()
var _lichter: Array[OmniLight3D] = []
var _naechster_wechsel := 90.0
var _lichter_in := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("tageszeit")
	_rng.randomize()
	# Fuer Bilder und Tests: --uhr=23.5, --wetter=regen, --uhrstand (Uhr steht).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uhr="):
			stunde = fposmod(float(a.substr(6)), 24.0)
		elif a.begins_with("--wetter=") and a.substr(9) in ZUSTAENDE:
			wetter = a.substr(9)
			bedeckt = _ziel_bedeckt()
			regen = 1.0 if wetter == "regen" else 0.0
			naesse = regen
		elif a == "--uhrstand":
			laeuft = false
	_mond.light_color = Color(0.55, 0.65, 0.95)
	_mond.light_energy = 0.0
	_mond.shadow_enabled = false
	_mond.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	add_child(_mond)
	_baue_regen()
	for i in LAMPENLICHTER:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.48)
		l.omni_range = 14.0
		l.omni_attenuation = 1.3
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_lichter.append(l)
	var s := Ton.strom("SFX_Regen", true)
	if s != null:
		_rauschen.stream = s
		_rauschen.volume_db = -60.0
		add_child(_rauschen)
	_wende_an(0.0)


## Tropfen: kurze, senkrechte Striche in einem Kasten ueber der Kamera, der mitwandert.
func _baue_regen() -> void:
	_tropfen.amount = 1800
	_tropfen.lifetime = 0.9
	_tropfen.preprocess = 0.9
	_tropfen.emitting = false
	_tropfen.local_coords = false
	_tropfen.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_tropfen.emission_box_extents = Vector3(22.0, 1.0, 22.0)
	_tropfen.direction = Vector3(0.08, -1.0, 0.05)
	_tropfen.spread = 3.0
	_tropfen.gravity = Vector3(0, -9.8, 0)
	_tropfen.initial_velocity_min = 13.0
	_tropfen.initial_velocity_max = 16.0
	var strich := QuadMesh.new()
	strich.size = Vector2(0.012, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.8, 0.88, 0.35)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	strich.material = m
	_tropfen.mesh = strich
	_tropfen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tropfen)


## Uhrzeit als Text, z. B. "18:05".
func uhr() -> String:
	var h := int(stunde) % 24
	var m := int(fmod(stunde, 1.0) * 60.0)
	return "%02d:%02d" % [h, m]


## Setzt Uhrzeit und/oder Wetter sofort (Rauchtest, Drehbuch, Konsole).
func setze(neue_stunde: float, neues_wetter := "") -> void:
	stunde = fposmod(neue_stunde, 24.0)
	if neues_wetter in ZUSTAENDE:
		wetter = neues_wetter
		bedeckt = _ziel_bedeckt()
		regen = 1.0 if wetter == "regen" else 0.0
	_wende_an(0.0)


func _ziel_bedeckt() -> float:
	return {"klar": 0.0, "wolkig": 0.55, "regen": 1.0}[wetter]


func _process(delta: float) -> void:
	if laeuft:
		stunde = fposmod(stunde + delta * MINUTEN_JE_SEKUNDE / 60.0, 24.0)
		_naechster_wechsel -= delta
		if _naechster_wechsel <= 0.0:
			_naechster_wechsel = _rng.randf_range(120.0, 300.0)
			# Wetter wandert schrittweise: klar <-> wolkig <-> regen.
			var i := ZUSTAENDE.find(wetter)
			i = clampi(i + (1 if _rng.randf() < 0.5 else -1), 0, ZUSTAENDE.size() - 1)
			wetter = ZUSTAENDE[i]
	bedeckt = move_toward(bedeckt, _ziel_bedeckt(), delta / 40.0)
	regen = move_toward(regen, 1.0 if wetter == "regen" and bedeckt > 0.8 else 0.0, delta / 15.0)
	# Nass wird es schnell, trocken langsam.
	naesse = move_toward(naesse, 1.0 if regen > 0.3 else 0.0, delta / (25.0 if regen > 0.3 else 180.0))
	_wende_an(delta)


func _wende_an(delta: float) -> void:
	# Sonnenstand: Aufgang 6 Uhr, hoechster Stand 13 Uhr (55 Grad), Untergang 20 Uhr.
	var tag_anteil := (stunde - 6.0) / 14.0
	var hoehe := 55.0 * sin(PI * tag_anteil) if tag_anteil >= 0.0 and tag_anteil <= 1.0 \
			else -25.0 * sin(PI * fposmod(stunde - 20.0, 24.0) / 10.0)
	var richtung := 140.0 + (stunde - 18.0) * 15.0
	var hell := smoothstep(-6.0, 8.0, hoehe)
	var golden := (1.0 - smoothstep(6.0, 28.0, hoehe)) * smoothstep(-5.0, 2.0, hoehe)
	nacht = 1.0 - hell
	var trueb := bedeckt
	if sonne != null:
		sonne.rotation_degrees = Vector3(-maxf(hoehe, -10.0), richtung, 0.0)
		sonne.light_color = Color(1.0, 0.96, 0.90).lerp(Color(1.0, 0.62, 0.36), golden)
		sonne.light_energy = 1.75 * hell * (1.0 - 0.65 * trueb)
		sonne.visible = hoehe > -6.0
		sonne.shadow_enabled = sonne.visible and not "--ohneschatten" in OS.get_cmdline_user_args()
	_mond.rotation_degrees = Vector3(-35.0, richtung + 180.0, 0.0)
	_mond.light_energy = 0.22 * nacht * (1.0 - 0.6 * trueb)
	_mond.visible = nacht > 0.05
	if himmel != null:
		var zenit_tag := Color(0.12, 0.33, 0.78).lerp(Color(0.40, 0.44, 0.50), trueb)
		var horizont_tag := Color(0.60, 0.75, 0.93).lerp(Color(0.62, 0.64, 0.67), trueb)
		var horizont_abend := Color(0.98, 0.66, 0.42).lerp(Color(0.55, 0.50, 0.50), trueb)
		var zenit := zenit_tag.lerp(Color(0.01, 0.015, 0.05), nacht)
		var horizont := horizont_tag.lerp(horizont_abend, golden).lerp(Color(0.04, 0.05, 0.09), nacht)
		himmel.set_shader_parameter("zenit", zenit)
		himmel.set_shader_parameter("horizont", horizont)
		himmel.set_shader_parameter("boden", Color(0.32, 0.30, 0.27) * (1.0 - 0.85 * nacht))
		himmel.set_shader_parameter("wolken_menge", lerpf(0.45, 1.0, trueb))
		himmel.set_shader_parameter("bedeckt", trueb)
		himmel.set_shader_parameter("wolken_licht", Color(1.0, 0.98, 0.95).lerp(Color(1.0, 0.7, 0.5), golden)
				* (1.0 - 0.8 * nacht))
	if env != null:
		env.ambient_light_energy = lerpf(0.12, 0.55, hell) * (1.0 - 0.25 * trueb)
		env.tonemap_exposure = lerpf(1.5, 0.9, hell)
		env.fog_density = 0.00009 + 0.0035 * regen + 0.0004 * trueb
		env.fog_light_color = Color(0.66, 0.76, 0.90).lerp(Color(0.55, 0.57, 0.60), trueb) \
				.lerp(Color(0.05, 0.06, 0.1), nacht)
	RenderingServer.global_shader_parameter_set("nacht", nacht)
	RenderingServer.global_shader_parameter_set("naesse", naesse)
	Verkehrsauto.licht = smoothstep(0.35, 0.7, nacht + 0.4 * regen)
	for q in lampen:
		q.setze_nacht(smoothstep(0.3, 0.7, nacht + 0.3 * trueb))
	_regen_und_lampen(delta)


func _regen_und_lampen(delta: float) -> void:
	var kamera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if kamera == null:
		return
	_tropfen.emitting = regen > 0.05
	var strich_m := (_tropfen.mesh as QuadMesh).material as StandardMaterial3D
	strich_m.albedo_color.a = 0.35 * clampf(regen, 0.1, 1.0)
	_tropfen.global_position = kamera.global_position + Vector3(0, 12.0, 0)
	if _rauschen.stream != null:
		var laut := linear_to_db(maxf(regen, 0.0001)) - 8.0
		_rauschen.volume_db = laut
		if regen > 0.02 and not _rauschen.playing:
			_rauschen.play()
		elif regen <= 0.02 and _rauschen.playing:
			_rauschen.stop()
	# Echte Lichter an die naechsten Lampen (nur wenn es dunkel ist; alle halbe Sekunde).
	_lichter_in -= delta
	if _lichter_in > 0.0 and delta > 0.0:
		return
	_lichter_in = 0.5
	var an := smoothstep(0.3, 0.7, nacht + 0.3 * bedeckt)
	var punkte := PackedVector3Array()
	for q in lampen:
		punkte.append_array(q.lichtpunkte())
	if an < 0.05 or punkte.is_empty():
		for l in _lichter:
			l.visible = false
		return
	var p := kamera.global_position
	var beste: Array = []
	for q in punkte:
		var d := p.distance_squared_to(q)
		if d > 90.0 * 90.0:
			continue
		if beste.size() < LAMPENLICHTER:
			beste.append([d, q])
			beste.sort_custom(func(a, b): return a[0] < b[0])
		elif d < beste[-1][0]:
			beste[-1] = [d, q]
			beste.sort_custom(func(a, b): return a[0] < b[0])
	for i in _lichter.size():
		var l := _lichter[i]
		l.visible = i < beste.size()
		if l.visible:
			l.global_position = beste[i][1]
			l.light_energy = 2.2 * an
