class_name Stadtklang
extends Node3D
## Die Stadt hoert man: Verkehr in der Ferne (lauter, je mehr Wagen fahren), die Motoren der
## naechsten Autos mit Drehzahl nach Tempo, Voegel und Wind im Gruenen, Stimmengewirr und
## Brunnen am Hauptplatz, die Glocke der Stadtpfarrkirche zur vollen Viertelstunde
## (Spielzeit = echte Uhr) und Schritte der Leute in der Naehe.
## Klaenge: Tools/erzeuge_stadtklang.py und Tools/erzeuge_sounds.py.

const MOTOREN := 6               ## so viele KI-Wagen hoert man einzeln
const SCHRITTE := 4              ## so viele Passanten hoert man gehen
const BRUNNEN := Vector3(0.3, 9.4, -5.2)
const PLATZ := Vector3(-5.0, 10.0, -20.0)
const KIRCHE := Vector3(12.0, 40.0, -160.0)   ## Turm von Maria Himmelfahrt
const ALTSTADT_MITTE := Vector2(110.0, -40.0)
const ALTSTADT_R := 330.0

var wetter: Wetter
var _verkehr: AudioStreamPlayer
var _voegel: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _motoren: Array[AudioStreamPlayer3D] = []
var _motor_wagen: Array = []
var _schritt_takt := {}
var _takt := 0.0
var _letzte_viertel := -1
var _schritt_uhr := 0.0


func _ready() -> void:
	_verkehr = _flaeche("SFX_Verkehr", -14.0)
	_voegel = _flaeche("SFX_Voegel", -18.0)
	_wind = _flaeche("SFX_Wind", -22.0)
	for i in MOTOREN:
		var p := AudioStreamPlayer3D.new()
		p.stream = Ton.strom("SFX_Motor", true)
		p.unit_size = 9.0
		p.max_distance = 120.0
		p.volume_db = -6.0
		add_child(p)
		_motoren.append(p)
		_motor_wagen.append(null)
	var brunnen := _ort("SFX_Brunnen", BRUNNEN, -6.0, 6.0, 45.0)
	var platz := _ort("SFX_Platz", PLATZ, 0.0, 22.0, 140.0)
	if brunnen == null and platz == null:
		push_warning("Stadtklang: Klaenge fehlen (Tools/erzeuge_stadtklang.py, konvertiere_sektoren.py)")
	_letzte_viertel = _viertel()


func _flaeche(name: String, db: float) -> AudioStreamPlayer:
	var s := Ton.strom(name, true)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	p.play(randf() * s.get_length())
	return p


func _ort(name: String, ort: Vector3, db: float, einheit: float, weit: float) -> AudioStreamPlayer3D:
	var s := Ton.strom(name, true)
	if s == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.unit_size = einheit
	p.max_distance = weit
	add_child(p)
	p.global_position = ort
	p.play()
	return p


func _viertel() -> int:
	var z := Time.get_time_dict_from_system()
	return int(z["hour"]) * 4 + int(z["minute"]) / 15


func _process(delta: float) -> void:
	_takt -= delta
	var kam := get_viewport().get_camera_3d()
	if kam == null:
		return
	var hier := kam.global_position
	_pruefe_glocke()
	_schritt_uhr -= delta
	if _schritt_uhr <= 0.0:
		_schritt_uhr = 0.08
		_schritte(hier, delta)
	if _takt > 0.0:
		_motoren_pitch()
		return
	_takt = 0.35
	# Wie belebt ist es hier? Fahrende Wagen im Umkreis bestimmen den Verkehr in der Ferne.
	var wagen: Array = []
	for a: Node3D in get_tree().get_nodes_in_group("verkehrsauto"):
		var d := a.global_position.distance_to(hier)
		if a is Verkehrsauto and (a as Verkehrsauto).modell=="fahrrad":
			continue
		if d < 220.0 and a.has_method("geschwindigkeit_ms") and (a.geschwindigkeit_ms() as Vector3).length() > 1.0:
			wagen.append([d, a])
	if _verkehr != null:
		var dichte := clampf(wagen.size() / 12.0, 0.0, 1.0)
		_verkehr.volume_db = lerpf(_verkehr.volume_db, lerpf(-26.0, -10.0, dichte), 0.3)
	var regen := wetter.regen if wetter else 0.0
	var boee := wetter.boee if wetter else 0.0
	# Im Gruenen (ausserhalb der dichten Altstadt) mehr Voegel und Wind.
	var gruen := smoothstep(ALTSTADT_R * 0.6, ALTSTADT_R * 1.2, Vector2(hier.x, hier.z).distance_to(ALTSTADT_MITTE))
	if _voegel != null:
		_voegel.volume_db = lerpf(-24.0, -12.0, gruen) - 23.0*Wetter.nachtwert - 12.0*regen - clampf((hier.y - 40.0) / 4.0, 0.0, 20.0)
	if _wind != null:
		_wind.volume_db = lerpf(-28.0, -19.0, gruen) + 4.0*boee + 2.5*regen + clampf((hier.y - 30.0) / 10.0, 0.0, 8.0)
	# Die naechsten Wagen bekommen einen eigenen Motor.
	wagen.sort_custom(func(x, y): return x[0] < y[0])
	for i in MOTOREN:
		var ziel: Node3D = wagen[i][1] if i < wagen.size() else null
		if _motor_wagen[i] != ziel:
			_motor_wagen[i] = ziel
			if ziel == null:
				_motoren[i].stop()
			else:
				_motoren[i].play(randf() * 0.5)


func _motoren_pitch() -> void:
	for i in MOTOREN:
		var w = _motor_wagen[i]
		if w == null or not is_instance_valid(w):
			continue
		_motoren[i].global_position = (w as Node3D).global_position
		var tempo := ((w as Node3D).call("geschwindigkeit_ms") as Vector3).length()
		_motoren[i].pitch_scale = clampf(0.7 + tempo / 14.0, 0.7, 1.9)


func _pruefe_glocke() -> void:
	var v := _viertel()
	if v == _letzte_viertel:
		return
	_letzte_viertel = v
	# Viertelstunden: so viele Schlaege wie Viertel, zur vollen Stunde die Stunde dazu.
	var viertel := v % 4
	var schlaege := viertel if viertel > 0 else (int(v / 4) % 12 if int(v / 4) % 12 > 0 else 12)
	_laeute(schlaege)


func _laeute(schlaege: int) -> void:
	for k in schlaege:
		get_tree().create_timer(k * 2.2).timeout.connect(
				func(): Ton.einmal(get_tree(), "SFX_Glocke", KIRCHE, 6.0))


## Schritte der naechsten Passanten im Takt ihres Gehens.
func _schritte(hier: Vector3, delta: float) -> void:
	var jetzt := Time.get_ticks_msec() / 1000.0
	var naechste: Array = []
	for p: Node3D in get_tree().get_nodes_in_group("passanten"):
		var d := p.global_position.distance_squared_to(hier)
		if d < 30.0 * 30.0:
			naechste.append([d, p])
	naechste.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(SCHRITTE, naechste.size()):
		var p: Node3D = naechste[i][1]
		var id := p.get_instance_id()
		var tempo := 0.0
		if p.has_method("tempo_jetzt"):
			tempo = p.call("tempo_jetzt")
		if tempo < 0.4:
			continue
		var naechster: float = _schritt_takt.get(id, 0.0)
		if jetzt >= naechster:
			_schritt_takt[id] = jetzt + clampf(0.62 / maxf(tempo, 0.5) * 1.1, 0.28, 0.7)
			Ton.einmal(get_tree(), "SFX_Schritt", p.global_position, -16.0, randf_range(0.92, 1.1))
