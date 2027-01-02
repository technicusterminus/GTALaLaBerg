class_name Sonderfahrzeug
extends AnimatableBody3D
## Der Panzer braucht den Zündschlüssel. Der Rettungsheli auf dem Klinikdach
## ist frei zugänglich. Der Heli in Geratshof gehört zur Flugschule.
##
## Der Panzer steckt Farbkugeln weg, eine Sprenggranate aber nicht; die duenne Zelle
## des Hubschraubers nimmt jeden Treffer krumm. Bei null Leben faellt die Maschine
## aus: der Panzer bleibt stehen, der Hubschrauber sinkt zu Boden, und wer drin
## sitzt, steigt aus. Das Modell schaut nach +X, wie bei den Autos.

enum Art { PANZER, HUBSCHRAUBER, FLUGZEUG, KAMPFHELI }
const Milan := preload("res://scripts/kampfheli_modell.gd")

const Flugschule := preload("res://scripts/flugschule.gd")
const Kartenkante := preload("res://scripts/kartenkante.gd")
const SHADER := preload("res://shader/flach.gdshader")
const PANZER_TEMPO := 12.0
const PANZER_SCHUB := 5.0
const PANZER_DREHUNG := 0.66        ## rad/s
const HELI_TEMPO := 50.0
const HELI_SCHUB := 14.0
const HELI_DREHUNG := 0.96
const HELI_STEIGEN := 8.0
const HELI_SINKEN := 7.0
const HELI_GLEITEN := 2.0
## Kanone: alle drei Sekunden geladen, Muendung 7,8 m vor der Turmmitte. Geschossen
## wird Farbe: es ist ein Paintball-Spiel, und ein 40-m-Klecks ist die richtige
## Antwort auf ein Kaliber dieser Groesse.
const KANONE_LADEZEIT := 3.0
const KANONE_MUENDUNG := 7.8
const KANONE_TEMPO := 140.0
const TURM_HOEHE := 1.9
const OLIV := Color(0.10, 0.13, 0.07)
const HELI_LACK := Color(0.80, 0.82, 0.84)
const AUSGEBRANNT := Color(0.05, 0.045, 0.04)
const HELI_SHADER := preload("res://shader/heli.gdshader")
var _heli_glb := false
var _rotorprobe: PhysicsShapeQueryParameters3D

var art := Art.PANZER
var dienstwagen := false
var flugschule: Flugschule
var fahrer: Node3D
var kamera: Kamera
var leben := 0.0
var voll := 0.0
var kaputt := false
var schuesse := 0
var gesperrt := false          ## im Film: keine Eingabe
var tempo := 0.0               ## m/s laengs

var _lage := Vector3.ZERO
var _gier := 0.0       ## Drehung um Y; das Modell schaut nach +X
var _roll := 0.0       ## Querlage (Drehung um X)
var _nick := 0.0       ## Nicken (Drehung um Z)
var _schub := 0.0
var _drehen := 0.0
var _steigen := 0.0
var _sinkflug := 0.0
var _flughoehe := NAN
var _drehphase := 0.0
var _dauerton: AudioStreamPlayer3D
var _letzter_schuss := -10.0
var _rueckstoss := 0.0
var _einstieg_zeit := -10.0
var _test := false
var _koerper := Node3D.new()
var _dreher := Node3D.new()      ## Turm bzw. Hauptrotor
var _heck := Node3D.new()
var _feuer := OmniLight3D.new()
var _modelle: Array[Node3D] = []


func _ready() -> void:
	sync_to_physics = true
	add_to_group("sonderfahrzeug")
	add_to_group("verletzbar")
	var panzer := art == Art.PANZER
	_dauerton = Ton.schleife(self, "SFX_Panzer" if panzer else "SFX_Rotor", 3.0)
	voll = 600.0 if panzer else 220.0
	leben = voll
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(7.2, 2.2, 3.5) if panzer else Vector3(6.6, 3.0, 2.6)
	form.shape = box
	form.position = Vector3(0, 1.1 if panzer else 1.5, 0)
	add_child(form)

	add_child(_koerper)
	add_child(_dreher)
	if not panzer:
		# Auch die ungenutzte Lichtinstanz gehört zum Lebenszyklus des Fahrzeugs.
		_feuer.visible = false
		add_child(_feuer)
	add_child(_heck)
	if panzer:
		_modell(_koerper, "SM_Panzer_Wanne")
		_dreher.position = Vector3(0, TURM_HOEHE, 0)
		_modell(_dreher, "SM_Panzer_Turm")
		_feuer.position = Vector3(KANONE_MUENDUNG, 0, 0)
		_feuer.light_color = Color(1.0, 0.68, 0.25)
		_feuer.omni_range = 35.0
		_feuer.light_energy = 0.0
		_feuer.shadow_enabled = false
		_dreher.add_child(_feuer)
	elif art == Art.KAMPFHELI:
		_heli_glb = true
		Milan.new().baue(_koerper,_dreher,_heck,_modelle)
		var rotor := CylinderShape3D.new()
		rotor.radius = 5.11
		rotor.height = 0.30
		_rotorprobe = PhysicsShapeQueryParameters3D.new()
		_rotorprobe.shape = rotor
		_rotorprobe.collision_mask = 1
		_rotorprobe.exclude = [get_rid()]
		_feuer.position = Milan.MUENDUNG
		_feuer.light_color = Color(1.0,0.64,0.21)
		_feuer.omni_range = 5.2
		_feuer.shadow_enabled = false
	elif ResourceLoader.exists("res://daten/modelle/Heli_Rettung.glb"):
		# Rettungshubschrauber aus Tools/baue_hubschrauber.py: Rumpf, Rotor und Heckrotor als
		# eigene Teile; die Drehpunkte stehen in der Datei.
		_heli_glb = true
		var szene := (load("res://daten/modelle/Heli_Rettung.glb") as PackedScene).instantiate()
		for paar in [["Rumpf", _koerper], ["Rotor", _dreher], ["Heckrotor", _heck]]:
			var teil := szene.find_child(String(paar[0]), true, false) as Node3D
			if teil == null:
				continue
			var ziel: Node3D = paar[1]
			if ziel != _koerper:
				ziel.position = teil.position
			teil.owner = null
			teil.get_parent().remove_child(teil)
			teil.position = Vector3.ZERO if ziel != _koerper else teil.position
			ziel.add_child(teil)
			_modelle.append(teil)
		szene.free()
	else:
		_modell(_koerper, "SM_Heli_Rumpf")
		_dreher.position = Vector3(0.35, 2.72, 0)
		_modell(_dreher, "SM_Heli_Rotor")
		_heck.position = Vector3(-5.55, 1.88, 0)
		_modell(_heck, "SM_Heli_Heckrotor")
	if not _heli_glb:
		_faerbe(OLIV if panzer else HELI_LACK)
	print("LALABERG_SONDER %s bei %s" % ["Panzer" if panzer else ("Milan" if _rotorprobe else "Hubschrauber"), global_position])


## Das Modell aus dem FBX unter einen Drehpunkt haengen.
func _modell(eltern: Node3D, name: String) -> void:
	var res = load("res://daten/modelle/%s.fbx" % name)
	if res == null:
		push_warning("Modell fehlt: %s (python3 Tools/konvertiere_sektoren.py, git lfs pull)" % name)
		return
	var m: Node3D = res.instantiate()
	eltern.add_child(m)
	_modelle.append(m)


func _faerbe(farbe: Color) -> void:
	if art == Art.KAMPFHELI:
		var russ := StandardMaterial3D.new()
		russ.albedo_color = farbe
		for teil: MeshInstance3D in _modelle:
			teil.material_override = russ
		return
	if art in [Art.HUBSCHRAUBER, Art.KAMPFHELI]:
		_lackiere_heli(farbe == AUSGEBRANNT)
		return
	var stoff := ShaderMaterial.new()
	stoff.shader = SHADER
	stoff.set_shader_parameter("farbe", Vector3(farbe.r, farbe.g, farbe.b))
	stoff.set_shader_parameter("rauheit", 0.7)
	for m in _modelle:
		for t: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			t.material_override = stoff


## Rumpf mit Rettungslackierung (heli.gdshader), Rotoren dunkelgrau, Heckrotor mit hellen Spitzen.
func _lackiere_heli(ausgebrannt: bool) -> void:
	var rotor := StandardMaterial3D.new()
	rotor.albedo_color = Color(0.06, 0.06, 0.07) if not ausgebrannt else AUSGEBRANNT
	rotor.roughness = 0.6
	for m in _modelle:
		for t: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			if t.name.contains("Rumpf"):
				var stoff := ShaderMaterial.new()
				stoff.shader = HELI_SHADER
				var box := t.mesh.get_aabb()
				stoff.set_shader_parameter("rumpf_lage", box.position)
				stoff.set_shader_parameter("rumpf_groesse", box.size)
				stoff.set_shader_parameter("ausgebrannt", ausgebrannt)
				t.material_override = stoff
			else:
				t.material_override = rotor


# --- Auskunft ----------------------------------------------------------------

## Bei einem AnimatableBody3D mit sync_to_physics liest global_position nach dem
## Setzen noch bis zum naechsten Physikbild den alten Wert; deshalb eine eigene,
## sofort gueltige Position.
func position_jetzt() -> Vector3:
	return _lage


## Startlage nach dem Hinzufuegen: Ort und Blickrichtung (Drehung um Y).
func setze_lage(ort: Vector3, gier: float) -> void:
	_gier = gier
	_setze_position(ort)


## Vorwaerts und rechts in der Ebene, aus der eigenen Drehung (nicht aus dem Knoten,
## der bis zum naechsten Physikbild die alte Lage liefert).
func vorwaerts() -> Vector3:
	return Vector3(cos(_gier), 0.0, -sin(_gier))


func rechts() -> Vector3:
	return Vector3(sin(_gier), 0.0, cos(_gier))


func geschwindigkeit_ms() -> Vector3:
	return vorwaerts() * tempo


func tempo_kmh() -> float:
	return tempo * 3.6


func ist_ausgeschaltet() -> bool:
	return kaputt


func lebensanteil() -> float:
	return clampf(leben / maxf(1.0, voll), 0.0, 1.0)


func hat_fahrer() -> bool:
	return fahrer != null


func setze_fahrer(figur: Node3D) -> void:
	fahrer = figur
	_einstieg_zeit = Time.get_ticks_msec() / 1000.0
	_schub = 0.0
	_drehen = 0.0
	_steigen = 0.0


func gesperrt_fuer_spieler() -> bool:
	if art == Art.PANZER:
		return not dienstwagen and not Konto.hat_fund(Konto.Fund.ZUENDUNG)
	return flugschule != null and not flugschule.bestanden()


func sperrtext() -> String:
	if not gesperrt_fuer_spieler():
		return ""
	if art == Art.PANZER:
		return "Verschlossen – es fehlt der Zündschlüssel"
	return flugschule.freigabehinweis("Schulheli")


func steuerungstext() -> String:
	if art == Art.KAMPFHELI:
		return "Milan – Leertaste steigen, Strg sinken, W/S fliegen, A/D drehen, Maus links feuern"
	if art == Art.PANZER:
		return "Panzer – W/S fahren, A/D drehen, Turm folgt dem Blick, Maus links feuert, F aussteigen"
	return "Hubschrauber – Leertaste steigen, Strg sinken, W/S fliegen, A/D drehen, F aussteigen"


func flughinweis() -> String:
	if kaputt:
		return "Turbine ausgefallen · Notlandung"
	var stand := "Höhe unbekannt"
	if not is_nan(_flughoehe):
		stand = "Am Boden" if _flughoehe < 0.04 else "%.1f m über Grund" % _flughoehe
	if art == Art.KAMPFHELI:
		var feuer := "{feuer} Bordkanone" if im_schussfeld() else ("Zum Feuern abheben" if _flughoehe < 1.5 else "Nach vorn schauen")
		return "Milan   " + stand + "   {springen} steigen   {heli_sinken} sinken   " + feuer + "   {einsteigen} aussteigen"
	return stand + "   {springen} steigen   {heli_sinken} sinken   {einsteigen} aussteigen"


## Das Rettungsmodell hat den Ursprung an den Kufen. Nur das alte Modell
## benötigt den ursprünglichen Abstand zum Boden.
func _kufenabstand() -> float:
	return 0.0 if _heli_glb else 0.4


## Aussteigen geht nur nahe am Boden und im Stand.
func aussteigen_hinweis() -> String:
	if Time.get_ticks_msec() / 1000.0 - _einstieg_zeit < 0.4:
		return "…"
	var boden := _boden_y(global_position)
	if is_nan(boden):
		return "Hier geht es nicht hinaus."
	if art in [Art.HUBSCHRAUBER, Art.KAMPFHELI]:
		if global_position.y - boden - _kufenabstand() > 0.06 or absf(_sinkflug) > 0.7:
			return "Zum Landen Strg halten und anhalten."
		if absf(tempo) > 1.0:
			return "Zum Aussteigen zuerst anhalten."
	elif global_position.y - boden > 4.0:
		return "Zum Aussteigen zuerst anhalten."
	return ""


func test_steuerung(schub: float, drehen: float, steigen: float) -> void:
	_test = true
	_schub = schub
	_drehen = drehen
	_steigen = steigen


# --- Schaden -------------------------------------------------------------------

func verletze(schaden: float, _richtung: Vector3, schadensart: Schaden.Art) -> void:
	if kaputt:
		return
	# Farbkugeln und Rempler an der Wanne: Lack ab, mehr nicht. Eine Sprenggranate
	# zaehlt dagegen voll, auch am Panzer.
	if art == Art.PANZER and schadensart != Schaden.Art.SPRENGUNG:
		schaden *= 0.12
	leben = maxf(0.0, leben - schaden)
	if fahrer != null:
		var text := "Treffer – %d %%" % ceili(100.0 * lebensanteil())
		if leben <= 0.0:
			text = "Panzer steht – Kette zerrissen" if art == Art.PANZER \
					else "Turbine aus – die Maschine sinkt"
		Schaden.rueckmeldung(get_tree(), text)
	if leben > 0.0:
		return
	kaputt = true
	_faerbe(AUSGEBRANNT)
	_feuer.light_energy = 0.0
	print("LALABERG_SONDER_KAPUTT art=%d schadensart=%d" % [art, schadensart])


## Die Kanone des Panzers: ein Schuss alle drei Sekunden, danach faehrt das Rohr
## zurueck. false, wenn noch geladen wird oder es kein Panzer ist.
func feuern() -> bool:
	if art == Art.KAMPFHELI:
		return _bordkanone()
	if kaputt or art != Art.PANZER:
		return false
	var jetzt := Time.get_ticks_msec() / 1000.0
	if jetzt - _letzter_schuss < KANONE_LADEZEIT:
		return false
	_letzter_schuss = jetzt
	_rueckstoss = 1.0
	schuesse += 1
	var richtung := _dreher.global_basis.x
	var muendung := _dreher.global_position + richtung * KANONE_MUENDUNG
	var kugel := preload("res://scripts/geschoss.gd").new()
	kugel.halter = self
	# Grosses Kaliber: 20 cm Kugel, Klecks zwischen 12 und 22 m, flache Bahn, Wirkung
	# im Umkreis von 14 m: wer in der Mitte steht, ist erledigt, am Rand gibt es eine Beule.
	kugel.radius=0.2
	kugel.wucht = 130.0
	kugel.wucht_radius = 14.0
	get_tree().current_scene.add_child(kugel)
	kugel.global_position = muendung
	kugel.abschiessen(richtung, KANONE_TEMPO)
	Ton.einmal(get_tree(), "SFX_Panzer_Schuss", muendung, 3.0)
	print("LALABERG_KANONE schuss=%d bei %s" % [schuesse, muendung])
	return true


## Nur in der Luft und im vorderen Schwenkbereich. Die Kamera kann frei
## um den Heli kreisen, ohne dass dadurch Schüsse durchs Heck möglich sind.
func im_schussfeld() -> bool:
	if art != Art.KAMPFHELI or kaputt or gesperrt or fahrer == null or kamera == null:
		return false
	if is_nan(_flughoehe) or _flughoehe < 1.5:
		return false
	return vorwaerts().dot(kamera.vorwaerts()) > 0.42 and kamera.pitch <= 0.15


func _bordkanone() -> bool:
	if not im_schussfeld():
		return false
	var jetzt := Time.get_ticks_msec() / 1000.0
	if jetzt - _letzter_schuss < 0.18:
		return false
	var strahl := kamera.blick_strahl()
	var start: Vector3 = strahl.von
	var ziel: Vector3 = start + strahl.richtung * 440.0
	var ausschluss: Array[RID] = [get_rid()]
	if fahrer is CollisionObject3D:
		ausschluss.append(fahrer.get_rid())
	var abfrage := PhysicsRayQueryParameters3D.create(start,ziel,17,ausschluss)
	var treffer := get_world_3d().direct_space_state.intersect_ray(abfrage)
	if not treffer.is_empty():
		ziel = treffer.position
	var muendung := to_global(Milan.MUENDUNG + Vector3.RIGHT * 0.12)
	var richtung := muendung.direction_to(ziel)
	if richtung.dot(global_basis.x) < 0.12:
		return false
	var kugel := preload("res://scripts/geschoss.gd").new()
	kugel.halter = self
	kugel.radius = 0.085
	kugel.schwerkraft = 0.0
	kugel.wucht = 54.0
	kugel.wucht_radius = 3.2
	kugel.add_to_group("bordgeschoss")
	get_tree().current_scene.add_child(kugel)
	kugel.global_position = muendung
	kugel.abschiessen(richtung, 265.0)
	_letzter_schuss = jetzt
	schuesse += 1
	_feuer.light_energy = 3.4
	_feuer.visible = true
	Ton.einmal(get_tree(),"SFX_Schuss_Maschine",muendung,1.0)
	return true


# --- Fahren --------------------------------------------------------------------

func _boden_y(ort: Vector3) -> float:
	var abfrage := PhysicsRayQueryParameters3D.create(
			ort + Vector3(0, 0.85 if _rotorprobe else 6.0, 0), Vector3(ort.x, minf(-80.0, ort.y - 200.0), ort.z))
	var aus: Array[RID] = [get_rid()]
	if fahrer is CollisionObject3D:
		aus.append((fahrer as CollisionObject3D).get_rid())
	abfrage.exclude = aus
	abfrage.collision_mask = 1
	var treffer := get_world_3d().direct_space_state.intersect_ray(abfrage)
	return treffer["position"].y if not treffer.is_empty() else NAN


## Die GANZE Transformation auf einmal setzen: bei einem AnimatableBody3D mit
## sync_to_physics geht sonst das zuerst Gesetzte (Position oder Drehung) verloren.
func _setze_position(ort: Vector3) -> void:
	_lage = ort
	global_transform = Transform3D(Basis.from_euler(Vector3(_roll, _gier, _nick)), ort)


func _physics_process(delta: float) -> void:
	var faehrt := fahrer != null and not kaputt
	if art == Art.KAMPFHELI and _feuer.visible and Time.get_ticks_msec()/1000.0 - _letzter_schuss > 0.065:
		_feuer.visible = false
	_klang(faehrt)
	if faehrt and not _test:
		_schub = 0.0 if gesperrt else Input.get_axis("rueckwaerts", "vorwaerts")
		_drehen = 0.0 if gesperrt else Input.get_axis("rechts", "links")
		if art in [Art.HUBSCHRAUBER, Art.KAMPFHELI]:
			_steigen = 0.0 if gesperrt else Input.get_axis("heli_sinken", "springen")
		if Input.is_action_pressed("feuer") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
				and not gesperrt:
			feuern()
	if art == Art.PANZER:
		_panzer(delta, faehrt)
	else:
		_hubschrauber(delta, faehrt)
	# Am Boden angekommen ist Schluss: der Fahrer klettert heraus.
	if kaputt and fahrer != null and absf(tempo) < 1.0:
		var boden := _boden_y(global_position)
		if not is_nan(boden) and global_position.y - boden < 4.0:
			get_tree().call_group("welt", "aussteigen_erzwingen")


## Dauerton: Panzerdiesel oder Rotor, solange jemand fahrt; Tonhoehe nach Tempo.
func _klang(faehrt: bool) -> void:
	if _dauerton == null:
		return
	if faehrt != _dauerton.playing:
		if faehrt:
			_dauerton.play()
		else:
			_dauerton.stop()
	var anteil := absf(tempo) / (PANZER_TEMPO if art == Art.PANZER else HELI_TEMPO)
	_dauerton.pitch_scale = 0.85 + 0.35 * clampf(anteil, 0.0, 1.0)


func _weiter(delta: float, abstand: float, verzug: float) -> Vector3:
	var soll := vorwaerts() * tempo
	var frei := Kartenkante.bremse(_lage, soll, abstand, verzug)
	if soll != frei:
		tempo = signf(tempo) * frei.length()
	return _lage + frei * delta


func _panzer(delta: float, faehrt: bool) -> void:
	var ziel := clampf(_schub, -0.6, 1.0) * PANZER_TEMPO
	tempo = move_toward(tempo, ziel if faehrt else 0.0, PANZER_SCHUB * delta)
	# Kettenfahrzeug: dreht auch im Stand, nur langsamer als in Fahrt.
	var rate := PANZER_DREHUNG * (0.45 + 0.55 * absf(tempo) / PANZER_TEMPO)
	_gier += _drehen * rate * delta * (1.0 if faehrt else 0.0)
	var ort := _weiter(delta, 4.5, 6.0)
	var boden := _boden_y(ort)
	if is_nan(boden):
		# Auf das Laden der nächsten Bodenfläche warten. Drehen bleibt möglich.
		ort = _lage
		tempo = 0.0
	else:
		# Sanft nachfuehren: ueber einen Bordstein rollt der Panzer, er hupft nicht.
		ort.y = lerpf(ort.y, boden, minf(9.0 * delta, 1.0))
	_setze_position(ort)
	# Der Turm folgt der Blickrichtung der Kamera; das Rohr faehrt nach dem Schuss zurueck.
	if kamera != null and fahrer != null:
		var ziel_winkel := kamera.yaw + PI / 2.0
		_dreher.global_rotation.y = lerp_angle(_dreher.global_rotation.y, ziel_winkel,
				minf(3.0 * delta, 1.0))
	_rueckstoss = lerpf(_rueckstoss, 0.0, minf(4.5 * delta, 1.0))
	_dreher.position = Vector3(0, TURM_HOEHE, 0) \
			+ Basis(Vector3.UP, _gier).inverse() * (_dreher.global_basis.x * -0.7 * _rueckstoss)
	_feuer.light_energy = 6.0 * _rueckstoss if _rueckstoss > 0.55 else 0.0
	if _rueckstoss > 0.01:
		tempo -= 2.6 * _rueckstoss * delta   # der Schuss schiebt den Panzer zurueck


## Die Rumpfbox allein passt durchs Straßentor, der Rotor nicht. Der schlanke
## Zylinder liegt auf der echten Nabe und schwenkt mit der Maschine mit.
func rotor_frei(ort: Vector3) -> bool:
	if not _rotorprobe:
		return true
	var basis := Basis.from_euler(Vector3(_roll,_gier,_nick))
	_rotorprobe.transform = Transform3D(basis,ort+basis*Milan.NABE)
	return get_world_3d().direct_space_state.intersect_shape(_rotorprobe,1).is_empty()


func _hubschrauber(delta: float, faehrt: bool) -> void:
	var ziel := clampf(_schub, -0.5, 1.0) * HELI_TEMPO
	tempo = move_toward(tempo, ziel if faehrt else 0.0, HELI_SCHUB * delta)
	_gier += _drehen * HELI_DREHUNG * delta * (1.0 if faehrt else 0.0)
	# Ohne Eingabe bleibt der bisherige langsame Sinkflug erhalten. Beide
	# Trigger lassen sich dosieren. Beim Ausfall bremst kein Pilot ab.
	var steig_ziel := -9.0
	if faehrt:
		steig_ziel = HELI_STEIGEN * _steigen if _steigen > 0.0 else -lerpf(HELI_GLEITEN, HELI_SINKEN, -_steigen)
	_sinkflug = lerpf(_sinkflug, steig_ziel, 1.0 - exp(-(5.0 if faehrt else 2.5) * delta))
	var ort := _weiter(delta, 8.0, 12.0)
	if _rotorprobe and faehrt and not ort.is_equal_approx(_lage) and not rotor_frei(ort):
		ort = _lage
		tempo = 0.0
	if _rotorprobe and faehrt and _sinkflug > 0.0 and not rotor_frei(ort+Vector3.UP*_sinkflug*delta):
		_sinkflug = 0.0
	var boden := _boden_y(ort) + _kufenabstand()
	if faehrt and not is_nan(boden):
		# Am Ende des Landeanflugs sinkt die zulässige Geschwindigkeit mit
		# der Kufenhöhe. Auch mit voll gezogenem Trigger sanft aufsetzen.
		_sinkflug = maxf(_sinkflug, -0.4 - 1.35 * maxf(0.0, ort.y - boden))
	ort.y += _sinkflug * delta
	if not is_nan(boden) and ort.y <= boden:
		ort.y = boden
		_sinkflug = maxf(_sinkflug, 0.0)
	elif is_nan(boden) and _sinkflug < 0.0:
		# Über einer Ladelücke die Höhe auch mit Pilot halten.
		ort.y = _lage.y
		_sinkflug = 0.0
	_flughoehe = ort.y - boden
	# Nase leicht in Fahrtrichtung, Querlage in die Kurve; ohne Neigung schwebt die
	# Zelle waagerecht wie ein Aufzug.
	var nicken := -0.14 * (tempo / HELI_TEMPO)
	var rollen := -0.21 * clampf(_drehen, -1.0, 1.0) * (0.3 + 0.7 * absf(tempo) / HELI_TEMPO)
	_nick = lerpf(_nick, nicken, minf(2.0 * delta, 1.0))
	_roll = lerpf(_roll, rollen, minf(2.0 * delta, 1.0))
	if not is_nan(_flughoehe) and _flughoehe < 1.0:
		# Beide Kufen liegen nach der Landung auf, auch bei gehaltenem Stick.
		_nick *= smoothstep(0.0, 1.0, _flughoehe)
		_roll *= smoothstep(0.0, 1.0, _flughoehe)
	_setze_position(ort)
	# Rotoren: im Stand langsam, im Flug schnell; der Heckrotor dreht schneller.
	_drehphase = fposmod(_drehphase + (15.7 if faehrt else 1.6) * delta, TAU)
	_dreher.rotation.y = _drehphase
	# Der Fenestron dreht um die Querachse (das alte Modell um die Laengsachse).
	if _heli_glb:
		_heck.rotation.z = _drehphase * 3.8
	else:
		_heck.rotation.x = _drehphase * 3.8
